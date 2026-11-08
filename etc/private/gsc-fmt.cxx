// Copyright (c) the IW4x authors (see the AUTHORS file).
// SPDX-License-Identifier: GPL-3.0-only WITH AdditionRef-IW4x-Exception-1.1

#include <memory>    // unique_ptr
#include <string>
#include <vector>
#include <cctype>    // isprint()
#include <cerrno>    // errno
#include <format>
#include <cstddef>   // size_t
#include <cstdint>   // uint64_t
#include <fstream>
#include <utility>   // move(), forward()
#include <concepts>  // derived_from
#include <iostream>
#include <iterator>  // istreambuf_iterator, back_inserter()
#include <optional>
#include <algorithm> // ranges::{all_of,equal,find,move}()
#include <stdexcept> // runtime_error
#include <string_view>
#include <system_error>

using namespace std;

namespace gsc
{
  namespace
  {
    // Malformed GSC source at the specified line and column. For example:
    //
    // throw syntax_error (t.line, t.column, "expected ';' instead of {}", v);
    //
    class syntax_error: public runtime_error
    {
    public:
      template <formattable<char>... A>
      syntax_error (uint64_t l, uint64_t c, format_string<A...> f, A&&... a)
        : runtime_error (std::format (f, forward<A> (a)...)),
          line (l),
          column (c) {}

      uint64_t line;
      uint64_t column;
    };

    // Token type.
    //
    enum class token_type
    {
      identifier,  // foo, maps\mp\_utility::init, ::callback, %anim, #include
      number,      // 42, 0.05, 1e-3
      string,      // "text", &"LOCALIZED"
      punctuation, // ( [[ ]] ; += etc
      dev_begin,   // /#
      dev_end,     // #/
      comment,     // // text
      newline,
      eos
    };

    // Note that the value alone tells a keyword or an operator apart since
    // only identifiers spell words and only punctuation spells operators. So
    // throughout we recognize them by value.
    //
    struct token
    {
      token_type type;
      string value; // Without the trailing spaces for a comment.

      uint64_t line;
      uint64_t column;
    };

    // Keywords that an expression follows. For example, the minus in
    // 'return -1' is unary.
    //
    const string_view keywords[] {
      "call", "case", "childthread", "default", "else", "for", "foreach",
      "if", "in", "return", "switch", "thread", "wait", "while"};

    // Punctuation, longest first so that the first match is the longest.
    //
    const string_view punctuators[] {
      "<<=", ">>=",
      "==", "!=", "<=", ">=", "&&", "||", "++", "--", "+=", "-=", "*=", "/=",
      "%=", "&=", "|=", "^=", "<<", ">>", "[[", "]]",
      "(", ")", "[", "]", "{", "}", ",", ";", ":", ".", "=", "+", "-", "*",
      "/", "%", "<", ">", "!", "~", "&", "|", "^", "?"};

    bool
    opening (const token& t)
    {
      return t.type == token_type::punctuation &&
             (t.value == "(" || t.value == "[" || t.value == "[[");
    }

    bool
    closing (const token& t)
    {
      return t.type == token_type::punctuation &&
             (t.value == ")" || t.value == "]" || t.value == "]]");
    }

    // Return true if the token ends an operand. Then a + or - after it is
    // binary, ++ and -- are postfix, and [ is a subscript.
    //
    bool
    operand (const token& t)
    {
      switch (t.type)
      {
        case token_type::number:
        case token_type::string:
          return true;
        case token_type::identifier:
          return ranges::find (keywords, t.value) == ranges::end (keywords);
        case token_type::punctuation:
          return closing (t);
        default:
          return false;
      }
    }

    // Return true if the token is a /# or #/ marker. Dev blocks don't take
    // part in the syntax: their contents are ordinary statements.
    //
    bool
    dev (const token& t)
    {
      return t.type == token_type::dev_begin || t.type == token_type::dev_end;
    }

    // GSC lexer.
    //
    // Besides the code tokens it returns a comment token for each // comment
    // and a newline token at the end of each line, since we keep the line
    // structure of the source. Block comments are not supported.
    //
    class lexer
    {
    public:
      explicit
      lexer (string_view text): text_ (text) {}

      // Return the next token, eos at the end of the text (which can be
      // requested again). Throw syntax_error if the text is not valid GSC.
      //
      token
      next ();

    private:
      // Return the code token of n characters at the current position and
      // advance past it.
      //
      token
      take (token_type, size_t n);

      // Return the length of the token of each kind at the beginning of s,
      // 0 if there is none.
      //
      size_t
      scan_string (string_view s) const;

      static size_t
      scan_number (string_view s);

      static size_t
      scan_identifier (string_view s);

    private:
      string_view text_;
      size_t position_ = 0;
      uint64_t line_ = 1;
      uint64_t column_ = 1;

      bool line_start_ = true; // No code token on this line yet.
      bool operand_ = false;   // The last code token ends an operand.
      bool lsbrace_ = false;   // The last code token is [.

      vector<bool> brackets_;  // Open brackets, true for [[.
    };

    bool
    space (char c)
    {
      return c == ' ' || c == '\t' || c == '\r' || c == '\f' || c == '\v';
    }

    bool
    digit (char c)
    {
      return c >= '0' && c <= '9';
    }

    bool
    alpha (char c)
    {
      return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
    }

    bool
    word (char c)
    {
      return alpha (c) || digit (c);
    }

    // Return the position past the run of word characters starting at p.
    //
    size_t
    skip_word (string_view s, size_t p)
    {
      while (p != s.size () && word (s[p]))
        ++p;

      return p;
    }

    token lexer::
    next ()
    {
      // Skip spaces. Note that this includes carriage returns, so a stray
      // one disappears along with the trailing spaces of its line.
      //
      while (position_ != text_.size () && space (text_[position_]))
      {
        ++position_;
        ++column_;
      }

      if (position_ == text_.size ())
        return token {token_type::eos, string (), line_, column_};

      string_view s (text_.substr (position_));
      char c (s[0]);

      if (c == '\n')
      {
        token r {token_type::newline, string (), line_, column_};

        ++position_;
        ++line_;
        column_ = 1;
        line_start_ = true;

        return r;
      }

      // A comment runs to the end of the line. It is not a code token, so it
      // leaves the state for the next code token alone.
      //
      if (s.starts_with ("//"))
      {
        size_t n (s.find ('\n'));
        if (n == string_view::npos)
          n = s.size ();

        size_t e (n);
        while (space (s[e - 1]))
          --e;

        token r {
          token_type::comment, string (s.substr (0, e)), line_, column_};

        position_ += n;
        column_ += n;

        return r;
      }

      if (s.starts_with ("/*"))
        throw syntax_error (line_, column_, "unsupported block comment");

      // A dev block can only open at the beginning of a line. Elsewhere /#
      // is a division followed by junk.
      //
      if (line_start_ && s.starts_with ("/#"))
        return take (token_type::dev_begin, 2);

      if (s.starts_with ("#/"))
        return take (token_type::dev_end, 2);

      if (c == '"' || s.starts_with ("&\""))
        return take (token_type::string, scan_string (s));

      // After an operand % is the remainder. Otherwise it introduces an
      // animation reference, as in %pb_crouch_walk_forward.
      //
      if (c == '%' && !operand_)
      {
        if (size_t n = skip_word (s, 1); n != 1)
          return take (token_type::identifier, n);
      }

      if (size_t n = scan_number (s))
        return take (token_type::number, n);

      if (size_t n = scan_identifier (s))
        return take (token_type::identifier, n);

      for (string_view p: punctuators)
      {
        if (!s.starts_with (p))
          continue;

        // Function pointer calls nest their brackets, as in [[f]] (), so ]]
        // only closes an open [[ and a [ after a [ doesn't start one (think
        // a[[[f]] ()]).
        //
        if (p == "]]" && (brackets_.empty () || !brackets_.back ()))
          p = "]";
        else if (p == "[[" && lsbrace_)
          p = "[";

        if (p == "[[" || p == "[")
          brackets_.push_back (p == "[[");
        else if ((p == "]]" || p == "]") && !brackets_.empty ())
          brackets_.pop_back ();

        return take (token_type::punctuation, p.size ());
      }

      unsigned char u (static_cast<unsigned char> (c));

      if (isprint (u))
        throw syntax_error (line_, column_, "unexpected character '{}'", c);
      else
        throw syntax_error (line_, column_,
                            "unexpected character \\x{:02x}",
                            static_cast<unsigned int> (u));
    }

    token lexer::
    take (token_type t, size_t n)
    {
      token r {t, string (text_.substr (position_, n)), line_, column_};

      position_ += n;
      column_ += n;

      line_start_ = false;
      operand_ = operand (r);
      lsbrace_ = t == token_type::punctuation && r.value == "[";

      return r;
    }

    size_t lexer::
    scan_string (string_view s) const
    {
      size_t i (s[0] == '&' ? 2 : 1);

      for (; i != s.size () && s[i] != '"'; ++i)
      {
        if (s[i] == '\\')
          ++i;

        if (i == s.size () || s[i] == '\n')
          break;
      }

      if (i == s.size () || s[i] != '"')
        throw syntax_error (line_, column_, "unterminated string");

      return i + 1;
    }

    size_t lexer::
    scan_number (string_view s)
    {
      auto digits = [&s] (size_t i)
      {
        while (i != s.size () && digit (s[i]))
          ++i;

        return i;
      };

      // Fraction without the integral part, as in .5.
      //
      if (s[0] == '.')
      {
        size_t n (digits (1));
        return n != 1 ? n : 0;
      }

      size_t n (digits (0));

      if (n == 0)
        return 0;

      if (n != s.size () && s[n] == '.')
        n = digits (n + 1);

      // The exponent only counts if it has digits. Otherwise the e starts an
      // identifier.
      //
      if (n != s.size () && (s[n] == 'e' || s[n] == 'E'))
      {
        size_t i (n + 1);

        if (i != s.size () && (s[i] == '+' || s[i] == '-'))
          ++i;

        if (size_t e = digits (i); e != i)
          n = e;
      }

      return n;
    }

    size_t lexer::
    scan_identifier (string_view s)
    {
      // Script path with an optional function, as in
      // maps\mp\gametypes\_hud_util::createFontString. The path separators
      // are part of the name.
      //
      if (alpha (s[0]))
      {
        size_t n (1);
        while (n != s.size () && (word (s[n]) || s[n] == '\\'))
          ++n;

        if (s.substr (n).starts_with ("::"))
        {
          if (size_t e = skip_word (s, n + 2); e != n + 2)
            n = e;
        }

        return n;
      }

      // Function of this script, as in ::onPlayerConnect, and preprocessor
      // directive, as in #include.
      //
      if (s.starts_with ("::"))
      {
        size_t n (skip_word (s, 2));
        return n != 2 ? n : 0;
      }

      if (s[0] == '#')
      {
        size_t n (skip_word (s, 1));
        return n != 1 ? n : 0;
      }

      return 0;
    }

    // Source line: its code tokens followed by the comment, if any. A blank
    // line has neither.
    //
    struct line
    {
      vector<token> tokens;
      optional<string> comment;
    };

    // GSC source as the printer lays it out.
    //
    // We keep the line breaks of the source except where the build2 style
    // has its own. Namely, a body on the line of its header goes to its own
    // line and so does an opening brace after code.
    // Closing parentheses (and the semicolon after them) on a line of their
    // own go back to the line they close. And an else alone on its line
    // joins the if on the next one.
    //
    class document
    {
    public:
      // Throw syntax_error if the text is not valid GSC.
      //
      explicit
      document (string_view text);

      const vector<line>&
      lines () const {return lines_;}

      // End of text token, for diagnostics.
      //
      const token&
      end () const {return end_;}

    private:
      // Append the source line, split where the style requires.
      //
      void
      split (line);

      // Join the lines that the style keeps together.
      //
      void
      join ();

    private:
      vector<line> lines_;
      token end_;
    };

    // Return the position past the parenthesized header of the keyword at
    // position i, if it is complete on this line.
    //
    optional<size_t>
    header_end (const vector<token>& ts, size_t i)
    {
      if (i + 1 == ts.size () || ts[i + 1].value != "(")
        return nullopt;

      size_t n (0);
      for (size_t j (i + 1); j != ts.size (); ++j)
      {
        if (ts[j].value == "(")
          ++n;
        else if (ts[j].value == ")" && --n == 0)
          return j + 1;
      }

      return nullopt;
    }

    // Return the position at which the line splits, 0 if it doesn't.
    //
    size_t
    split_position (const vector<token>& ts)
    {
      if (ts.size () < 2)
        return 0;

      const string& v (ts[0].value);

      // Body after a header.
      //
      if (v == "if" || v == "while" || v == "for" || v == "foreach" ||
          v == "switch")
      {
        if (optional<size_t> e = header_end (ts, 0); e && *e != ts.size ())
          return *e;
      }

      // Body after else. Note that else if is one header.
      //
      if (v == "else")
      {
        if (ts[1].value != "if")
          return 1;

        if (optional<size_t> e = header_end (ts, 1); e && *e != ts.size ())
          return *e;
      }

      // Opening brace after code.
      //
      if (ts.back ().value == "{")
        return ts.size () - 1;

      return 0;
    }

    document::
    document (string_view text)
    {
      // Read the source lines, splitting each as it ends.
      //
      {
        lexer l (text);
        line cur;

        for (bool done (false); !done; )
        {
          token t (l.next ());

          switch (t.type)
          {
            case token_type::newline:
            {
              split (move (cur));
              cur = line ();
              break;
            }
            case token_type::eos:
            {
              split (move (cur));
              end_ = move (t);
              done = true;
              break;
            }
            case token_type::comment:
            {
              cur.comment = move (t.value);
              break;
            }
            default:
            {
              cur.tokens.push_back (move (t));
              break;
            }
          }
        }
      }

      join ();
    }

    void document::
    split (line l)
    {
      // Each split leaves the rest of the line, which may split again. The
      // comment stays with the last part.
      //
      for (size_t p; (p = split_position (l.tokens)) != 0; )
      {
        line h;
        h.tokens.assign (make_move_iterator (l.tokens.begin ()),
                         make_move_iterator (l.tokens.begin () + p));

        l.tokens.erase (l.tokens.begin (), l.tokens.begin () + p);
        lines_.push_back (move (h));
      }

      lines_.push_back (move (l));
    }

    void document::
    join ()
    {
      // Join a line of only closing tokens with the line above. If that line
      // has a comment, then joining would put it in the middle of the
      // statement, so we leave the lines alone. The same goes for a line
      // above that ends a statement or holds a brace since then the closing
      // tokens can't belong to it.
      //
      {
        vector<line> r;

        auto closes = [] (const line& l)
        {
          return !l.tokens.empty () &&
                 ranges::all_of (l.tokens,
                                 [] (const token& t)
                                 {
                                   return closing (t) || t.value == ";";
                                 });
        };

        for (line& l: lines_)
        {
          if (closes (l) && !r.empty ())
          {
            line& p (r.back ());

            if (!p.tokens.empty () && !p.comment)
            {
              const string& v (p.tokens.back ().value);

              if (v != "{" && v != "}" && v != ";")
              {
                ranges::move (l.tokens, back_inserter (p.tokens));
                p.comment = move (l.comment);
                continue;
              }
            }
          }

          r.push_back (move (l));
        }

        lines_ = move (r);
      }

      // Join else alone on its line with the if on the next one. Note that
      // an else with a comment stays where it is.
      //
      {
        vector<line> r;

        for (size_t i (0); i != lines_.size (); ++i)
        {
          line& l (lines_[i]);

          if (l.tokens.size () == 1 && l.tokens[0].value == "else" &&
              !l.comment &&
              i + 1 != lines_.size () &&
              !lines_[i + 1].tokens.empty () &&
              lines_[i + 1].tokens[0].value == "if")
          {
            line& n (lines_[++i]);

            ranges::move (n.tokens, back_inserter (l.tokens));
            l.comment = move (n.comment);
          }

          r.push_back (move (l));
        }

        lines_ = move (r);
      }
    }

    // Position of a code token in the document.
    //
    struct anchor
    {
      size_t line;  // Document line index.
      bool leading; // First code token of its line.
    };

    // Nesting depth of the lines that start a statement, including the
    // lines of its braces and labels. The rest of the code lines continue a
    // statement and the printer aligns them with the open parentheses.
    //
    class indentation
    {
    public:
      explicit
      indentation (size_t lines): depths_ (lines) {}

      // Set the depth of the anchor's line if the anchor leads it.
      //
      void
      set (const anchor& a, size_t depth)
      {
        if (a.leading)
          depths_[a.line] = depth;
      }

      const optional<size_t>&
      depth (size_t line) const {return depths_[line];}

    private:
      vector<optional<size_t>> depths_;
    };

    // Syntax tree node.
    //
    // A node records the anchors of its tokens that can lead a line and
    // knows the depth of each relative to its own.
    //
    class node
    {
    public:
      // Set the depths of the node's lines, the node being at the specified
      // depth.
      //
      virtual void
      indent (indentation&, size_t depth) const = 0;

      // As above but for the body of a control statement header at the
      // specified depth. The body is one level deeper than the header (see
      // block_node for the exception).
      //
      virtual void
      indent_body (indentation& i, size_t depth) const
      {
        indent (i, depth + 1);
      }

      virtual
      ~node () = default;

      node (const node&) = delete;
      node& operator= (const node&) = delete;

    protected:
      node () = default;
    };

    // Statement up to its semicolon, for example, a call or an assignment.
    // At the top level it is a directive, as in #include.
    //
    class simple_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (first_, depth);
      }

    protected:
      friend class syntax_tree;

      explicit
      simple_node (anchor first): first_ (first) {}

    private:
      const anchor first_;
    };

    // Braced statement sequence.
    //
    class block_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (open_, depth);
        i.set (close_, depth);

        for (const node* s: statements_)
          s->indent (i, depth + 1);
      }

      // The braces of a body line up with its header.
      //
      virtual void
      indent_body (indentation& i, size_t depth) const override
      {
        indent (i, depth);
      }

    protected:
      friend class syntax_tree;

      block_node (anchor open, anchor close, vector<const node*> statements)
        : open_ (open),
          close_ (close),
          statements_ (move (statements)) {}

    private:
      const anchor open_;
      const anchor close_;
      const vector<const node*> statements_;
    };

    // Function definition.
    //
    class function_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (name_, depth);
        body_.indent (i, depth);
      }

    protected:
      friend class syntax_tree;

      function_node (anchor name, const block_node& body)
        : name_ (name),
          body_ (body) {}

    private:
      const anchor name_;
      const block_node& body_;
    };

    // If statement.
    //
    class if_node: public node
    {
    public:
      // If chained is true, then the else body is an if on the else line
      // (else if), which continues the chain at the depth of the first if.
      //
      struct else_clause
      {
        anchor keyword;
        const node& body;
        bool chained;
      };

      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (keyword_, depth);
        then_.indent_body (i, depth);

        if (else_)
        {
          i.set (else_->keyword, depth);

          if (else_->chained)
            else_->body.indent (i, depth);
          else
            else_->body.indent_body (i, depth);
        }
      }

    protected:
      friend class syntax_tree;

      if_node (anchor keyword, const node& then, optional<else_clause> e)
        : keyword_ (keyword),
          then_ (then),
          else_ (move (e)) {}

    private:
      const anchor keyword_;
      const node& then_;
      const optional<else_clause> else_;
    };

    // Loop statement, as in 'foreach (p in level.players)'.
    //
    class loop_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (keyword_, depth);
        body_.indent_body (i, depth);
      }

    protected:
      friend class syntax_tree;

      loop_node (anchor keyword, const node& body)
        : keyword_ (keyword),
          body_ (body) {}

    private:
      const anchor keyword_;
      const node& body_;
    };

    // Case label of a switch with the statements up to the next label.
    //
    // A block right after the label is the case body as a whole, so its
    // braces line up with the label. The other statements are one level
    // deeper.
    //
    class case_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (label_, depth);

        if (block_ != nullptr)
          block_->indent (i, depth);

        for (const node* s: statements_)
          s->indent (i, depth + 1);
      }

    protected:
      friend class syntax_tree;

      // The block can be NULL.
      //
      case_node (anchor label,
                 const block_node* block,
                 vector<const node*> statements)
        : label_ (label),
          block_ (block),
          statements_ (move (statements)) {}

    private:
      const anchor label_;
      const block_node* const block_;
      const vector<const node*> statements_;
    };

    // Switch statement. Its labels are one level deeper than its braces.
    //
    class switch_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        i.set (keyword_, depth);
        i.set (open_, depth);
        i.set (close_, depth);

        for (const case_node* c: cases_)
          c->indent (i, depth + 1);
      }

    protected:
      friend class syntax_tree;

      switch_node (anchor keyword,
                   anchor open,
                   anchor close,
                   vector<const case_node*> cases)
        : keyword_ (keyword),
          open_ (open),
          close_ (close),
          cases_ (move (cases)) {}

    private:
      const anchor keyword_;
      const anchor open_;
      const anchor close_;
      const vector<const case_node*> cases_;
    };

    // Whole script: function definitions and directives.
    //
    class script_node: public node
    {
    public:
      virtual void
      indent (indentation& i, size_t depth) const override
      {
        for (const node* n: items_)
          n->indent (i, depth);
      }

    protected:
      friend class syntax_tree;

      explicit
      script_node (vector<const node*> items): items_ (move (items)) {}

    private:
      const vector<const node*> items_;
    };

    // Owner of the syntax tree nodes. Only the tree creates them.
    //
    // Note that the nodes refer to one another by address, which stays the
    // same for the lifetime of the tree.
    //
    class syntax_tree
    {
    public:
      const node&
      script (vector<const node*> items)
      {
        return insert (unique_ptr<script_node> (
          new script_node (move (items))));
      }

      const node&
      function (anchor name, const block_node& body)
      {
        return insert (unique_ptr<function_node> (
          new function_node (name, body)));
      }

      const node&
      simple (anchor first)
      {
        return insert (unique_ptr<simple_node> (new simple_node (first)));
      }

      const block_node&
      block (anchor open, anchor close, vector<const node*> statements)
      {
        return insert (unique_ptr<block_node> (
          new block_node (open, close, move (statements))));
      }

      const node&
      if_ (anchor keyword,
           const node& then,
           optional<if_node::else_clause> e)
      {
        return insert (unique_ptr<if_node> (
          new if_node (keyword, then, move (e))));
      }

      const node&
      loop (anchor keyword, const node& body)
      {
        return insert (unique_ptr<loop_node> (new loop_node (keyword, body)));
      }

      const node&
      switch_ (anchor keyword,
               anchor open,
               anchor close,
               vector<const case_node*> cases)
      {
        return insert (unique_ptr<switch_node> (
          new switch_node (keyword, open, close, move (cases))));
      }

      const case_node&
      case_ (anchor label,
             const block_node* block,
             vector<const node*> statements)
      {
        return insert (unique_ptr<case_node> (
          new case_node (label, block, move (statements))));
      }

    private:
      template <derived_from<node> N>
      const N&
      insert (unique_ptr<N> p)
      {
        const N& r (*p);
        nodes_.push_back (move (p));
        return r;
      }

    private:
      vector<unique_ptr<node>> nodes_;
    };

    // GSC parser.
    //
    // We only need the statement structure, so what is inside a statement
    // is a balanced run of tokens to us. The grammar is:
    //
    // script    := (function | simple)*
    // function  := identifier group block
    // statement := block | if | loop | switch | simple
    // block     := '{' statement* '}'
    // if        := 'if' group statement ('else' statement)?
    // loop      := ('while' | 'for' | 'foreach') group statement
    // switch    := 'switch' group '{' case* '}'
    // case      := ('case' | 'default') token* ':' block? statement*
    // simple    := token* ';'
    // group     := '(' token* ')'
    //
    // Dev markers are not part of it (see dev()).
    //
    class parser
    {
    public:
      parser (const document&, syntax_tree&);

      // Throw syntax_error if the document is not valid GSC.
      //
      const node&
      parse ();

    private:
      const node&
      parse_function ();

      const node&
      parse_statement ();

      const block_node&
      parse_block ();

      const node&
      parse_if ();

      const node&
      parse_loop ();

      const node&
      parse_switch ();

      const case_node&
      parse_case ();

      const node&
      parse_simple ();

      // Skip the parenthesized group at the current position.
      //
      void
      skip_group ();

    private:
      // Code token with its position in the document.
      //
      struct element
      {
        const token* value;
        anchor position;
      };

      // Return the element n positions ahead, NULL past the end.
      //
      const element*
      peek (size_t n = 0) const;

      // Return true if the current element has the specified value.
      //
      bool
      at (string_view) const;

      const element&
      next ();

      // Fail unless the current element has the specified value.
      //
      const element&
      expect (string_view);

      // Throw syntax_error saying that we expected what instead of the
      // current element.
      //
      [[noreturn]] void
      fail (string_view what) const;

    private:
      const document& document_;
      syntax_tree& tree_;

      vector<element> elements_;
      size_t position_ = 0;
    };

    parser::
    parser (const document& d, syntax_tree& t)
      : document_ (d),
        tree_ (t)
    {
      const vector<line>& ls (d.lines ());

      for (size_t i (0); i != ls.size (); ++i)
      {
        bool leading (true);

        for (const token& v: ls[i].tokens)
        {
          if (dev (v))
            continue;

          elements_.push_back (element {&v, anchor {i, leading}});
          leading = false;
        }
      }
    }

    const node& parser::
    parse ()
    {
      vector<const node*> r;

      while (const element* e = peek ())
      {
        // A function definition starts with its name and the parameter list.
        // Everything else at the top level is a directive.
        //
        const token& t (*e->value);
        const element* n (peek (1));

        if (t.type == token_type::identifier &&
            !t.value.starts_with ('#') &&
            n != nullptr &&
            n->value->value == "(")
          r.push_back (&parse_function ());
        else
          r.push_back (&parse_simple ());
      }

      return tree_.script (move (r));
    }

    const node& parser::
    parse_function ()
    {
      const element& n (next ());
      skip_group ();
      const block_node& b (parse_block ());

      return tree_.function (n.position, b);
    }

    const node& parser::
    parse_statement ()
    {
      const element* e (peek ());

      if (e == nullptr)
        fail ("statement");

      const string& v (e->value->value);

      if (v == "{")
        return parse_block ();

      if (v == "if")
        return parse_if ();

      if (v == "while" || v == "for" || v == "foreach")
        return parse_loop ();

      if (v == "switch")
        return parse_switch ();

      return parse_simple ();
    }

    const block_node& parser::
    parse_block ()
    {
      const element& o (expect ("{"));

      vector<const node*> ss;
      while (peek () != nullptr && !at ("}"))
        ss.push_back (&parse_statement ());

      const element& c (expect ("}"));

      return tree_.block (o.position, c.position, move (ss));
    }

    const node& parser::
    parse_if ()
    {
      const element& k (next ());
      skip_group ();
      const node& b (parse_statement ());

      optional<if_node::else_clause> ec;

      if (at ("else"))
      {
        const element& e (next ());

        // An if on the else line continues the chain. One on the next line
        // (which only happens when the else has a comment) is an ordinary
        // body.
        //
        const element* n (peek ());
        bool chained (n != nullptr && !n->position.leading && at ("if"));

        ec.emplace (e.position, parse_statement (), chained);
      }

      return tree_.if_ (k.position, b, move (ec));
    }

    const node& parser::
    parse_loop ()
    {
      const element& k (next ());
      skip_group ();
      const node& b (parse_statement ());

      return tree_.loop (k.position, b);
    }

    const node& parser::
    parse_switch ()
    {
      const element& k (next ());
      skip_group ();
      const element& o (expect ("{"));

      vector<const case_node*> cs;
      while (peek () != nullptr && !at ("}"))
      {
        if (!at ("case") && !at ("default"))
          fail ("case label");

        cs.push_back (&parse_case ());
      }

      const element& c (expect ("}"));

      return tree_.switch_ (k.position, o.position, c.position, move (cs));
    }

    const case_node& parser::
    parse_case ()
    {
      const element& l (next ());

      // Skip the value up to the colon.
      //
      while (!at (":"))
      {
        if (peek () == nullptr)
          fail ("':'");

        next ();
      }

      next ();

      const block_node* b (at ("{") ? &parse_block () : nullptr);

      // Collect the statements up to the next label or the end of the
      // switch.
      //
      vector<const node*> ss;
      while (peek () != nullptr &&
             !at ("}") &&
             !at ("case") &&
             !at ("default"))
        ss.push_back (&parse_statement ());

      return tree_.case_ (l.position, b, move (ss));
    }

    const node& parser::
    parse_simple ()
    {
      const anchor a (peek ()->position);

      for (size_t n (0);;)
      {
        if (peek () == nullptr)
          fail ("';'");

        const token& t (*next ().value);

        if (opening (t))
          ++n;
        else if (closing (t))
          --n;
        else if (t.value == ";" && n == 0)
          break;
      }

      return tree_.simple (a);
    }

    void parser::
    skip_group ()
    {
      expect ("(");

      for (size_t n (1); n != 0; )
      {
        if (peek () == nullptr)
          fail ("')'");

        const string& v (next ().value->value);

        if (v == "(")
          ++n;
        else if (v == ")")
          --n;
      }
    }

    const parser::element* parser::
    peek (size_t n) const
    {
      return position_ + n < elements_.size ()
        ? &elements_[position_ + n]
        : nullptr;
    }

    bool parser::
    at (string_view v) const
    {
      const element* e (peek ());
      return e != nullptr && e->value->value == v;
    }

    const parser::element& parser::
    next ()
    {
      const element* e (peek ());

      if (e == nullptr)
        fail ("token");

      ++position_;
      return *e;
    }

    const parser::element& parser::
    expect (string_view v)
    {
      if (!at (v))
        fail (std::format ("'{}'", v));

      return next ();
    }

    void parser::
    fail (string_view what) const
    {
      if (const element* e = peek ())
      {
        const token& t (*e->value);
        throw syntax_error (t.line, t.column,
                            "expected {} instead of '{}'",
                            what,
                            t.value);
      }

      const token& t (document_.end ());
      throw syntax_error (t.line, t.column,
                          "expected {} instead of <end of file>",
                          what);
    }

    // Return true if a space separates the tokens on a line. If unary is
    // true, then a is a unary operator.
    //
    bool
    spaced (const token& a, bool unary, const token& b)
    {
      // Attach separators and closing tokens to what comes before them, as
      // in 'f (a[i], b).c;' and 'case 1:'.
      //
      if (b.type == token_type::punctuation &&
          (b.value == "," || b.value == ";" || b.value == "." ||
           b.value == ":" || closing (b)))
        return false;

      // Postfix increment and decrement.
      //
      if ((b.value == "++" || b.value == "--") && operand (a))
        return false;

      // Attach opening tokens and prefix operators to what comes after
      // them, as in '!a.b[-i]'.
      //
      if (opening (a) || unary ||
          (a.type == token_type::punctuation &&
           (a.value == "." || a.value == "!" || a.value == "~")))
        return false;

      // Subscript.
      //
      if (b.value == "[" && operand (a))
        return false;

      return true;
    }

    // GSC printer.
    //
    // Print the code lines of a document at the depths the indentation
    // gives them, two spaces per level. A code line without a depth
    // continues the statement above. It aligns after the innermost open
    // parenthesis, if any, and otherwise goes two columns in. The other
    // lines take the indent of the code that follows them.
    //
    class printer
    {
    public:
      printer (const document& d, const indentation& i)
        : document_ (d),
          indentation_ (i) {}

      // Return the text without the final newline.
      //
      string
      print ();

    private:
      // Print the code line updating the statement state.
      //
      string
      print_code (size_t line);

    private:
      const document& document_;
      const indentation& indentation_;

      // Statement state: the indent of the statement's first line and the
      // continuation column of each group open at the end of the last line.
      //
      size_t indent_ = 0;
      vector<size_t> groups_;
    };

    string printer::
    print ()
    {
      const vector<line>& ls (document_.lines ());
      vector<string> r (ls.size ());

      // Print the code lines. Note that a code line is never empty.
      //
      for (size_t i (0); i != ls.size (); ++i)
      {
        if (!ranges::all_of (ls[i].tokens, dev))
          r[i] = print_code (i);
      }

      // Indent the comments and the lone dev markers to the code below them
      // since that's what they describe. Before a closing brace the code
      // they describe is the end of the block, one level deeper.
      //
      {
        size_t n (0);

        for (size_t i (ls.size ()); i != 0; --i)
        {
          const line& l (ls[i - 1]);
          string& s (r[i - 1]);

          if (!s.empty ())
          {
            n = s.find_first_not_of (' ');

            if (l.tokens.front ().value == "}")
              n += 2;

            continue;
          }

          if (l.tokens.empty () && !l.comment)
            continue;

          s.assign (n, ' ');

          for (const token& t: l.tokens)
          {
            if (s.size () != n)
              s += ' ';

            s += t.value;
          }

          if (l.comment)
          {
            if (s.size () != n)
              s += ' ';

            s += *l.comment;
          }
        }
      }

      // Collapse each run of blank lines into one and drop the blank lines
      // after an opening brace and before a closing one. Also drop those at
      // the beginning and the end of the text.
      //
      vector<string> ts;
      {
        auto brace = [] (const string& s, char c)
        {
          size_t p (s.find_first_not_of (' '));
          return p != string::npos && p + 1 == s.size () && s[p] == c;
        };

        for (string& s: r)
        {
          if (s.empty ())
          {
            if (ts.empty () || ts.back ().empty () || brace (ts.back (), '{'))
              continue;
          }
          else if (brace (s, '}') && !ts.empty () && ts.back ().empty ())
            ts.pop_back ();

          ts.push_back (move (s));
        }

        while (!ts.empty () && ts.back ().empty ())
          ts.pop_back ();
      }

      string t;
      for (size_t i (0); i != ts.size (); ++i)
      {
        if (i != 0)
          t += '\n';

        t += ts[i];
      }

      return t;
    }

    string printer::
    print_code (size_t li)
    {
      const line& l (document_.lines ()[li]);

      // A line with a depth starts a new statement. Otherwise it continues
      // the current one.
      //
      size_t n;

      if (const optional<size_t>& d = indentation_.depth (li))
      {
        n = *d * 2;
        indent_ = n;
        groups_.clear ();
      }
      else
        n = groups_.empty () ? indent_ + 2 : groups_.back () + 1;

      // Print the tokens. Whether a + or - is unary depends on the code
      // token before it on this line (dev markers don't count). At the
      // beginning of a line it is unary, which is the best we can do without
      // the statement's full expression.
      //
      string r (n, ' ');
      {
        const token* p (nullptr); // Previous token.
        const token* c (nullptr); // Previous code token.
        bool unary (false);       // Whether p is a unary operator.

        for (const token& t: l.tokens)
        {
          if (p != nullptr && spaced (*p, unary, t))
            r += ' ';

          if (opening (t))
            groups_.push_back (r.size ());
          else if (closing (t) && !groups_.empty ())
            groups_.pop_back ();

          r += t.value;

          unary = t.type == token_type::punctuation &&
                  (t.value == "+"  || t.value == "-" ||
                   t.value == "++" || t.value == "--") &&
                  (c == nullptr || !operand (*c));

          p = &t;

          if (!dev (t))
            c = &t;
        }
      }

      // An opening token at the end of the line has nothing to align with,
      // so its continuation goes two columns in.
      //
      if (opening (l.tokens.back ()))
        groups_.back () = n + 1;

      if (l.comment)
      {
        r += ' ';
        r += *l.comment;
      }

      return r;
    }

    // Return the text formatted without the final newline. Throw
    // syntax_error if it is not valid GSC.
    //
    string
    format_script (string_view text)
    {
      document d (text);
      syntax_tree t;
      indentation i (d.lines ().size ());

      parser (d, t).parse ().indent (i, 0);

      return printer (d, i).print ();
    }

    // Return the code tokens and comments of the text. Formatting must keep
    // them as they are.
    //
    vector<token>
    signature (string_view text)
    {
      vector<token> r;
      lexer l (text);

      for (token t (l.next ()); t.type != token_type::eos; t = l.next ())
      {
        if (t.type != token_type::newline)
          r.push_back (move (t));
      }

      return r;
    }

    bool
    same (const vector<token>& x, const vector<token>& y)
    {
      return ranges::equal (x, y,
                            [] (const token& a, const token& b)
                            {
                              return a.type == b.type && a.value == b.value;
                            });
    }

    // Return s with each occurrence of f replaced with t.
    //
    string
    replace (string s, string_view f, string_view t)
    {
      for (size_t p (0); (p = s.find (f, p)) != string::npos; p += t.size ())
        s.replace (p, f.size (), t);

      return s;
    }

    // Throw system_error on the underlying OS errors.
    //
    string
    read (const string& path)
    {
      ifstream ifs (path, ios::binary);

      if (!ifs.is_open ())
        throw system_error (errno, generic_category ());

      string r ((istreambuf_iterator<char> (ifs)),
                istreambuf_iterator<char> ());

      if (ifs.bad ())
        throw system_error (errno, generic_category ());

      return r;
    }

    // As above.
    //
    void
    write (const string& path, const string& s)
    {
      ofstream ofs (path, ios::binary | ios::trunc);

      if (!ofs.is_open ())
        throw system_error (errno, generic_category ());

      ofs.write (s.data (), static_cast<streamsize> (s.size ()));
      ofs.close ();

      if (ofs.fail ())
        throw system_error (errno, generic_category ());
    }
  }

  // Usage: fmt [--check] <file>...
  //
  // Format GSC files in place following the build2 style with two-space
  // indentation. Before writing a file we make sure that formatting keeps
  // its tokens and comments and that formatting the result again changes
  // nothing. With --check we only verify this, without writing.
  //
  // Lines keep their end of line sequence (all CRLF if the file has one)
  // and the final newline, if any.
  //
  int
  main (int argc, char* argv[])
  {
    // Parse the command line.
    //
    bool check (false);
    vector<string> files;

    for (int i (1); i != argc; ++i)
    {
      string_view a (argv[i]);

      if (a == "--check")
        check = true;
      else if (a.starts_with ('-'))
      {
        cerr << "error: unknown option '" << a << "'" << endl
             << "  info: usage: fmt [--check] <file>..." << endl;
        return 1;
      }
      else
        files.emplace_back (a);
    }

    if (files.empty ())
    {
      cerr << "error: expected file argument" << endl
           << "  info: usage: fmt [--check] <file>..." << endl;
      return 1;
    }

    // Format each file. A failure stops the file but not the run so that we
    // see all the problems at once.
    //
    int r (0);

    for (const string& f: files)
    {
      string s;

      try
      {
        s = read (f);
      }
      catch (const system_error& e)
      {
        cerr << "error: unable to read " << f << ": " << e.code ().message ()
             << endl;
        r = 1;
        continue;
      }

      bool crlf (s.find ("\r\n") != string::npos);
      bool terminated (s.ends_with ('\n'));
      string text (replace (s, "\r\n", "\n"));

      string t;
      try
      {
        t = format_script (text);

        if (!same (signature (text), signature (t)))
        {
          cerr << "error: token mismatch after formatting " << f << endl;
          r = 1;
          continue;
        }

        if (format_script (t) != t)
        {
          cerr << "error: formatting " << f << " is not idempotent" << endl;
          r = 1;
          continue;
        }
      }
      catch (const syntax_error& e)
      {
        cerr << f << ':' << e.line << ':' << e.column << ": error: "
             << e.what () << endl;
        r = 1;
        continue;
      }

      if (check)
        continue;

      if (terminated)
        t += '\n';

      if (crlf)
        t = replace (move (t), "\n", "\r\n");

      if (t == s)
        continue;

      try
      {
        write (f, t);
      }
      catch (const system_error& e)
      {
        cerr << "error: unable to write " << f << ": " << e.code ().message ()
             << endl;
        r = 1;
      }
    }

    return r;
  }
}

int
main (int argc, char* argv[])
{
  return gsc::main (argc, argv);
}
