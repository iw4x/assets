scriptPrintln (channel, msg)
{
  setprintchannel (channel);
  println (msg);
  setprintchannel ("script");
}

debugPrintln (channel, msg)
{
  setprintchannel ("script_debug");
  println (msg);
  setprintchannel ("script");
}

draw_debug_line (start, end, timer)
{
  for (i = 0; i < timer * 20; i++)
  {
    line (start, end, (1, 1, 0.5));
    wait (0.05);
  }
}

waittillend (msg)
{
  self waittillmatch (msg, "end");
}

// Call the engine function level.func[func] without self, passing up to
// four parameters. If the game mode has no such function, then do nothing.
// Note that the parameters stop at the first undefined one.
//
noself_func (func, parm1, parm2, parm3, parm4)
{
  if (!isdefined (level.func))
    return;
  if (!isdefined (level.func[func]))
    return;

  if (!isdefined (parm1))
  {
    call [[level.func[func]]] ();
    return;
  }

  if (!isdefined (parm2))
  {
    call [[level.func[func]]] (parm1);
    return;
  }
  if (!isdefined (parm3))
  {
    call [[level.func[func]]] (parm1, parm2);
    return;
  }
  if (!isdefined (parm4))
  {
    call [[level.func[func]]] (parm1, parm2, parm3);
    return;
  }

  call [[level.func[func]]] (parm1, parm2, parm3, parm4);
}

// As noself_func() but call the function on self.
//
self_func (func, parm1, parm2, parm3, parm4)
{
  if (!isdefined (level.func[func]))
    return;

  if (!isdefined (parm1))
  {
    self call [[level.func[func]]] ();
    return;
  }

  if (!isdefined (parm2))
  {
    self call [[level.func[func]]] (parm1);
    return;
  }
  if (!isdefined (parm3))
  {
    self call [[level.func[func]]] (parm1, parm2);
    return;
  }
  if (!isdefined (parm4))
  {
    self call [[level.func[func]]] (parm1, parm2, parm3);
    return;
  }

  self call [[level.func[func]]] (parm1, parm2, parm3, parm4);
}

// Return a random vector with each component between -num/2 and num/2.
//
randomvector (num)
{
  return (randomfloat (num) - num * 0.5, randomfloat (num) - num * 0.5, randomfloat (num) - num * 0.5);
}

// Return a random vector with each component between num_min and num_max
// in magnitude, with a random sign.
//
randomvectorrange (num_min, num_max)
{
  assert (isdefined (num_min));
  assert (isdefined (num_max));

  x = randomfloatrange (num_min, num_max);
  if (randomint (2) == 0)
    x *= -1;

  y = randomfloatrange (num_min, num_max);
  if (randomint (2) == 0)
    y *= -1;

  z = randomfloatrange (num_min, num_max);
  if (randomint (2) == 0)
    z *= -1;

  return (x, y, z);
}

// Return the difference between two yaws, from 0 to 180 degrees.
//
angle_dif (oldangle, newangle)
{
  if (oldangle == newangle)
    return 0;

  while (newangle > 360)
    newangle -= 360;

  while (newangle < 0)
    newangle += 360;

  while (oldangle > 360)
    oldangle -= 360;

  while (oldangle < 0)
    oldangle += 360;

  olddif = undefined;
  newdif = undefined;

  if (newangle > 180)
    newdif = 360 - newangle;
  else
    newdif = newangle;

  if (oldangle > 180)
    olddif = 360 - oldangle;
  else
    olddif = oldangle;

  outerdif = newdif + olddif;
  innerdif = 0;

  if (newangle > oldangle)
    innerdif = newangle - oldangle;
  else
    innerdif = oldangle - newangle;

  if (innerdif < outerdif)
    return innerdif;
  else
    return outerdif;
}

sign (x)
{
  if (x >= 0)
    return 1;
  return -1;
}

track (spot_to_track)
{
  if (isdefined (self.current_target))
  {
    if (spot_to_track == self.current_target)
      return;
  }
  self.current_target = spot_to_track;
}

get_enemy_team (team)
{
  assertEx (team != "neutral", "Team must be allies or axis");

  teams = [];
  teams["axis"] = "allies";
  teams["allies"] = "axis";

  return teams[team];
}

clear_exception (type)
{
  assert (isdefined (self.exception[type]));
  self.exception[type] = anim.defaultException;
}

set_exception (type, func)
{
  assert (isdefined (self.exception[type]));
  self.exception[type] = func;
}

set_all_exceptions (exceptionFunc)
{
  keys = getArrayKeys (self.exception);
  for (i = 0; i < keys.size; i++)
  {
    self.exception[keys[i]] = exceptionFunc;
  }
}

cointoss ()
{
  return randomint (100) >= 50;
}

choose_from_weighted_array (values, weights)
{
  assert (values.size == weights.size);

  randomval = randomint (weights[weights.size - 1] + 1);

  for (i = 0; i < weights.size; i++)
  {
    if (randomval <= weights[i])
      return values[i];
  }
}

get_cumulative_weights (weights)
{
  cumulative_weights = [];

  sum = 0;
  for (i = 0; i < weights.size; i++)
  {
    sum += weights[i];
    cumulative_weights[i] = sum;
  }

  return cumulative_weights;
}

waittill_string (msg, ent)
{
  if (msg != "death")
    self endon ("death");

  ent endon ("die");
  self waittill (msg);
  ent notify ("returned", msg);
}

waittill_multiple (string1, string2, string3, string4, string5)
{
  self endon ("death");
  ent = spawnstruct ();
  ent.threads = 0;

  if (isdefined (string1))
  {
    self thread waittill_string (string1, ent);
    ent.threads++;
  }
  if (isdefined (string2))
  {
    self thread waittill_string (string2, ent);
    ent.threads++;
  }
  if (isdefined (string3))
  {
    self thread waittill_string (string3, ent);
    ent.threads++;
  }
  if (isdefined (string4))
  {
    self thread waittill_string (string4, ent);
    ent.threads++;
  }
  if (isdefined (string5))
  {
    self thread waittill_string (string5, ent);
    ent.threads++;
  }

  while (ent.threads)
  {
    ent waittill ("returned");
    ent.threads--;
  }

  ent notify ("die");
}

waittill_multiple_ents (ent1, string1, ent2, string2, ent3, string3, ent4, string4)
{
  self endon ("death");
  ent = spawnstruct ();
  ent.threads = 0;

  if (isdefined (ent1))
  {
    assert (isdefined (string1));
    ent1 thread waittill_string (string1, ent);
    ent.threads++;
  }
  if (isdefined (ent2))
  {
    assert (isdefined (string2));
    ent2 thread waittill_string (string2, ent);
    ent.threads++;
  }
  if (isdefined (ent3))
  {
    assert (isdefined (string3));
    ent3 thread waittill_string (string3, ent);
    ent.threads++;
  }
  if (isdefined (ent4))
  {
    assert (isdefined (string4));
    ent4 thread waittill_string (string4, ent);
    ent.threads++;
  }

  while (ent.threads)
  {
    ent waittill ("returned");
    ent.threads--;
  }

  ent notify ("die");
}

// Wait for the first of up to five notifies on self and return it. Note
// that we also end on death unless death is one of them.
//
waittill_any_return (string1, string2, string3, string4, string5)
{
  if ((!isdefined (string1) || string1 != "death") &&
      (!isdefined (string2) || string2 != "death") &&
      (!isdefined (string3) || string3 != "death") &&
      (!isdefined (string4) || string4 != "death") &&
      (!isdefined (string5) || string5 != "death"))
    self endon ("death");

  ent = spawnstruct ();

  if (isdefined (string1))
    self thread waittill_string (string1, ent);

  if (isdefined (string2))
    self thread waittill_string (string2, ent);

  if (isdefined (string3))
    self thread waittill_string (string3, ent);

  if (isdefined (string4))
    self thread waittill_string (string4, ent);

  if (isdefined (string5))
    self thread waittill_string (string5, ent);

  ent waittill ("returned", msg);
  ent notify ("die");
  return msg;
}

// As waittill_any_return() but return "timeout" once timeOut seconds pass.
//
waittill_any_timeout (timeOut, string1, string2, string3, string4, string5)
{
  if ((!isdefined (string1) || string1 != "death") &&
      (!isdefined (string2) || string2 != "death") &&
      (!isdefined (string3) || string3 != "death") &&
      (!isdefined (string4) || string4 != "death") &&
      (!isdefined (string5) || string5 != "death"))
    self endon ("death");

  ent = spawnstruct ();

  if (isdefined (string1))
    self thread waittill_string (string1, ent);

  if (isdefined (string2))
    self thread waittill_string (string2, ent);

  if (isdefined (string3))
    self thread waittill_string (string3, ent);

  if (isdefined (string4))
    self thread waittill_string (string4, ent);

  if (isdefined (string5))
    self thread waittill_string (string5, ent);

  ent thread _timeout (timeOut);

  ent waittill ("returned", msg);
  ent notify ("die");
  return msg;
}

_timeout (delay)
{
  self endon ("die");

  wait (delay);
  self notify ("returned", "timeout");
}

// Wait for string1 on self. Note that the other notifies end the calling
// thread.
//
waittill_any (string1, string2, string3, string4, string5, string6, string7, string8)
{
  assert (isdefined (string1));

  if (isdefined (string2))
    self endon (string2);

  if (isdefined (string3))
    self endon (string3);

  if (isdefined (string4))
    self endon (string4);

  if (isdefined (string5))
    self endon (string5);

  if (isdefined (string6))
    self endon (string6);

  if (isdefined (string7))
    self endon (string7);

  if (isdefined (string8))
    self endon (string8);

  self waittill (string1);
}

waittill_any_ents (ent1, string1, ent2, string2, ent3, string3, ent4, string4, ent5, string5, ent6, string6, ent7, string7)
{
  assert (isdefined (ent1));
  assert (isdefined (string1));

  if ((isdefined (ent2)) && (isdefined (string2)))
    ent2 endon (string2);

  if ((isdefined (ent3)) && (isdefined (string3)))
    ent3 endon (string3);

  if ((isdefined (ent4)) && (isdefined (string4)))
    ent4 endon (string4);

  if ((isdefined (ent5)) && (isdefined (string5)))
    ent5 endon (string5);

  if ((isdefined (ent6)) && (isdefined (string6)))
    ent6 endon (string6);

  if ((isdefined (ent7)) && (isdefined (string7)))
    ent7 endon (string7);

  ent1 waittill (string1);
}

// Return true while flashEndTime lies ahead.
//
isFlashed ()
{
  if (!isdefined (self.flashEndTime))
    return false;

  return gettime () < self.flashEndTime;
}

// Return true if the flag is initialized.
//
flag_exist (message)
{
  return isdefined (level.flag[message]);
}

// Return the state of the flag, which must be initialized.
//
// @@ We take no entity, so the entity test of flag_wait() reads the level
// flag.
//

flag (message)
{
  assertEx (isdefined (message), "Tried to check flag but the flag was not defined.");
  assertEx (isdefined (level.flag[message]), "Tried to check flag " + message + " but the flag was not initialized.");

  return level.flag[message];
}

init_flags ()
{
  level.flag = [];
  level.flags_lock = [];
  level.generic_index = 0;

  if (!isdefined (level.sp_stat_tracking_func))
    level.sp_stat_tracking_func = ::empty_init_func;

  level.flag_struct = spawnstruct ();
  level.flag_struct assign_unique_id ();
}

// Initialize the flag clear. Note that a flag with the aa_ prefix also
// starts level.sp_stat_tracking_func.
//
flag_init (message)
{
  if (!isDefined (level.flag))
  {
    init_flags ();
  }

  /#
  if (isdefined (level.first_frame) && level.first_frame == -1)
    assertEx (!isDefined (level.flag[message]), "Attempt to reinitialize existing message: " + message);
  #/

  level.flag[message] = false;
  /#
  #/
  if (!isdefined (level.trigger_flags))
  {
    init_trigger_flags ();
    level.trigger_flags[message] = [];
  }
  else if (!isdefined (level.trigger_flags[message]))
  {
    level.trigger_flags[message] = [];
  }

  if (issuffix (message, "aa_"))
  {
    thread [[level.sp_stat_tracking_func]] (message);
  }
}

empty_init_func (empty)
{
}

// @@ issuffix() tests for a prefix.
//
issuffix (msg, suffix)
{
  if (suffix.size > msg.size)
    return false;

  for (i = 0; i < suffix.size; i++)
  {
    if (msg[i] != suffix[i])
      return false;
  }
  return true;
}
// Set the flag and notify its waiters, passing setter if given.
//
flag_set (message, setter)
{
  /#
  assertEx (isDefined (level.flag[message]), "Attempt to set a flag before calling flag_init: " + message);
  #/

  level.flag[message] = true;
  set_trigger_flag_permissions (message);

  // The notify comes last, since the waiters run as soon as it goes out.
  //
  if (isdefined (setter))
  {
    level notify (message, setter);
  }
  else
  {
    level notify (message);
  }
}

assign_unique_id ()
{
  self.unique_id = "generic" + level.generic_index;
  level.generic_index++;
}

// Wait until the flag is set and return its setter, if any.
//
flag_wait (msg, entity)
{
  other = undefined;
  while (!flag (msg))
  {
    other = undefined;
    level waittill (msg, other);

    // With entity, we also stop once the flag is set for it.
    //
    if (isdefined (entity) && flag (msg, entity))
      break;
  }
  if (isdefined (other))
    return other;
}

// Clear the flag. Note that a clear flag sends no notify.
//
flag_clear (message)
{
  /#
  assertEx (isDefined (level.flag[message]), "Attempt to set a flag before calling flag_init: " + message);
  #/
  if (!flag (message))
    return;

  level.flag[message] = false;

  set_trigger_flag_permissions (message);
  level notify (message); // Last, as in flag_set().
}

flag_waitopen (msg)
{
  while (flag (msg))
    level waittill (msg);
}

// Wait for msg2 on self. Note that msg1 ends the calling thread.
//
waittill_either (msg1, msg2)
{
  self endon (msg1);
  self waittill (msg2);
}

// Thread process on each entity with up to nine parameters. Note that the
// parameters stop at the first undefined one.
//
array_thread (entities, process, var1, var2, var3, var4, var5, var6, var7, var8, var9)
{
  if (!isdefined (var1))
  {
    foreach (ent in entities)
      ent thread [[process]] ();
    return;
  }

  if (!isdefined (var2))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1);
    return;
  }

  if (!isdefined (var3))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2);
    return;
  }

  if (!isdefined (var4))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3);
    return;
  }

  if (!isdefined (var5))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3, var4);
    return;
  }

  if (!isdefined (var6))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3, var4, var5);
    return;
  }

  if (!isdefined (var7))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3, var4, var5, var6);
    return;
  }

  if (!isdefined (var8))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3, var4, var5, var6, var7);
    return;
  }

  if (!isdefined (var9))
  {
    foreach (ent in entities)
      ent thread [[process]] (var1, var2, var3, var4, var5, var6, var7, var8);
    return;
  }

  foreach (ent in entities)
    ent thread [[process]] (var1, var2, var3, var4, var5, var6, var7, var8, var9);
  return;
}

// Call the engine function process on each entity with up to three
// parameters.
//
array_call (entities, process, var1, var2, var3)
{
  if (isdefined (var3))
  {
    foreach (ent in entities)
      ent call [[process]] (var1, var2, var3);

    return;
  }

  if (isdefined (var2))
  {
    foreach (ent in entities)
      ent call [[process]] (var1, var2);

    return;
  }

  if (isdefined (var1))
  {
    foreach (ent in entities)
      ent call [[process]] (var1);

    return;
  }

  foreach (ent in entities)
    ent call [[process]] ();
}

// As array_thread().
//
array_thread4 (entities, process, var1, var2, var3, var4)
{
  array_thread (entities, process, var1, var2, var3, var4);
}

// As array_thread().
//
array_thread5 (entities, process, var1, var2, var3, var4, var5)
{
  array_thread (entities, process, var1, var2, var3, var4, var5);
}

// Return array without its undefined elements, keyed from 0.
//

remove_undefined_from_array (array)
{
  newarray = [];
  for (i = 0; i < array.size; i++)
  {
    if (!isdefined (array[i]))
      continue;
    newarray[newarray.size] = array[i];
  }
  return newarray;
}

// Turn on the triggers with name under the key type, else self. Note that
// this puts back the origin that trigger_off() moved.
//
trigger_on (name, type)
{
  if (isdefined (name) && isdefined (type))
  {
    ents = getentarray (name, type);
    array_thread (ents, ::trigger_on_proc);
  }
  else
    self trigger_on_proc ();
}

trigger_on_proc ()
{
  if (isDefined (self.realOrigin))
    self.origin = self.realOrigin;
  self.trigger_off = undefined;
}

// Turn off the triggers with name under the key type, else self, by
// moving them 10000 units down.
//
trigger_off (name, type)
{
  if (isdefined (name) && isdefined (type))
  {
    ents = getentarray (name, type);
    array_thread (ents, ::trigger_off_proc);
  }
  else
    self trigger_off_proc ();
}

trigger_off_proc ()
{
  if (!isDefined (self.realOrigin))
    self.realOrigin = self.origin;

  if (self.origin == self.realorigin)
    self.origin += (0, 0, -10000);
  self.trigger_off = true;
}

// Turn the triggers that wait on msg on and off by their script_flag_true
// and script_flag_false flags.
//
set_trigger_flag_permissions (msg)
{
  // Note that we can run before the trigger flags exist, since an AI can
  // set a flag that early.
  //
  if (!isdefined (level.trigger_flags))
    return;

  // Updating here is cheaper than a thread per trigger.
  //
  level.trigger_flags[msg] = remove_undefined_from_array (level.trigger_flags[msg]);
  array_thread (level.trigger_flags[msg], ::update_trigger_based_on_flags);
}

update_trigger_based_on_flags ()
{
  true_on = true;
  if (isdefined (self.script_flag_true))
  {
    true_on = false;
    tokens = create_flags_and_return_tokens (self.script_flag_true);

    // One set flag turns the trigger on.
    //
    foreach (token in tokens)
    {
      if (flag (token))
      {
        true_on = true;
        break;
      }
    }
  }

  false_on = true;
  if (isdefined (self.script_flag_false))
  {
    tokens = create_flags_and_return_tokens (self.script_flag_false);

    // One set flag turns the trigger off.
    //
    foreach (token in tokens)
    {
      if (flag (token))
      {
        false_on = false;
        break;
      }
    }
  }

  [[level.trigger_func[true_on && false_on]]] ();
}

create_flags_and_return_tokens (flags)
{
  tokens = strtok (flags, " ");

  // Initialize the flags that the level did not.
  //
  for (i = 0; i < tokens.size; i++)
  {
    if (!isdefined (level.flag[tokens[i]]))
    {
      flag_init (tokens[i]);
    }
  }

  return tokens;
}

init_trigger_flags ()
{
  level.trigger_flags = [];
  level.trigger_func[true] = ::trigger_on;
  level.trigger_func[false] = ::trigger_off;
}

// Return the one struct with name under the key type, undefined if there
// is none. More than one struct asserts. Note that struct_class_init() must
// have run.
//

getstruct (name, type)
{
  assertex (isdefined (name) && isdefined (type), "Did not fill in name and type");
  assertEx (isdefined (level.struct_class_names), "Tried to getstruct before the structs were init");

  array = level.struct_class_names[type][name];
  if (!isdefined (array))
  {
    return undefined;
  }

  if (array.size > 1)
  {
    assertMsg ("getstruct used for more than one struct of type " + type + " called " + name + ".");
    return undefined;
  }
  return array[0];
}

// As getstruct() but return all the structs, an empty array if there are
// none.
//

getstructarray (name, type)
{
  assertEx (isdefined (level.struct_class_names), "Tried to getstruct before the structs were init");

  array = level.struct_class_names[type][name];
  if (!isdefined (array))
    return [];
  return array;
}

struct_class_init ()
{
  assertEx (!isdefined (level.struct_class_names), "level.struct_class_names is being initialized in the wrong place! It shouldn't be initialized yet.");

  level.struct_class_names = [];
  level.struct_class_names["target"] = [];
  level.struct_class_names["targetname"] = [];
  level.struct_class_names["script_noteworthy"] = [];
  level.struct_class_names["script_linkname"] = [];

  foreach (struct in level.struct)
  {
    if (isdefined (struct.targetname))
    {
      if (!isdefined (level.struct_class_names["targetname"][struct.targetname]))
        level.struct_class_names["targetname"][struct.targetname] = [];

      size = level.struct_class_names["targetname"][struct.targetname].size;
      level.struct_class_names["targetname"][struct.targetname][size] = struct;
    }
    if (isdefined (struct.target))
    {
      if (!isdefined (level.struct_class_names["target"][struct.target]))
        level.struct_class_names["target"][struct.target] = [];

      size = level.struct_class_names["target"][struct.target].size;
      level.struct_class_names["target"][struct.target][size] = struct;
    }
    if (isdefined (struct.script_noteworthy))
    {
      if (!isdefined (level.struct_class_names["script_noteworthy"][struct.script_noteworthy]))
        level.struct_class_names["script_noteworthy"][struct.script_noteworthy] = [];

      size = level.struct_class_names["script_noteworthy"][struct.script_noteworthy].size;
      level.struct_class_names["script_noteworthy"][struct.script_noteworthy][size] = struct;
    }
    if (isdefined (struct.script_linkname))
    {
      assertex (!isdefined (level.struct_class_names["script_linkname"][struct.script_linkname]), "Two structs have the same linkname");
      level.struct_class_names["script_linkname"][struct.script_linkname][0] = struct;
    }
  }
}

fileprint_start (file)
{
  /#
  filename = file;
  level.fileprint = 1;
  level.fileprintlinecount = 0;
  level.fileprint_filename = filename;
  #/
}

// Start a .map export with the header and a blank worldspawn. Note that
// the file prints in developer builds only.
//

fileprint_map_start ()
{
  /#
  level.fileprint_mapentcount = 0;
  fileprint_map_header (true);
  #/
}

fileprint_map_header (bInclude_blank_worldspawn)
{
  if (!isdefined (bInclude_blank_worldspawn))
    bInclude_blank_worldspawn = false;

  /#
  fileprint_launcher ("iwmap 6");
  fileprint_launcher ("\"000_Global\" flags  active");
  fileprint_launcher ("\"The Map\" flags");

  if (!bInclude_blank_worldspawn)
    return;

  fileprint_map_entity_start ();
  fileprint_map_keypairprint ("classname", "worldspawn");
  fileprint_map_entity_end ();

  #/
}

// Print the key and value pair to the open map file.
//

fileprint_map_keypairprint (key1, key2)
{
  /#
  fileprint_launcher ("\"" + key1 + "\" \"" + key2 + "\"");
  #/
}

// Open the next numbered entity of the map file.
//

fileprint_map_entity_start ()
{
  /#
  assert (isdefined (level.fileprint_mapentcount), "need to start a map with fileprint_map_start() first");
  assert (!isdefined (level.fileprint_entitystart));
  level.fileprint_entitystart = true;
  fileprint_launcher ("entity " + level.fileprint_mapentcount);
  fileprint_launcher ("{");
  level.fileprint_mapentcount++;
  #/
}

// Close the open entity, which the next one needs.
//

fileprint_map_entity_end ()
{
  /#
  fileprint_launcher ("}");
  level.fileprint_entitystart = undefined;
  #/
}

// Return vector in the map file format, its components apart by spaces.
// Note that outside developer builds we return nothing.
//

fileprint_radiant_vec (vector)
{
  /#
  string = "" + vector[0] + " " + vector[1] + " " + vector[2] + "";
  return string;
  #/
}

vector_multiply (vec, dif)
{
  vec = (vec[0] * dif, vec[1] * dif, vec[2] * dif);
  return vec;
}

// Return ents without the elements equal to remover, keyed from 0.
//
array_remove (ents, remover)
{
  newents = [];
  foreach (index in ents)
  {
    if (index != remover)
      newents[newents.size] = index;
  }

  return newents;
}

// As array_remove() for each element of remover_array.
//
array_remove_array (ents, remover_array)
{
  foreach (remover in remover_array)
    ents = array_remove (ents, remover);

  return ents;
}

// @@ Same as remove_undefined_from_array().
//
array_removeUndefined (array)
{
  newArray = [];
  for (i = 0; i < array.size; i++)
  {
    if (!isdefined (array[i]))
      continue;
    newArray[newArray.size] = array[i];
  }

  return newArray;
}

// Thread process on level for each element, which it gets as its first
// parameter, with up to three more parameters.
//
array_levelthread (array, process, var1, var2, var3)
{
  if (isdefined (var3))
  {
    foreach (ent in array)
      thread [[process]] (ent, var1, var2, var3);

    return;
  }

  if (isdefined (var2))
  {
    foreach (ent in array)
      thread [[process]] (ent, var1, var2);

    return;
  }

  if (isdefined (var1))
  {
    foreach (ent in array)
      thread [[process]] (ent, var1);

    return;
  }

  foreach (ent in array)
    thread [[process]] (ent);
}

// As array_levelthread() but call the engine function process.
//
array_levelcall (array, process, var1, var2, var3)
{
  if (isdefined (var3))
  {
    foreach (ent in array)
      call [[process]] (ent, var1, var2, var3);

    return;
  }

  if (isdefined (var2))
  {
    foreach (ent in array)
      call [[process]] (ent, var1, var2);

    return;
  }

  if (isdefined (var1))
  {
    foreach (ent in array)
      call [[process]] (ent, var1);

    return;
  }

  foreach (ent in array)
    call [[process]] (ent);
}

// Return array with ent appended. An undefined ent leaves array as is, and
// an undefined array starts a new one.
//
add_to_array (array, ent)
{
  if (!isdefined (ent))
    return array;

  if (!isdefined (array))
    array[0] = ent;
  else
    array[array.size] = ent;

  return array;
}

// Assert that the flag is still clear.
//
flag_assert (msg)
{
  assertEx (!flag (msg), "Flag " + msg + " set too soon!");
}

// Wait until one of the two flags is set.
//
flag_wait_either (flag1, flag2)
{
  for (;;)
  {
    if (flag (flag1))
      return;
    if (flag (flag2))
      return;

    level waittill_either (flag1, flag2);
  }
}

// As flag_wait_either() but return the flag that got set.
//
flag_wait_either_return (flag1, flag2)
{
  for (;;)
  {
    if (flag (flag1))
      return flag1;
    if (flag (flag2))
      return flag2;

    msg = level waittill_any_return (flag1, flag2);
    return msg;
  }
}

// Wait until one of two to six flags is set.
//
flag_wait_any (flag1, flag2, flag3, flag4, flag5, flag6)
{
  array = [];
  if (isdefined (flag6))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
    array[array.size] = flag5;
    array[array.size] = flag6;
  }
  else if (isdefined (flag5))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
    array[array.size] = flag5;
  }
  else if (isdefined (flag4))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
  }
  else if (isdefined (flag3))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
  }
  else if (isdefined (flag2))
  {
    flag_wait_either (flag1, flag2);
    return;
  }
  else
  {
    assertmsg ("flag_wait_any() needs at least 2 flags passed to it");
    return;
  }

  for (;;)
  {
    for (i = 0; i < array.size; i++)
    {
      if (flag (array[i]))
        return;
    }

    level waittill_any (flag1, flag2, flag3, flag4, flag5, flag6);
  }
}

// As flag_wait_any() but return the flag that got set.
//
flag_wait_any_return (flag1, flag2, flag3, flag4, flag5, flag6)
{
  array = [];
  if (isdefined (flag6))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
    array[array.size] = flag5;
    array[array.size] = flag6;
  }
  else if (isdefined (flag5))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
    array[array.size] = flag5;
  }
  else if (isdefined (flag4))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
    array[array.size] = flag4;
  }
  else if (isdefined (flag3))
  {
    array[array.size] = flag1;
    array[array.size] = flag2;
    array[array.size] = flag3;
  }
  else if (isdefined (flag2))
  {
    msg = flag_wait_either_return (flag1, flag2);
    return msg;
  }
  else
  {
    assertmsg ("flag_wait_any_return() needs at least 2 flags passed to it");
    return;
  }

  for (;;)
  {
    for (i = 0; i < array.size; i++)
    {
      if (flag (array[i]))
        return array[i];
    }

    msg = level waittill_any_return (flag1, flag2, flag3, flag4, flag5, flag6);
    return msg;
  }
}

// Wait until all of up to four flags are set.
//
flag_wait_all (flag1, flag2, flag3, flag4)
{
  if (isdefined (flag1))
    flag_wait (flag1);

  if (isdefined (flag2))
    flag_wait (flag2);

  if (isdefined (flag3))
    flag_wait (flag3);

  if (isdefined (flag4))
    flag_wait (flag4);
}

// Wait until the flag is set, for at most timer seconds.
//
flag_wait_or_timeout (flagname, timer)
{
  timerMS = timer * 1000;
  start_time = GetTime ();

  for (;;)
  {
    if (flag (flagname))
    {
      break;
    }

    if (GetTime () >= start_time + timerMS)
    {
      break;
    }

    timeRemaining = timerMS - (GetTime () - start_time);
    timeRemainingSecs = timeRemaining / 1000;
    wait_for_flag_or_time_elapses (flagname, timeRemainingSecs);
  }
}

// As flag_wait_or_timeout() but wait for the flag to clear.
//
// @@ Each pass waits the whole timer again, so the total wait can run past
// timer.
//
flag_waitopen_or_timeout (flagname, timer)
{
  start_time = gettime ();
  for (;;)
  {
    if (!flag (flagname))
      break;

    if (gettime () >= start_time + timer * 1000)
      break;

    wait_for_flag_or_time_elapses (flagname, timer);
  }
}

wait_for_flag_or_time_elapses (flagname, timer)
{
  level endon (flagname);
  wait (timer);
}

// Call the engine function func on self with up to four parameters after
// timer seconds, in a thread of its own. Note that in single player the
// death of self cancels the call.
//

delayCall (timer, func, param1, param2, param3, param4)
{
  thread delayCall_proc (func, timer, param1, param2, param3, param4);
}

delayCall_proc (func, timer, param1, param2, param3, param4)
{
  if (isSP ())
    self endon ("death");

  wait (timer);
  if (isdefined (param4))
    self call [[func]] (param1, param2, param3, param4);
  else if (isdefined (param3))
    self call [[func]] (param1, param2, param3);
  else if (isdefined (param2))
    self call [[func]] (param1, param2);
  else if (isdefined (param1))
    self call [[func]] (param1);
  else
    self call [[func]] ();
}

// As delayCall() but call func without self.
//

noself_delayCall (timer, func, param1, param2, param3, param4)
{
  thread noself_delayCall_proc (func, timer, param1, param2, param3, param4);
}

noself_delayCall_proc (func, timer, param1, param2, param3, param4)
{
  wait (timer);
  if (isdefined (param4))
    call [[func]] (param1, param2, param3, param4);
  else if (isdefined (param3))
    call [[func]] (param1, param2, param3);
  else if (isdefined (param2))
    call [[func]] (param1, param2);
  else if (isdefined (param1))
    call [[func]] (param1);
  else
    call [[func]] ();
}

// Return true unless the map name starts with mp_. Note that we cache the
// answer.
//
isSP ()
{
  if (!isdefined (level.isSP))
    level.isSP = !(string_starts_with (getdvar ("mapname"), "mp_"));

  return level.isSP;
}

// Return true if string starts with start, ignoring case.
//
string_starts_with (string, start)
{
  assert (isdefined (string));
  assert (isdefined (start));
  if (string.size < start.size)
    return false;

  for (i = 0; i < start.size; i++)
  {
    if (tolower (string[i]) != tolower (start[i]))
      return false;
  }

  return true;
}

plot_points (plotpoints, r, g, b, timer)
{
  lastpoint = plotpoints[0];
  if (!isdefined (r))
    r = 1;
  if (!isdefined (g))
    g = 1;
  if (!isdefined (b))
    b = 1;
  if (!isdefined (timer))
    timer = 0.05;
  for (i = 1; i < plotpoints.size; i++)
  {
    thread draw_line_for_time (lastpoint, plotpoints[i], r, g, b, timer);
    lastpoint = plotpoints[i];
  }
}

draw_line_for_time (org1, org2, r, g, b, timer)
{
  timer = gettime () + (timer * 1000);
  while (gettime () < timer)
  {
    line (org1, org2, (r, g, b), 1);
    wait .05;
  }
}

// Return array2 appended to array1, keyed from 0. Note that duplicates
// stay.
//
array_combine (array1, array2)
{
  array3 = [];
  foreach (item in array1)
  {
    array3[array3.size] = item;
  }
  foreach (item in array2)
  {
    array3[array3.size] = item;
  }
  return array3;
}

// Return the yaw of angle alone.
//
flat_angle (angle)
{
  rangle = (0, angle[1], 0);
  return rangle;
}

// Return org with z set to 0.
//
flat_origin (org)
{
  rorg = (org[0], org[1], 0);
  return rorg;
}

draw_arrow_time (start, end, color, duration)
{
  level endon ("newpath");
  pts = [];
  angles = vectortoangles (start - end);
  right = anglestoright (angles);
  forward = anglestoforward (angles);
  up = anglestoup (angles);

  dist = distance (start, end);
  arrow = [];
  range = 0.1;

  arrow[0] = start;
  arrow[1] = start + vector_multiply (right, dist * (range)) + vector_multiply (forward, dist * -0.1);
  arrow[2] = end;
  arrow[3] = start + vector_multiply (right, dist * (-1 * range)) + vector_multiply (forward, dist * -0.1);

  arrow[4] = start;
  arrow[5] = start + vector_multiply (up, dist * (range)) + vector_multiply (forward, dist * -0.1);
  arrow[6] = end;
  arrow[7] = start + vector_multiply (up, dist * (-1 * range)) + vector_multiply (forward, dist * -0.1);
  arrow[8] = start;

  r = color[0];
  g = color[1];
  b = color[2];

  plot_points (arrow, r, g, b, duration);
}

// Return the entities whose script_linkname is in the script_linkto list
// of self.
//
get_linked_ents ()
{
  array = [];

  if (isdefined (self.script_linkto))
  {
    linknames = get_links ();
    foreach (name in linknames)
    {
      entities = getentarray (name, "script_linkname");
      if (entities.size > 0)
        array = array_combine (array, entities);
    }
  }

  return array;
}

// As get_linked_ents() but assert that there is one and return it.
//
get_linked_ent ()
{
  array = get_linked_ents ();
  assert (array.size == 1);
  assert (isdefined (array[0]));
  return array[0];
}

// Return the space-separated script_linkto names of self.
//
get_links ()
{
  return strtok (self.script_linkTo, " ");
}

// Thread func on everything with targetname msg, which covers the structs
// and both kinds of nodes besides the entities.
//

run_thread_on_targetname (msg, func, param1, param2, param3)
{
  array = getentarray (msg, "targetname");
  array_thread (array, func, param1, param2, param3);

  array = getstructarray (msg, "targetname");
  array_thread (array, func, param1, param2, param3);

  array = call [[level.getNodeArrayFunction]] (msg, "targetname");
  array_thread (array, func, param1, param2, param3);

  array = getvehiclenodearray (msg, "targetname");
  array_thread (array, func, param1, param2, param3);
}

// As run_thread_on_targetname() for script_noteworthy.
//

run_thread_on_noteworthy (msg, func, param1, param2, param3)
{
  array = getentarray (msg, "script_noteworthy");
  array_thread (array, func, param1, param2, param3);

  array = getstructarray (msg, "script_noteworthy");
  array_thread (array, func, param1, param2, param3);

  array = call [[level.getNodeArrayFunction]] (msg, "script_noteworthy");
  array_thread (array, func, param1, param2, param3);

  array = getvehiclenodearray (msg, "script_noteworthy");
  array_thread (array, func, param1, param2, param3);
}

// Draw an arrow from start to end for one frame.
//

draw_arrow (start, end, color)
{
  level endon ("newpath");
  pts = [];
  angles = vectortoangles (start - end);
  right = anglestoright (angles);
  forward = anglestoforward (angles);

  dist = distance (start, end);
  arrow = [];
  range = 0.05;
  arrow[0] = start;
  arrow[1] = start + vector_multiply (right, dist * (range)) + vector_multiply (forward, dist * -0.2);
  arrow[2] = end;
  arrow[3] = start + vector_multiply (right, dist * (-1 * range)) + vector_multiply (forward, dist * -0.2);

  for (p = 0; p < 4; p++)
  {
    nextpoint = p + 1;
    if (nextpoint >= 4)
      nextpoint = 0;
    line (arrow[p], arrow[nextpoint], color, 1.0);
  }
}

// Return value clamped to the range. Note that swapped bounds work.
//
// @@ An undefined bound fails the swap test before the checks for it.
//
cap_value (value, minValue, maxValue)
{
  assert (isdefined (value));

  if (minValue > maxValue)
    return cap_value (value, maxValue, minValue);

  assert (minValue <= maxValue);

  if (isdefined (minValue) && (value < minValue))
    return minValue;

  if (isdefined (maxValue) && (value > maxValue))
    return maxValue;

  return value;
}

// Return level._effect[fx], asserting that it exists.
//
getfx (fx)
{
  assertEx (isdefined (level._effect[fx]), "Fx " + fx + " is not defined in level._effect.");
  return level._effect[fx];
}

fxExists (fx)
{
  return isdefined (level._effect[fx]);
}

// @@ Nothing prints the lines we record.
//
print_csv_asset (asset, type)
{
  fileline = type + "," + asset;
  if (isdefined (level.csv_lines[fileline]))
    return;
  level.csv_lines[fileline] = true;
}

fileprint_csv_start (file)
{
  /#
  file = "scriptgen/" + file + ".csv";
  level.csv_lines = [];
  #/
}

_loadfx (effect)
{
  return loadfx (effect);
}

// Return the last weapon of the player, which saved_lastWeapon holds.
//
getLastWeapon ()
{
  assert (isDefined (self.saved_lastWeapon));

  return self.saved_lastWeapon;
}

// Refill the ammo of the player (level.player by default) when it runs
// low. Note that this runs in developer builds only and the UnlimitedAmmoOff
// dvar pauses it.
//
PlayerUnlimitedAmmoThread ()
{
  /#
  if (!isdefined (self) || self == level || self.code_classname != "player")
    player = level.player;
  else
    player = self;

  assert (isdefined (player));

  while (1)
  {
    wait .5;

    if (getdvar ("UnlimitedAmmoOff") == "1")
      continue;

    currentWeapon = player getCurrentWeapon ();
    if (currentWeapon != "none")
    {
      currentAmmo = player GetFractionMaxAmmo (currentWeapon);
      if (currentAmmo < 0.2)
        player GiveMaxAmmo (currentWeapon);
    }
    currentoffhand = player GetCurrentOffhand ();
    if (currentoffhand != "none")
    {
      currentAmmo = player GetFractionMaxAmmo (currentoffhand);
      if (currentAmmo < 0.4)
        player GiveMaxAmmo (currentoffhand);
    }
  }
  #/
}

isUsabilityEnabled ()
{
  return (!self.disabledUsability);
}

_disableUsability ()
{
  self.disabledUsability++;
  self DisableUsability ();
}

_enableUsability ()
{
  self.disabledUsability--;

  assert (self.disabledUsability >= 0);

  if (!self.disabledUsability)
    self EnableUsability ();
}

resetUsability ()
{
  self.disabledUsability = 0;
  self EnableUsability ();
}

_disableWeapon ()
{
  self.disabledWeapon++;
  self disableWeapons ();
}

_enableWeapon ()
{
  self.disabledWeapon--;

  assert (self.disabledWeapon >= 0);

  if (!self.disabledWeapon)
    self enableWeapons ();
}

isWeaponEnabled ()
{
  return (!self.disabledWeapon);
}

_disableWeaponSwitch ()
{
  self.disabledWeaponSwitch++;
  self disableWeaponSwitch ();
}

_enableWeaponSwitch ()
{
  self.disabledWeaponSwitch--;

  assert (self.disabledWeaponSwitch >= 0);

  if (!self.disabledWeaponSwitch)
    self enableWeaponSwitch ();
}

isWeaponSwitchEnabled ()
{
  return (!self.disabledWeaponSwitch);
}

_disableOffhandWeapons ()
{
  self.disabledOffhandWeapons++;
  self DisableOffhandWeapons ();
}

_enableOffhandWeapons ()
{
  self.disabledOffhandWeapons--;

  assert (self.disabledOffhandWeapons >= 0);

  if (!self.disabledOffhandWeapons)
    self EnableOffhandWeapons ();
}

isOffhandWeaponEnabled ()
{
  return (!self.disabledOffhandWeapons);
}

// Return a random element of array, undefined if it is empty. Note that
// the keys can be strings with gaps.
//
random (array)
{
  newarray = [];
  foreach (index, value in array)
  {
    newarray[newarray.size] = value;
  }

  if (!newarray.size)
    return undefined;

  return newarray[randomint (newarray.size)];
}

// Return a hidden tag_origin model at the origin and angles of self, where
// it has them.
//
spawn_tag_origin ()
{
  tag_origin = spawn ("script_model", (0, 0, 0));
  tag_origin setmodel ("tag_origin");
  tag_origin hide ();
  if (isdefined (self.origin))
    tag_origin.origin = self.origin;
  if (isdefined (self.angles))
    tag_origin.angles = self.angles;

  return tag_origin;
}

// Wait timer seconds. Note that msg on self ends the calling thread.
//
waittill_notify_or_timeout (msg, timer)
{
  self endon (msg);
  wait (timer);
}

// Start a file that the launcher writes from our prints. Note that only
// one file can be open at a time.
//

fileprint_launcher_start_file ()
{
  AssertEx (!isdefined (level.fileprint_launcher), "Can't open more than one file at a time to print through launcher.");
  level.fileprintlauncher_linecount = 0;
  level.fileprint_launcher = true;
  fileprint_launcher ("GAMEPRINTSTARTFILE:");
}

// Print a line of the open file to the launcher, pausing a frame after
// every 200 lines.
//

fileprint_launcher (string)
{
  assert (isdefined (level.fileprintlauncher_linecount));
  level.fileprintlauncher_linecount++;
  if (level.fileprintlauncher_linecount > 200)
  {
    wait .05;
    level.fileprintlauncher_linecount = 0;
  }
  println ("LAUNCHERPRINTLN:" + string);
}

// Have the launcher save the open file at file_relative_to_game, waiting
// up to 4 seconds. Return true if it succeeded.
//

fileprint_launcher_end_file (file_relative_to_game, bIsPerforceEnabled)
{
  if (!isdefined (bIsPerforceEnabled))
    bIsPerforceEnabled = false;

  setDevDvarIfUninitialized ("LAUNCHER_PRINT_FAIL", "0");
  setDevDvarIfUninitialized ("LAUNCHER_PRINT_SUCCESS", "0");

  if (bIsPerforceEnabled)
    fileprint_launcher ("GAMEPRINTENDFILE:GAMEPRINTP4ENABLED:" + file_relative_to_game);
  else
    fileprint_launcher ("GAMEPRINTENDFILE:" + file_relative_to_game);

  TimeOut = gettime () + 4000;
  while (getdvarint ("LAUNCHER_PRINT_SUCCESS") == 0 && getdvar ("LAUNCHER_PRINT_FAIL") == "0" && gettime () < TimeOut)
    wait .05;

  if (!(gettime () < TimeOut))
  {
    iprintlnbold ("LAUNCHER_PRINT_FAIL:( TIMEOUT ): launcherconflict? restart launcher and try again? ");
    setdevdvar ("LAUNCHER_PRINT_FAIL", "0");
    level.fileprint_launcher = undefined;
    return false;
  }

  failvar = getdvar ("LAUNCHER_PRINT_FAIL");
  if (failvar != "0")
  {
    iprintlnbold ("LAUNCHER_PRINT_FAIL:( " + failvar + " ): launcherconflict? restart launcher and try again? ");
    setdevdvar ("LAUNCHER_PRINT_FAIL", "0");
    level.fileprint_launcher = undefined;
    return false;
  }

  setdevdvar ("LAUNCHER_PRINT_FAIL", "0");
  setdevdvar ("LAUNCHER_PRINT_SUCCESS", "0");

  level.fileprint_launcher = undefined;
  return true;
}

// Have the launcher put str on the clipboard.
//
launcher_write_clipboard (str)
{
  level.fileprintlauncher_linecount = 0;
  fileprint_launcher ("LAUNCHER_CLIP:" + str);
}

// Return true if self has a destructible_type. Note that an undefined self
// is fine.
//
isDestructible ()
{
  if (!isdefined (self))
    return false;
  return isdefined (self.destructible_type);
}

pauseEffect ()
{
  common_scripts\_createfx::stop_fx_looper ();
}

// Fire this exploder alone, out of all the ones of its number.
//
activate_individual_exploder ()
{
  if (IsDefined (self.v["firefx"]))
    self thread fire_effect ();

  if (IsDefined (self.v["fxid"]) && self.v["fxid"] != "No FX")
    self thread cannon_effect ();
  else if (IsDefined (self.v["soundalias"]) && self.v["soundalias"] != "nil")
    self thread sound_effect ();

  if (IsDefined (self.v["loopsound"]) && self.v["loopsound"] != "nil")
    self thread effect_loopsound ();

  if (IsDefined (self.v["damage"]))
    self thread exploder_damage ();

  if (IsDefined (self.v["earthquake"]))
    self thread exploder_earthquake ();

  if (IsDefined (self.v["rumble"]))
    self thread exploder_rumble ();

  if (self.v["exploder_type"] == "exploder")
    self thread brush_show ();
  else if ((self.v["exploder_type"] == "exploderchunk") || (self.v["exploder_type"] == "exploderchunk visible"))
    self thread brush_throw ();
  else
    self thread brush_delete ();
}

waitframe ()
{
  wait (0.05);
}

brush_delete ()
{
  num = self.v["exploder"];
  if (IsDefined (self.v["delay"]))
    wait (self.v["delay"]);
  else
    wait (.05); // After the replacement appears.

  if (!isdefined (self.model))
    return;

  Assert (IsDefined (self.model));

  if (isSP () && (self.model.spawnflags & 1))
    self.model call [[level.connectPathsFunction]] ();

  if (level.createFX_enabled)
  {
    if (IsDefined (self.exploded))
      return;

    self.exploded = true;
    self.model Hide ();
    self.model NotSolid ();

    wait (3);
    self.exploded = undefined;
    self.model Show ();
    self.model Solid ();
    return;
  }

  if (!isdefined (self.v["fxid"]) || self.v["fxid"] == "No FX")
    self.v["exploder"] = undefined;

  waittillframeend; // After the new models show.
  self.model Delete ();
}

brush_throw ()
{
  if (IsDefined (self.v["delay"]))
    wait (self.v["delay"]);

  ent = undefined;
  if (IsDefined (self.v["target"]))
    ent = get_target_ent (self.v["target"]);

  if (!isdefined (ent))
  {
    self.model Delete ();
    return;
  }

  self.model Show ();

  if (IsDefined (self.v["delay_post"]))
    wait (self.v["delay_post"]);

  startorg = self.v["origin"];
  startang = self.v["angles"];
  org = ent.origin;

  temp_vec = (org - self.v["origin"]);
  x = temp_vec[0];
  y = temp_vec[1];
  z = temp_vec[2];

  physics = IsDefined (self.v["physics"]);
  if (physics)
  {
    target = undefined;
    if (IsDefined (ent.target))
      target = ent get_target_ent ();

    if (!isdefined (target))
    {
      contact_point = startorg; // Push, no spin.
      throw_vec = ent.origin;
    }
    else
    {
      contact_point = ent.origin;
      throw_vec = vector_multiply (target.origin - ent.origin, self.v["physics"]);
    }

    self.model PhysicsLaunchClient (contact_point, throw_vec);
    return;
  }
  else
  {
    self.model RotateVelocity ((x, y, z), 12);
    self.model MoveGravity ((x, y, z), 12);
  }

  if (level.createFX_enabled)
  {
    if (IsDefined (self.exploded))
      return;

    self.exploded = true;
    wait (3);
    self.exploded = undefined;
    self.v["origin"] = startorg;
    self.v["angles"] = startang;
    self.model Hide ();
    return;
  }

  self.v["exploder"] = undefined;
  wait (6);
  self.model Delete ();
}

// Return what target names, which defaults to self.target. We look among
// the entities first and then among the nodes (single player only), the
// structs and the vehicle nodes.
//
// @@ The AssertEx() at the end gets one string argument, so it never
// fails.
//
get_target_ent (target)
{
  if (!isdefined (target))
    target = self.target;

  AssertEx (IsDefined (target), "Self had no target!");

  ent = GetEnt (target, "targetname");
  if (IsDefined (ent))
    return ent;

  if (isSP ())
  {
    ent = call [[level.getNodeFunction]] (target, "targetname");
    if (IsDefined (ent))
      return ent;
  }

  ent = getstruct (target, "targetname");
  if (IsDefined (ent))
    return ent;

  ent = GetVehicleNode (target, "targetname");
  if (IsDefined (ent))
    return ent;

  AssertEx ("Tried to get ent, but there was no ent.");
}

brush_show ()
{
  if (IsDefined (self.v["delay"]))
    wait (self.v["delay"]);

  Assert (IsDefined (self.model));

  self.model Show ();
  self.model Solid ();

  self.brush_shown = true; // For hiding the exploder later.

  if (isSP () && (self.model.spawnflags & 1))
  {
    if (!isdefined (self.model.disconnect_paths))
      self.model call [[level.connectPathsFunction]] ();
    else
      self.model call [[level.disconnectPathsFunction]] ();
  }

  if (level.createFX_enabled)
  {
    if (IsDefined (self.exploded))
      return;

    self.exploded = true;
    wait (3);
    self.exploded = undefined;
    self.model Hide ();
    self.model NotSolid ();
  }
}

exploder_earthquake ()
{
  self exploder_delay ();
  eq = level.earthquake[self.v["earthquake"]];
  Earthquake (eq["magnitude"], eq["duration"], self.v["origin"], eq["radius"]);
}

exploder_rumble ()
{
  if (!isSP ())
    return;

  self exploder_delay ();
  level.player PlayRumbleOnEntity (self.v["rumble"]);
}

exploder_delay ()
{
  if (!isdefined (self.v["delay"]))
    self.v["delay"] = 0;

  min_delay = self.v["delay"];

  // RandomFloatRange() needs two different bounds.
  //
  max_delay = self.v["delay"] + 0.001;
  if (IsDefined (self.v["delay_min"]))
    min_delay = self.v["delay_min"];

  if (IsDefined (self.v["delay_max"]))
    max_delay = self.v["delay_max"];

  if (min_delay > 0)
    wait (RandomFloatRange (min_delay, max_delay));
}

exploder_damage ()
{
  if (IsDefined (self.v["delay"]))
    delay = self.v["delay"];
  else
    delay = 0;

  if (IsDefined (self.v["damage_radius"]))
    radius = self.v["damage_radius"];
  else
    radius = 128;

  damage = self.v["damage"];
  origin = self.v["origin"];

  wait (delay);
  // Note that the damage is the same over the whole radius.
  //
  RadiusDamage (origin, radius, damage, damage);
}

effect_loopsound ()
{
  if (IsDefined (self.loopsound_ent))
  {
    self.loopsound_ent Delete ();
  }
  // Read these before the delay, since the effect can go away in it.
  //
  origin = self.v["origin"];
  alias = self.v["loopsound"];
  self exploder_delay ();

  self.loopsound_ent = play_loopsound_in_space (alias, origin);
}

// Return a new script_origin at origin (self.origin by default) that loops
// alias.
//
play_loopsound_in_space (alias, origin)
{
  org = Spawn ("script_origin", (0, 0, 0));
  if (!isdefined (origin))
    origin = self.origin;

  org.origin = origin;

  org PlayLoopSound (alias, "sounddone");
  return org;
}

sound_effect ()
{
  self effect_soundalias ();
}

effect_soundalias ()
{
  // As in effect_loopsound().
  //
  origin = self.v["origin"];
  alias = self.v["soundalias"];
  self exploder_delay ();
  play_sound_in_space (alias, origin);
}

// Play alias from a temporary script_origin at origin (self.origin by
// default) and wait for it to finish.
//
// @@ In multiplayer we play without the sounddone notify and then wait for
// it.
//
play_sound_in_space (alias, origin, master)
{
  org = Spawn ("script_origin", (0, 0, 1));
  if (!isdefined (origin))
    origin = self.origin;
  org.origin = origin;
  if (isSP ())
  {
    if (IsDefined (master) && master)
      org PlaySoundAsMaster (alias, "sounddone");
    else
      org PlaySound (alias, "sounddone");
  }
  else
  {
    if (IsDefined (master) && master)
      org PlaySoundAsMaster (alias);
    else
      org PlaySound (alias);
  }
  org waittill ("sounddone");
  org Delete ();
}

cannon_effect ()
{
  if (IsDefined (self.v["repeat"]))
  {
    thread exploder_playSound ();
    for (i = 0; i < self.v["repeat"]; i++)
    {
      PlayFX (level._effect[self.v["fxid"]], self.v["origin"], self.v["forward"], self.v["up"]);
      self exploder_delay ();
    }
    return;
  }
  self exploder_delay ();

  if (IsDefined (self.looper))
    self.looper Delete ();

  self.looper = SpawnFx (getfx (self.v["fxid"]), self.v["origin"], self.v["forward"], self.v["up"]);
  TriggerFX (self.looper);
  exploder_playSound ();
}

exploder_playSound ()
{
  if (!isdefined (self.v["soundalias"]) || self.v["soundalias"] == "nil")
    return;

  play_sound_in_space (self.v["soundalias"], self.v["origin"]);
}

fire_effect ()
{
  forward = self.v["forward"];
  up = self.v["up"];

  org = undefined;

  firefxSound = self.v["firefxsound"];
  origin = self.v["origin"];
  firefx = self.v["firefx"];
  ender = self.v["ender"];
  if (!isdefined (ender))
    ender = "createfx_effectStopper";
  timeout = self.v["firefxtimeout"];

  fireFxDelay = 0.5;
  if (IsDefined (self.v["firefxdelay"]))
    fireFxDelay = self.v["firefxdelay"];

  self exploder_delay ();

  if (IsDefined (firefxSound))
    level thread loop_fx_sound (firefxSound, origin, ender, timeout);

  PlayFX (level._effect[firefx], self.v["origin"], forward, up);
}

// Loop alias at origin until self notifies ender. Without timeout outside
// createFX, the sound stays for good.
//
// @@ After timeout the sound keeps looping, since nothing deletes org.
//
loop_fx_sound (alias, origin, ender, timeout)
{
  org = Spawn ("script_origin", (0, 0, 0));
  if (IsDefined (ender))
  {
    thread loop_sound_delete (ender, org);
    self endon (ender);
  }
  org.origin = origin;
  org PlayLoopSound (alias);
  if (!isDefined (timeout) && !level.createFX_enabled)
  {
    org willNeverChange ();
    return;
  }

  if (isDefined (timeout))
    wait (timeout);
}

// Delete ent when self notifies ender.
//
loop_sound_delete (ender, ent)
{
  ent endon ("death");
  self waittill (ender);
  ent Delete ();
}

exploder_before_load (num)
{
  // The createfx_init() function waits a frame end before it sets up the
  // exploders, so we wait out two to run after it.
  //
  waittillframeend;
  waittillframeend;
  activate_exploder (num);
}

exploder_after_load (num)
{
  activate_exploder (num);
}

// Fire every exploder numbered num.
//
activate_exploder (num)
{
  num += "";

  prof_begin ("activate_exploder");

  // Let the level know which exploder number goes off.
  //
  level notify ("exploding_" + num);

  for (i = 0; i < level.createFXent.size; i++)
  {
    ent = level.createFXent[i];
    if (!isdefined (ent))
      continue;

    if (ent.v["type"] != "exploder")
      continue;

    // @@ A spent exploder stays in the array with no number.
    //
    if (!isdefined (ent.v["exploder"]))
      continue;

    if (ent.v["exploder"] + "" != num)
      continue;

    ent activate_individual_exploder ();
  }
  prof_end ("activate_exploder");
}

// Return a new loop effect of fxid with a half second delay.
//
createLoopEffect (fxid)
{
  ent = common_scripts\_createfx::createEffect ("loopfx", fxid);
  ent.v["delay"] = 0.5;
  return ent;
}

// Return a new one-shot effect of fxid, which plays through TriggerFX().
//
createOneshotEffect (fxid)
{
  ent = common_scripts\_createfx::createEffect ("oneshotfx", fxid);
  ent.v["delay"] = -15;
  return ent;
}

// Return a new normal exploder of fxid with no delay.
//
createExploder (fxid)
{
  ent = common_scripts\_createfx::createEffect ("exploder", fxid);
  ent.v["delay"] = 0;
  ent.v["exploder_type"] = "normal";
  return ent;
}

// Return array sorted with is_later_in_alphabet(). Note that in single
// player we yield a frame every 10 swaps.
//
alphabetize (array)
{
  if (array.size <= 1)
    return array;

  addwaits = false;
  if (isSP ())
    addwaits = true;

  count = 0;
  for (;;)
  {
    changed = false;
    for (i = 0; i < array.size - 1; i++)
    {
      if (is_later_in_alphabet (array[i], array[i + 1]))
      {
        val = array[i];
        array[i] = array[i + 1];
        array[i + 1] = val;
        changed = true;

        if (addwaits)
        {
          count++;
          if (count >= 10)
          {
            count = 0;
            waitframe ();
          }
        }
      }
    }

    if (!changed)
      return array;
  }

  return array;
}

is_later_in_alphabet (string1, string2)
{
  count = string1.size;
  if (count >= string2.size)
    count = string2.size;

  for (i = 0; i < count; i++)
  {
    val = alphabet_compare (string1[i], string2[i]);
    if (val == "1st")
      return true;
    if (val == "2nd")
      return false;
  }

  return string1.size > string2.size;
}

alphabet_compare (a, b)
{
  list = [];
  val = 1;
  list["0"] = val; val++;
  list["1"] = val; val++;
  list["2"] = val; val++;
  list["3"] = val; val++;
  list["4"] = val; val++;
  list["5"] = val; val++;
  list["6"] = val; val++;
  list["7"] = val; val++;
  list["8"] = val; val++;
  list["9"] = val; val++;
  list["_"] = val; val++;
  list["a"] = val; val++;
  list["b"] = val; val++;
  list["c"] = val; val++;
  list["d"] = val; val++;
  list["e"] = val; val++;
  list["f"] = val; val++;
  list["g"] = val; val++;
  list["h"] = val; val++;
  list["i"] = val; val++;
  list["j"] = val; val++;
  list["k"] = val; val++;
  list["l"] = val; val++;
  list["m"] = val; val++;
  list["n"] = val; val++;
  list["o"] = val; val++;
  list["p"] = val; val++;
  list["q"] = val; val++;
  list["r"] = val; val++;
  list["s"] = val; val++;
  list["t"] = val; val++;
  list["u"] = val; val++;
  list["v"] = val; val++;
  list["w"] = val; val++;
  list["x"] = val; val++;
  list["y"] = val; val++;
  list["z"] = val; val++;

  a = ToLower (a);
  b = ToLower (b);
  val1 = 0;
  if (IsDefined (list[a]))
    val1 = list[a];

  val2 = 0;
  if (IsDefined (list[b]))
    val2 = list[b];

  if (val1 > val2)
    return "1st";
  if (val1 < val2)
    return "2nd";
  return "same";
}

// Loop alias on self, offset from its origin, until
// stop_loop_sound_on_entity(). Note that the sound also stops with the
// death of self.
//
play_loop_sound_on_entity (alias, offset)
{
  org = Spawn ("script_origin", (0, 0, 0));
  org endon ("death");
  thread delete_on_death (org);

  if (IsDefined (offset))
  {
    org.origin = self.origin + offset;
    org.angles = self.angles;
    org LinkTo (self);
  }
  else
  {
    org.origin = self.origin;
    org.angles = self.angles;
    org LinkTo (self);
  }

  org PlayLoopSound (alias);

  self waittill ("stop sound" + alias);
  org StopLoopSound (alias);
  org Delete ();
}

// Stop the loop of play_loop_sound_on_entity().
//
stop_loop_sound_on_entity (alias)
{
  self notify ("stop sound" + alias);
}

// Delete ent when self dies, unless ent goes first.
//
delete_on_death (ent)
{
  ent endon ("death");
  self waittill ("death");
  if (IsDefined (ent))
    ent Delete ();
}

error (msg)
{
  PrintLn ("^c * ERROR * ", msg);
  waitframe ();

  /#
  if (GetDvar ("debug") != "1")
    AssertMsg ("This is a forced error - attach the log file. \n" + msg);
  #/
}

// Fire exploder num through level.exploderFunction.
//
exploder (num)
{
  [[level.exploderFunction]] (num);
}

// Set the dvar to val unless it is already set.
//
create_dvar (var, val)
{
  SetDvarIfUninitialized (var, val);
}

void ()
{
}