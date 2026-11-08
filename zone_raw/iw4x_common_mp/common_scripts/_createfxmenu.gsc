#include common_scripts\utility;
#include common_scripts\_createfx;

// The HUD menus of the createfx editor. The number keys pick a line of the
// current menu and m pages through a long list. The x key leaves the menu,
// as does escape.
//

menu (name)
{
  return level.create_fx_menu == name;
}

setmenu (name)
{
  level.create_fx_menu = name;
}

// Handle the keys of the current menu. The editor loop calls this every
// frame.
//
create_fx_menu ()
{
  if (button_is_clicked ("escape", "x"))
  {
    exit_menu ();
    return;
  }

  if (menu ("creation"))
  {
    if (button_is_clicked ("1"))
    {
      setmenu ("create_oneshot");
      draw_effects_list ();
      return;
    }
    if (button_is_clicked ("2"))
    {
      setmenu ("create_loopfx");
      draw_effects_list ();
      return;
    }
    if (button_is_clicked ("3"))
    {
      setmenu ("create_loopsound");
      ent = createLoopSound ();
      finish_creating_entity (ent);
      return;
    }
    if (button_is_clicked ("4"))
    {
      setmenu ("create_exploder");
      ent = createNewExploder ();
      finish_creating_entity (ent);
      return;
    }
  }
  else if (menu ("create_oneshot") || menu ("create_loopfx") || menu ("change_fxid"))
  {
    if (button_is_clicked ("m"))
    {
      increment_list_offset ();
      draw_effects_list ();
    }

    menu_fx_creation ();
  }
  else if (menu ("none"))
  {
    if (button_is_clicked ("m"))
      increment_list_offset ();

    menu_change_selected_fx ();

    // Show the options of the most recently selected entity, redrawing
    // the HUD only when that entity changes.
    //
    if (entities_are_selected ())
    {
      last_selected_ent = get_last_selected_entity ();

      if (!IsDefined (level.last_displayed_ent) || last_selected_ent != level.last_displayed_ent)
      {
        display_fx_info (last_selected_ent);
        level.last_displayed_ent = last_selected_ent;
      }

      if (button_is_clicked ("a"))
      {
        clear_settable_fx ();
        setMenu ("add_options");
      }
    }
  }
  else if (menu ("add_options"))
  {
    if (!entities_are_selected ())
    {
      clear_fx_hudElements ();
      setMenu ("none");
      return;
    }

    display_fx_add_options (get_last_selected_entity ());
    if (button_is_clicked ("m"))
    {
      increment_list_offset ();
    }
  }
}

exit_menu ()
{
  clear_fx_hudElements ();
  clear_entity_selection ();
  update_selected_entities ();
  setmenu ("none");
}

get_last_selected_entity ()
{
  return level.selected_fx_ents[level.selected_fx_ents.size - 1];
}

// Create an effect entity of the one the user picks from the effects list,
// or in the change_fxid menu, give that effect to the selected entities.
//
menu_fx_creation ()
{
  count = 0;
  picked_fx = undefined;
  keys = func_get_level_fx ();

  for (i = level.effect_list_offset; i < keys.size; i++)
  {
    count = count + 1;
    button_to_check = count;
    if (button_to_check == 10)
      button_to_check = 0;
    if (button_is_clicked (button_to_check + ""))
    {
      picked_fx = keys[i];
      break;
    }

    if (count > level.effect_list_offset_max)
      break;
  }

  if (!isdefined (picked_fx))
    return;

  if (menu ("change_fxid"))
  {
    apply_option_to_selected_fx (get_option ("fxid"), picked_fx);
    level.effect_list_offset = 0;
    clear_fx_hudElements ();
    setMenu ("none");
    return;
  }

  ent = undefined;
  if (menu ("create_loopfx"))
    ent = createLoopEffect (picked_fx);
  if (menu ("create_oneshot"))
    ent = createOneshotEffect (picked_fx);

  finish_creating_entity (ent);
}

// Point the new entity up and leave it as the only selection, at the
// cursor.
//
finish_creating_entity (ent)
{
  ent.v["angles"] = vectortoangles ((ent.v["origin"] + (0, 0, 100)) - ent.v["origin"]);
  assert (isdefined (ent));
  ent post_entity_creation_function ();
  clear_entity_selection ();
  select_last_entity ();
  move_selection_to_cursor ();
  update_selected_entities ();
  setMenu ("none");
}

menu_init ()
{
  // An option is described by the following fields:
  //
  //   type         Value type: string, int, float.
  //   name         Key in ent.v.
  //   description  Menu text.
  //   default      Value the add menu gives.
  //   mask         Entity types that can have the option.
  //
  level.createFX_options = [];
  addOption ("string", "fxid", "The FX", "nil", "fx");
  addOption ("float", "delay", "Repeat rate/start delay", 0.5, "fx");
  addOption ("float", "fire_range", "Fire damage range", 0, "fx");
  addOption ("string", "flag", "Flag", "nil", "exploder");

  addOption ("string", "firefx", "2nd FX id", "nil", "exploder");
  addOption ("float", "firefxdelay", "2nd FX id repeat rate", 0.5, "exploder");
  addOption ("float", "firefxtimeout", "2nd FX timeout", 5, "exploder");
  addOption ("string", "firefxsound", "2nd FX soundalias", "nil", "exploder");
  addOption ("float", "damage", "Radius damage", 150, "exploder");
  addOption ("float", "damage_radius", "Radius of radius damage", 250, "exploder");
  addOption ("float", "delay_min", "Minimimum time between repeats", 1, "exploder");
  addOption ("float", "delay_max", "Maximum time between repeats", 2, "exploder");
  addOption ("int", "repeat", "Number of times to repeat", 5, "exploder");
  addOption ("string", "exploder", "Exploder", 1, "exploder");
  addOption ("string", "earthquake", "Earthquake", "nil", "exploder");

  if (!level.mp_createfx)
    addOption ("string", "rumble", "Rumble", "nil", "exploder");
  addOption ("string", "ender", "Level notify for ending 2nd FX", "nil", "exploder");

  addOption ("string", "soundalias", "Soundalias", "nil", "all");
  addOption ("string", "loopsound", "Loopsound", "nil", "exploder");

  if (!level.mp_createfx)
    addOption ("int", "stoppable", "Can be stopped from script", "1", "all");

  level.effect_list_offset = 0;
  level.effect_list_offset_max = 10;

  // The entity types of each mask. For example, an option with the fx
  // mask is available on every effect type but sounds.
  //
  level.createfxMasks = [];
  level.createfxMasks["all"] = [];
  level.createfxMasks["all"]["exploder"] = true;
  level.createfxMasks["all"]["oneshotfx"] = true;
  level.createfxMasks["all"]["loopfx"] = true;
  level.createfxMasks["all"]["soundfx"] = true;

  level.createfxMasks["fx"] = [];
  level.createfxMasks["fx"]["exploder"] = true;
  level.createfxMasks["fx"]["oneshotfx"] = true;
  level.createfxMasks["fx"]["loopfx"] = true;

  level.createfxMasks["exploder"] = [];
  level.createfxMasks["exploder"]["exploder"] = true;

  level.createfxMasks["loopfx"] = [];
  level.createfxMasks["loopfx"]["loopfx"] = true;

  level.createfxMasks["oneshotfx"] = [];
  level.createfxMasks["oneshotfx"]["oneshotfx"] = true;

  level.createfxMasks["soundfx"] = [];
  level.createfxMasks["soundfx"]["soundalias"] = true;
}

// @@ Same as get_last_selected_entity().
//
get_last_selected_ent ()
{
  return level.selected_fx_ents[level.selected_fx_ents.size - 1];
}

entities_are_selected ()
{
  return level.selected_fx_ents.size > 0;
}

// If the user picks an option line of the last selected entity, then
// prepare that option for change.
//
menu_change_selected_fx ()
{
  if (!level.selected_fx_ents.size)
    return;

  count = 0;
  drawnCount = 0;
  ent = get_last_selected_ent ();

  for (i = 0; i < level.createFX_options.size; i++)
  {
    option = level.createFX_options[i];
    if (!isdefined (ent.v[option["name"]]))
      continue;
    count++;
    if (count < level.effect_list_offset)
      continue;

    drawnCount++;
    button_to_check = drawnCount;
    if (button_to_check == 10)
      button_to_check = 0;

    if (button_is_clicked (button_to_check + ""))
    {
      prepare_option_for_change (option, drawnCount);
      break;
    }

    if (drawnCount > level.effect_list_offset_max)
    {
      more = true;
      break;
    }
  }
}

// Ask for the new value of option on the console, through the fx dvar,
// and highlight its line. The fxid option opens the effects list instead.
//
prepare_option_for_change (option, drawnCount)
{
  if (option["name"] == "fxid")
  {
    setMenu ("change_fxid");
    draw_effects_list ();
    return;
  }

  createfx_centerprint ("To change " + option["description"] + " on selected entities, type /fx newvalue");
  level.createfx_inputlocked = true;
  set_option_index (option["name"]);
  setdvar ("fx", "nil");

  // The option lines come after the four lines of the entity header.
  //
  level.createFxHudElements[drawnCount + 3][0].color = (1, 1, 0);
}

// Apply the value typed into the fx dvar to the selected option, once
// there is one.
//
menu_fx_option_set ()
{
  if (getdvar ("fx") == "nil")
    return;

  option = get_selected_option ();
  setting = undefined;
  if (option["type"] == "string")
    setting = getdvar ("fx");
  if (option["type"] == "int")
    setting = getdvarint ("fx");
  if (option["type"] == "float")
    setting = getdvarfloat ("fx");

  apply_option_to_selected_fx (option, setting);
}

// Set option on every selected entity whose type the option's mask
// allows.
//
apply_option_to_selected_fx (option, setting)
{
  for (i = 0; i < level.selected_fx_ents.size; i++)
  {
    ent = level.selected_fx_ents[i];

    if (mask (option["mask"], ent.v["type"]))
      ent.v[option["name"]] = setting;
  }

  level.last_displayed_ent = undefined; // Redraw the options.
  update_selected_entities ();
  clear_settable_fx ();
}

set_option_index (name)
{
  for (i = 0; i < level.createFX_options.size; i++)
  {
    if (level.createFX_options[i]["name"] != name)
      continue;

    level.selected_fx_option_index = i;
    return;
  }
}

get_selected_option ()
{
  return level.createFX_options[level.selected_fx_option_index];
}

mask (type, name)
{
  return isdefined (level.createfxMasks[type][name]);
}

addOption (type, name, description, defaultSetting, mask)
{
  option = [];
  option["type"] = type;
  option["name"] = name;
  option["description"] = description;
  option["default"] = defaultSetting;
  option["mask"] = mask;
  level.createFX_options[level.createFX_options.size] = option;
}

get_option (name)
{
  for (i = 0; i < level.createFX_options.size; i++)
  {
    if (level.createFX_options[i]["name"] == name)
      return level.createFX_options[i];
  }
}

// Show the options of ent, numbered for change if entities are selected.
// Without a selection the editor shows the entity under the cursor, read
// only.
//
display_fx_info (ent)
{
  if (!menu ("none"))
    return;

  clear_fx_hudElements ();
  set_fx_hudElement ("Name: " + ent.v["fxid"]);
  set_fx_hudElement ("Type: " + ent.v["type"]);
  set_fx_hudElement ("Origin: " + ent.v["origin"]);
  set_fx_hudElement ("Angles: " + ent.v["angles"]);

  if (entities_are_selected ())
  {
    count = 0;
    drawnCount = 0;
    more = false;
    for (i = 0; i < level.createFX_options.size; i++)
    {
      option = level.createFX_options[i];
      if (!isdefined (ent.v[option["name"]]))
        continue;
      count++;
      if (count < level.effect_list_offset)
        continue;

      drawnCount++;
      set_fx_hudElement (drawnCount + ". " + option["description"] + ": " + ent.v[option["name"]]);
      if (drawnCount > level.effect_list_offset_max)
      {
        more = true;
        break;
      }
    }
    if (count > level.effect_list_offset_max)
      set_fx_hudElement ("(m) More >");
    set_fx_hudElement ("(a) Add >");
    set_fx_hudElement ("(x) Exit >");
  }
  else
  {
    count = 0;
    more = false;
    for (i = 0; i < level.createFX_options.size; i++)
    {
      option = level.createFX_options[i];
      if (!isdefined (ent.v[option["name"]]))
        continue;
      count++;
      set_fx_hudElement (option["description"] + ": " + ent.v[option["name"]]);
      if (count > level.createFx_hudElements)
        break;
    }
  }
}

// List the options that ent doesn't have yet and its type allows, and add
// the one the user picks, with its default, to the selected entities.
//
display_fx_add_options (ent)
{
  assert (menu ("add_options"));
  assert (entities_are_selected ());

  clear_fx_hudElements ();
  set_fx_hudElement ("Name: " + ent.v["fxid"]);
  set_fx_hudElement ("Type: " + ent.v["type"]);
  set_fx_hudElement ("Origin: " + ent.v["origin"]);
  set_fx_hudElement ("Angles: " + ent.v["angles"]);

  count = 0;
  drawnCount = 0;
  more = false;

  if (level.effect_list_offset >= level.createFX_options.size)
    level.effect_list_offset = 0;

  for (i = 0; i < level.createFX_options.size; i++)
  {
    option = level.createFX_options[i];
    if (isdefined (ent.v[option["name"]]))
      continue;

    if (!mask (option["mask"], ent.v["type"]))
      continue;

    count++;
    if (count < level.effect_list_offset)
      continue;
    if (drawnCount >= level.effect_list_offset_max)
      continue;

    drawnCount++;
    button_to_check = drawnCount;
    if (button_to_check == 10)
      button_to_check = 0;
    if (button_is_clicked (button_to_check + ""))
    {
      add_option_to_selected_entities (option);
      menuNone ();
      level.last_displayed_ent = undefined; // Redraw the options.
      return;
    }

    set_fx_hudElement (button_to_check + ". " + option["description"]);
  }

  if (count > level.effect_list_offset_max)
    set_fx_hudElement ("(m) More >");

  set_fx_hudElement ("(x) Exit >");
}

add_option_to_selected_entities (option)
{
  setting = undefined;
  for (i = 0; i < level.selected_fx_ents.size; i++)
  {
    ent = level.selected_fx_ents[i];

    if (mask (option["mask"], ent.v["type"]))
      ent.v[option["name"]] = option["default"];
  }
}

menuNone ()
{
  level.effect_list_offset = 0;
  clear_fx_hudElements ();
  setMenu ("none");
}

draw_effects_list ()
{
  clear_fx_hudElements ();

  set_fx_hudElement ("Pick an effect:");
  count = 0;
  more = false;

  keys = func_get_level_fx ();

  if (level.effect_list_offset >= keys.size)
    level.effect_list_offset = 0;

  for (i = level.effect_list_offset; i < keys.size; i++)
  {
    count = count + 1;
    set_fx_hudElement (count + ". " + keys[i]);
    if (count >= level.effect_list_offset_max)
    {
      more = true;
      break;
    }
  }

  if (keys.size > level.effect_list_offset_max)
    set_fx_hudElement ("(m) More >");
}

increment_list_offset ()
{
  level.effect_list_offset += level.effect_list_offset_max;
}
