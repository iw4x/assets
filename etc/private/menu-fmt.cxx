// Copyright (c) the IW4x authors (see the AUTHORS file).
// SPDX-License-Identifier: GPL-3.0-only WITH AdditionRef-IW4x-Exception-1.1

#include <string>
#include <vector>
#include <cctype>    // isprint()
#include <cerrno>    // errno
#include <format>
#include <cstddef>   // size_t
#include <cstdint>   // uint64_t
#include <fstream>
#include <utility>   // move(), forward()
#include <iostream>
#include <iterator>  // istreambuf_iterator, make_move_iterator()
#include <optional>
#include <algorithm> // ranges::{equal,find}()
#include <stdexcept> // runtime_error
#include <string_view>
#include <system_error>

using namespace std;

namespace menu
{
  namespace
  {
    // Malformed menu source at the specified line and column. For example:
    //
    // throw syntax_error (line_, column_, "unexpected character '{}'", c);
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
      identifier,  // menuDef, setLocalVarInt, ui_centerPopup, FUNC_12
      number,      // 27, 0.55, .3
      string,      // "@MENU_YES"
      punctuation, // { ( ; && != etc
      comment,     // // text
      newline,
      eos
    };

    // Note that the value alone tells an operator apart since only
    // punctuation spells operators. So throughout we recognize them by
    // value.
    //
    struct token
    {
      token_type type;
      string value;   // Without the trailing spaces for a comment.
      bool separated; // Whitespace-separated from the previous token.

      uint64_t line;
      uint64_t column;
    };

    // Punctuation, longest first so that the first match is the longest.
    //
    const string_view punctuators[] {
      "&&", "||", "==", "!=", "<=", ">=", "<<", ">>",
      "{", "}", "(", ")", ";", ",", "!", "~", "%", "&", "*", "+", "-", "/",
      "<", ">", "=", "|", "^", "?", ":"};

    // Properties of exp whose value is a single component, as in
    // 'exp rect x' and 'exp forecolor a'. The component name precedes the
    // expression.
    //
    const string_view component_properties[] {
      "backcolor", "forecolor", "glowcolor", "rect"};

    bool
    digit (char c)
    {
      return c >= '0' && c <= '9';
    }

    bool
    opening (const token& t)
    {
      return t.type == token_type::punctuation && t.value == "(";
    }

    bool
    closing (const token& t)
    {
      return t.type == token_type::punctuation && t.value == ")";
    }

    // Return true if the token is a + or - sign.
    //
    bool
    sign (const token& t)
    {
      return t.type == token_type::punctuation &&
             (t.value == "+" || t.value == "-");
    }

    // Return true if the sign and the number are one literal for the
    // Linker, which reads a sign directly followed by a digit as part of
    // the number. Note that this happens whatever comes before the sign, so
    // the Linker reads 'a -1' as a followed by the literal -1.
    //
    bool
    signed_literal (const token& s, const token& n)
    {
      return sign (s) &&
             n.type == token_type::number &&
             digit (n.value[0]) &&
             !n.separated;
    }

    // Return true if the token ends an operand. Then a + or - after it is
    // binary.
    //
    bool
    operand (const token& t)
    {
      return t.type == token_type::identifier ||
             t.type == token_type::number     ||
             t.type == token_type::string     ||
             closing (t);
    }

    // Menu lexer.
    //
    // Besides the code tokens it returns a comment token for each // comment
    // and a newline token at the end of each line, since we keep the line
    // structure of the source. Block comments and preprocessor directives
    // are not supported.
    //
    class lexer
    {
    public:
      explicit
      lexer (string_view text): text_ (text) {}

      // Return the next token, eos at the end of the text (which can be
      // requested again). Throw syntax_error if the text is not a valid
      // menu.
      //
      token
      next ();

    private:
      // Return the code token of n characters at the current position and
      // advance past it.
      //
      token
      take (token_type, size_t n, bool separated);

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
    };

    bool
    space (char c)
    {
      return c == ' ' || c == '\t' || c == '\r' || c == '\f' || c == '\v';
    }

    bool
    alpha (char c)
    {
      return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
    }

    token lexer::
    next ()
    {
      // Skip spaces. Note that this includes carriage returns, so a stray
      // one disappears along with the trailing spaces of its line.
      //
      bool separated (false);

      while (position_ != text_.size () && space (text_[position_]))
      {
        ++position_;
        ++column_;
        separated = true;
      }

      if (position_ == text_.size ())
        return token {token_type::eos, string (), separated, line_, column_};

      string_view s (text_.substr (position_));
      char c (s[0]);

      if (c == '\n')
      {
        token r {token_type::newline, string (), separated, line_, column_};

        ++position_;
        ++line_;
        column_ = 1;

        return r;
      }

      // A comment runs to the end of the line.
      //
      if (s.starts_with ("//"))
      {
        size_t n (s.find ('\n'));
        if (n == string_view::npos)
          n = s.size ();

        size_t e (n);
        while (space (s[e - 1]))
          --e;

        token r {token_type::comment,
                 string (s.substr (0, e)),
                 separated,
                 line_,
                 column_};

        position_ += n;
        column_ += n;

        return r;
      }

      if (s.starts_with ("/*"))
        throw syntax_error (line_, column_, "unsupported block comment");

      if (c == '#')
        throw syntax_error (line_, column_,
                            "unsupported preprocessor directive");

      if (c == '"')
        return take (token_type::string, scan_string (s), separated);

      if (size_t n = scan_number (s))
        return take (token_type::number, n, separated);

      if (size_t n = scan_identifier (s))
        return take (token_type::identifier, n, separated);

      for (string_view p: punctuators)
      {
        if (s.starts_with (p))
          return take (token_type::punctuation, p.size (), separated);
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
    take (token_type t, size_t n, bool separated)
    {
      token r {
        t, string (text_.substr (position_, n)), separated, line_, column_};

      position_ += n;
      column_ += n;

      return r;
    }

    size_t lexer::
    scan_string (string_view s) const
    {
      size_t i (1);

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

      // Fraction without the integral part, as in .3.
      //
      if (s[0] == '.')
      {
        size_t n (digits (1));
        return n != 1 ? n : 0;
      }

      size_t n (digits (0));

      if (n != 0 && n != s.size () && s[n] == '.')
        n = digits (n + 1);

      return n;
    }

    size_t lexer::
    scan_identifier (string_view s)
    {
      if (!alpha (s[0]))
        return 0;

      size_t n (1);
      while (n != s.size () && (alpha (s[n]) || digit (s[n])))
        ++n;

      return n;
    }

    // Source line: its code tokens followed by the comment, if any. A blank
    // line has neither.
    //
    struct line
    {
      vector<token> tokens;
      optional<string> comment;
    };

    // Menu source as the printer lays it out.
    //
    // We keep the line breaks of the source, except that an opening brace
    // after code goes to its own line as the build2 style has it. Note that
    // a brace list on one line, as in 'loadMenu { "ui_mp/main.menu" }',
    // stays as it is.
    //
    class document
    {
    public:
      // Throw syntax_error if the text is not a valid menu.
      //
      explicit
      document (string_view text);

      const vector<line>&
      lines () const {return lines_;}

    private:
      vector<line> lines_;
    };

    document::
    document (string_view text)
    {
      lexer l (text);
      line cur;

      // Append the current line, moving an opening brace at its end to a
      // line of its own. The comment goes with the brace.
      //
      auto append = [this, &cur] ()
      {
        if (cur.tokens.size () > 1 && cur.tokens.back ().value == "{")
        {
          line b;
          b.tokens.push_back (move (cur.tokens.back ()));
          b.comment = move (cur.comment);

          cur.tokens.pop_back ();
          cur.comment = nullopt;

          lines_.push_back (move (cur));
          lines_.push_back (move (b));
        }
        else
          lines_.push_back (move (cur));

        cur = line ();
      };

      for (bool done (false); !done; )
      {
        token t (l.next ());

        switch (t.type)
        {
          case token_type::newline:
          {
            append ();
            break;
          }
          case token_type::eos:
          {
            append ();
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

    // Return the position at which the expression of the line starts, if
    // the line holds one at its top level. That is the value of a function
    // definition and the value of an exp property.
    //
    // Elsewhere only parenthesized groups are expressions, as in
    // 'visible when (1);'. The rest is plain values and script arguments,
    // where a sign belongs to its number (think 'rect -150 -124 300 124').
    //
    optional<size_t>
    expression_start (const vector<token>& ts)
    {
      if (ts.size () < 2 || ts[0].type != token_type::identifier)
        return nullopt;

      if (ts[0].value == "value")
        return 1;

      if (ts[0].value == "exp")
      {
        bool component (
          ranges::find (component_properties, ts[1].value) !=
          ranges::end (component_properties));

        size_t n (component ? 3 : 2);

        if (n < ts.size ())
          return n;
      }

      return nullopt;
    }

    // Return true if a space separates the tokens of an expression. If unary
    // is true, then a is a unary operator.
    //
    bool
    spaced (const token& a, bool unary, const token& b)
    {
      // Attach separators and closing parentheses to what comes before
      // them, as in 'f (a, b);'.
      //
      if (b.type == token_type::punctuation &&
          (b.value == "," || b.value == ";" || closing (b)))
        return false;

      // Attach opening parentheses and prefix operators to what comes after
      // them, as in '!(-a)'.
      //
      if (opening (a) || unary ||
          (a.type == token_type::punctuation &&
           (a.value == "!" || a.value == "~")))
        return false;

      return true;
    }

    // Menu printer.
    //
    // Menus have no statement structure that the layout depends on: each
    // line is a property, a script statement, or a brace. So there is no
    // parser and the depth of a line is the number of braces open before it
    // (a closing brace being at the depth of its opening one).
    //
    // A line continues the one above if a parenthesis is open at its
    // beginning or if it doesn't start with a name or a brace, like the
    // rows of a columns property. A continuation line aligns after the
    // innermost open parenthesis, if any, and otherwise goes two columns in.
    // Comments take the indent of the code that follows them.
    //
    class printer
    {
    public:
      explicit
      printer (const document& d): document_ (d) {}

      // Return the text without the final newline.
      //
      string
      print ();

    private:
      // Print the code line updating the nesting state.
      //
      string
      print_code (const line&);

    private:
      const document& document_;

      // Nesting state: the brace depth after the last line, the indent of
      // the last line that didn't continue another (and whether it holds an
      // expression), and the continuation column of each parenthesis open
      // at the end of the last line.
      //
      size_t depth_ = 0;
      size_t indent_ = 0;
      bool expression_ = false;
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
        if (!ls[i].tokens.empty ())
          r[i] = print_code (ls[i]);
      }

      // Indent the comments to the code below them since that's what they
      // describe. Before a closing brace the code they describe is the end
      // of the block, one level deeper.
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

          if (l.comment)
            s = string (n, ' ') + *l.comment;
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
    print_code (const line& l)
    {
      const vector<token>& ts (l.tokens);

      // Figure out the indent. A closing brace that starts the line is at
      // the depth of its block.
      //
      size_t n;
      bool continuation;
      {
        size_t d (depth_);

        if (ts.front ().value == "}" && d != 0)
          --d;

        const token& f (ts.front ());
        bool head (f.type == token_type::identifier ||
                   f.value == "{"                  ||
                   f.value == "}");

        continuation = !groups_.empty () || !head;

        if (!groups_.empty ())
          n = groups_.back () + 1;
        else if (!head)
          n = indent_ + 2;
        else
          n = indent_ = d * 2;
      }

      // Print the tokens. In an expression we space them in the build2
      // style. Elsewhere we keep the source spacing, collapsing whitespace
      // to single spaces, with a space before the parenthesis of a call (as
      // in 'when (1)').
      //
      string r (n, ' ');
      {
        // A continuation line of an expression is all expression.
        //
        optional<size_t> es;

        if (!continuation)
        {
          es = expression_start (ts);
          expression_ = es.has_value ();
        }

        const token* p (nullptr); // Previous token.
        bool unary (false);       // Whether p is a unary operator.

        for (size_t i (0); i != ts.size (); ++i)
        {
          const token& t (ts[i]);

          bool expression (!groups_.empty () ||
                           (es && i >= *es) ||
                           (continuation && expression_));

          if (p != nullptr)
          {
            bool s;

            if (es && i == *es)
              s = true; // Property name and its value.
            else if (sign (*p) && t.type == token_type::number &&
                     digit (t.value[0]))
              s = t.separated; // See signed_literal().
            else if (expression)
              s = spaced (*p, unary, t);
            else
              s = t.separated ||
                  (opening (t) && p->type == token_type::identifier);

            if (s)
              r += ' ';
          }

          if (opening (t))
            groups_.push_back (r.size ());
          else if (closing (t) && !groups_.empty ())
            groups_.pop_back ();
          else if (t.value == "{")
            ++depth_;
          else if (t.value == "}" && depth_ != 0)
            --depth_;

          r += t.value;

          // A sign is unary at the beginning of an expression and after an
          // operator.
          //
          unary = expression &&
                  sign (t) &&
                  (p == nullptr || (es && i == *es) || !operand (*p));

          p = &t;
        }
      }

      // An opening parenthesis at the end of the line has nothing to align
      // with, so its continuation goes two columns in.
      //
      if (opening (ts.back ()))
        groups_.back () = n + 1;

      if (l.comment)
      {
        r += ' ';
        r += *l.comment;
      }

      return r;
    }

    // Return the text formatted without the final newline. Throw
    // syntax_error if it is not a valid menu.
    //
    string
    format_menu (string_view text)
    {
      document d (text);
      return printer (d).print ();
    }

    // Return the code tokens and comments of the text as the Linker sees
    // them, that is, with each signed literal as one number token.
    // Formatting must keep them as they are.
    //
    vector<token>
    signature (string_view text)
    {
      vector<token> r;
      lexer l (text);

      for (token t (l.next ()); t.type != token_type::eos; t = l.next ())
      {
        if (t.type == token_type::newline)
          continue;

        if (!r.empty () && signed_literal (r.back (), t))
        {
          r.back ().type = token_type::number;
          r.back ().value += t.value;
          continue;
        }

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

  // Usage: menu-fmt [--check] <file>...
  //
  // Format menu files in place following the build2 style with two-space
  // indentation and a single space between a property and its value.
  // Before writing a file we make sure that formatting keeps its tokens and
  // comments and that formatting the result again changes nothing. With
  // --check we only verify this, without writing.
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
             << "  info: usage: menu-fmt [--check] <file>..." << endl;
        return 1;
      }
      else
        files.emplace_back (a);
    }

    if (files.empty ())
    {
      cerr << "error: expected file argument" << endl
           << "  info: usage: menu-fmt [--check] <file>..." << endl;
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
        t = format_menu (text);

        if (!same (signature (text), signature (t)))
        {
          cerr << "error: token mismatch after formatting " << f << endl;
          r = 1;
          continue;
        }

        if (format_menu (t) != t)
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
  return menu::main (argc, argv);
}
