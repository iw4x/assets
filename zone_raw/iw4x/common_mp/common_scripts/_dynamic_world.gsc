#include common_scripts\utility;

// Props that react to the players, from vending machines to the civilian jet
// that flies over some maps. Each trigger class in init() gets its handler,
// and triggerTouchThink() turns touches into trigger_enter and trigger_leave
// notifies.
//

// The vending machine. Explosive damage counts CONST_soda_splash_dmg_scaler
// times, and the launch force of a can varies by up to
// CONST_soda_random_factor.
//
CONST_vending_machine_health = 400;
CONST_soda_pop_time = 0.1;
CONST_soda_count = 12;
CONST_soda_launch_force = 1000;
CONST_soda_random_factor = 0.15;
CONST_soda_splash_dmg_scaler = 3;

// The metal detector. Its alarm sounds at most once every
// CONST_alarm_interval seconds (CONST_alarm_interval_sp in single player).
// A CONST_alarm_tolerance of 0 turns silencing the alarm off (see
// annoyance_tracker()).
//
CONST_alarm_tolerance = 0;
CONST_alarm_interval = 7;
CONST_alarm_interval_sp = 2;

// The civilian jet. It flies at CONST_jet_speed units per second, a little
// slower than a landing airliner, and we push the two ends of its flight
// CONST_jet_extend units out past the map.
//
CONST_jet_speed = 2000;
CONST_jet_extend = 20000;

init ()
{
  array_thread (getEntArray ("com_wall_fan_blade_rotate", "targetname"), ::fan_blade_rotate, "slow");
  array_thread (getEntArray ("com_wall_fan_blade_rotate_fast", "targetname"), ::fan_blade_rotate, "fast");

  trigger_classes = [];
  trigger_classes["trigger_multiple_dyn_metal_detector"] = ::metal_detector;
  trigger_classes["trigger_multiple_dyn_creaky_board"] = ::creaky_board;
  trigger_classes["trigger_multiple_dyn_photo_copier"] = ::photo_copier;
  trigger_classes["trigger_multiple_dyn_copier_no_light"] = ::photo_copier_no_light;
  trigger_classes["trigger_radius_motion_light"] = ::motion_light;
  trigger_classes["trigger_radius_dyn_motion_dlight"] = ::outdoor_motion_dlight;
  trigger_classes["trigger_multiple_dog_bark"] = ::dog_bark;
  trigger_classes["trigger_radius_bird_startle"] = ::bird_startle;
  trigger_classes["trigger_multiple_dyn_motion_light"] = ::motion_light;
  trigger_classes["trigger_multiple_dyn_door"] = ::trigger_door;

  player_init ();

  foreach (classname, function in trigger_classes)
  {
    triggers = getEntArray (classname, "classname");
    array_thread (triggers, ::triggerTouchThink);
    array_thread (triggers, function);
  }

  array_thread (getEntArray ("vending_machine", "targetname"), ::vending_machine);
  array_thread (getEntArray ("toggle", "targetname"), ::use_toggle);

  level thread onPlayerConnect ();

  civilian_jet = getEnt ("civilian_jet_origin", "targetname");
  if (isDefined (civilian_jet))
    civilian_jet thread civilian_jet_flyby ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connecting", player);
    player thread movementTracker ();
  }
}

player_init ()
{
  if (isSP ())
  {
    foreach (player in level.players)
    {
      player.touchTriggers = [];
      player thread movementTracker ();
    }
  }
}

// @@ Nothing here calls ai_init().
//
ai_init ()
{
  self.touchTriggers = [];
  self thread movementTracker ();
}

// Fly the civilian jet over the map whenever jet_timer() says so, from the
// end of the prematch period on.
//
civilian_jet_flyby ()
{
  level endon ("game_ended");

  self jet_init ();

  level waittill ("prematch_over");

  while (1)
  {
    self thread jet_timer ();
    self waittill ("start_flyby");

    self thread jet_flyby ();
    self waittill ("flyby_done");

    self jet_reset ();
  }
}

// Hide the jet and push it and its flyto origin CONST_jet_extend units apart
// along the flight path, so that the flight starts and ends out of sight.
// Then work out the flight vector and time.
//
jet_init ()
{
  self.jet_parts = getentarray (self.target, "targetname");
  self.jet_flyto = getent ("civilian_jet_flyto", "targetname");
  self.engine_fxs = getentarray ("engine_fx", "targetname");
  self.flash_fxs = getentarray ("flash_fx", "targetname");

  self.jet_engine_fx = loadfx ("fire/jet_afterburner");
  self.jet_flash_fx_red = loadfx ("misc/aircraft_light_wingtip_red");
  self.jet_flash_fx_green = loadfx ("misc/aircraft_light_wingtip_green");
  self.jet_flash_fx_blink = loadfx ("misc/aircraft_light_red_blink");

  level.civilianJetFlyBy = undefined;

  assertex (isdefined (self.jet_parts), "Missing cilivian jet model");
  assertex (isdefined (self.jet_flyto), "Missing cilivian jet flyto script_origin: civilian_jet_flyto");
  assertex (isdefined (self.engine_fxs), "Missing cilivian jet engine fxs script_origins: engine_fx");
  assertex (isdefined (self.flash_fxs), "Missing cilivian jet signal light script_origins: flash_fxs");

  negative_vec = Vector_multiply (VectorNormalize (self.origin - self.jet_flyto.origin), CONST_jet_extend);

  self.jet_flyto.origin -= negative_vec;

  self.origin += negative_vec;
  foreach (part in self.jet_parts)
  {
    part.origin += negative_vec;
    part.old_origin = part.origin;
    part hide ();
  }

  foreach (engine_fx in self.engine_fxs)
    engine_fx.origin += negative_vec;

  foreach (flash_fx in self.flash_fxs)
    flash_fx.origin += negative_vec;

  jet_origin = self.origin;
  jet_flyto_pos = self.jet_flyto.origin;
  self.jet_fly_vec = jet_flyto_pos - jet_origin;

  jet_speed = CONST_jet_speed;
  jet_flight_dist = abs (distance (jet_origin, jet_flyto_pos));
  self.jet_flight_time = jet_flight_dist / jet_speed;
}

jet_reset ()
{
  foreach (part in self.jet_parts)
  {
    part.origin = part.old_origin;
    part hide ();
  }
}

// Wait for the flyby time and the end of the airborne killstreaks in
// progress. The jet comes between 55% and 95% into the time limit, which we
// clamp to 10 to 100 minutes. A jet_flyby_timer dvar sets the time in
// seconds instead, plus 5.
//
jet_timer ()
{
  level endon ("game_ended");

  match_timelimit = getTimeInterval ();
  assert (isdefined (match_timelimit));
  timelimit = max (10, match_timelimit);
  timelimit = min (timelimit, 100);

  if (getdvar ("jet_flyby_timer") != "")
    level.civilianJetFlyBy_timer = 5 + getdvarint ("jet_flyby_timer");
  else
    level.civilianJetFlyBy_timer = (0.25 + randomFloatRange (0.3, 0.7)) * 60 * timeLimit;

  wait level.civilianJetFlyBy_timer;

  // Note that level.rockets holds the remote missiles in flight (see
  // _remotemissile.gsc).
  //
  while (isDefined (level.airstrikeInProgress) || isDefined (level.ac130player) || isDefined (level.chopper) || (isDefined (level.rockets) && level.rockets.size > 0))
    wait 0.05;

  self notify ("start_flyby");

  // While the jet flies, the airborne killstreaks refuse to start (see
  // _airstrike.gsc).
  //
  level.civilianJetFlyBy = true;
  self waittill ("flyby_done");
  level.civilianJetFlyBy = undefined;
}

// Return the time limit in minutes. Overtime counts as 1 and single player
// as 10.
//
getTimeInterval ()
{
  if (isSP ())
    return 10.0;

  if (isDefined (game["status"]) && game["status"] == "overtime")
    return 1.0;
  else
    return getWatchedDvar ("timelimit");
}

getWatchedDvar (dvarString)
{
  dvarString = "scr_" + level.gameType + "_" + dvarString;
  return (level.watchDvars[dvarString].value);
}

// Show the jet and fly it along its path with its engine and wingtip fx. The
// wingtip light of a flash_fx origin is green unless its script_noteworthy
// names another one (red, blink).
//
jet_flyby ()
{
  foreach (part in self.jet_parts)
    part show ();

  engine_fx_array = [];
  flash_fx_array = [];

  foreach (engine_fx in self.engine_fxs)
  {
    engine_fx_ent = spawn ("script_model", engine_fx.origin);
    engine_fx_ent setModel ("tag_origin");
    engine_fx_ent.angles = engine_fx.angles;
    engine_fx_array[engine_fx_array.size] = engine_fx_ent;
  }

  foreach (flash_fx in self.flash_fxs)
  {
    flash_fx_ent = spawn ("script_model", flash_fx.origin);
    flash_fx_ent setModel ("tag_origin");
    flash_fx_ent.color = flash_fx.script_noteworthy;
    flash_fx_ent.angles = flash_fx.angles;
    flash_fx_array[flash_fx_array.size] = flash_fx_ent;
  }

  assertex (isdefined (level.mapcenter), "Calling for civilian jet flyby when level.mapcenter is not yet defined.");
  self thread jet_planeSound (self.jet_parts[0], level.mapcenter);

  wait 0.05;

  foreach (engine_fx_ent in engine_fx_array)
    playfxontag (self.jet_engine_fx, engine_fx_ent, "tag_origin");

  foreach (flash_fx_ent in flash_fx_array)
  {
    if (isdefined (flash_fx_ent.color) && flash_fx_ent.color == "blink")
      playfxontag (self.jet_flash_fx_blink, flash_fx_ent, "tag_origin");
    else if (isdefined (flash_fx_ent.color) && flash_fx_ent.color == "red")
      playfxontag (self.jet_flash_fx_red, flash_fx_ent, "tag_origin");
    else
      playfxontag (self.jet_flash_fx_green, flash_fx_ent, "tag_origin");
  }

  foreach (part in self.jet_parts)
    part moveTo (part.origin + self.jet_fly_vec, self.jet_flight_time);

  foreach (engine_fx_ent in engine_fx_array)
    engine_fx_ent moveTo (engine_fx_ent.origin + self.jet_fly_vec, self.jet_flight_time);
  foreach (flash_fx_ent in flash_fx_array)
    flash_fx_ent moveTo (flash_fx_ent.origin + self.jet_fly_vec, self.jet_flight_time);

  wait (self.jet_flight_time + 1);

  foreach (engine_fx_ent in engine_fx_array)
    engine_fx_ent delete ();
  foreach (flash_fx_ent in flash_fx_array)
    flash_fx_ent delete ();

  self notify ("flyby_done");
}

// Play the distant loop until plane closes in on bombsite, then the close
// loop and a sonic boom once it passes.
//
jet_planeSound (plane, bombsite)
{
  plane thread playsound_loop_on_ent ("veh_mig29_dist_loop");
  while (!targetisclose (plane, bombsite))
    wait .05;

  plane thread playsound_loop_on_ent ("veh_mig29_close_loop");
  while (targetisinfront (plane, bombsite))
    wait .05;
  wait .5;

  plane thread playsound_float ("veh_mig29_sonic_boom");
  while (targetisclose (plane, bombsite))
    wait .05;

  plane notify ("stop sound" + "veh_mig29_close_loop");
  self waittill ("flyby_done");

  plane notify ("stop sound" + "veh_mig29_dist_loop");
}

// Play alias at origin from a temporary entity that lives for 10 seconds.
//
playsound_float (alias, origin, master)
{
  org = spawn ("script_origin", (0, 0, 1));
  org hide ();
  if (!isdefined (origin))
    origin = self.origin;
  org.origin = origin;
  if (isdefined (master) && master)
    org playsoundasmaster (alias);
  else
    org playsound (alias);
  wait (10.0);
  org delete ();
}

// Loop alias on self until a "stop sound" + alias notify.
//
playsound_loop_on_ent (alias, offset)
{
  org = spawn ("script_origin", (0, 0, 0));
  org hide ();
  org endon ("death");
  thread delete_on_death (org);
  if (isdefined (offset))
  {
    org.origin = self.origin + offset;
    org.angles = self.angles;
    org linkto (self);
  }
  else
  {
    org.origin = self.origin;
    org.angles = self.angles;
    org linkto (self);
  }
  org playloopsound (alias);
  self waittill ("stop sound" + alias);
  org stoploopsound (alias);
  org delete ();
}

targetisinfront (other, target)
{
  forwardvec = anglestoforward (flat_angle (other.angles));
  normalvec = vectorNormalize (flat_origin (target) - other.origin);
  dot = vectordot (forwardvec, normalvec);

  if (dot > 0)
    return true;
  else
    return false;
}

// Return true if target lies within 3000 units of the line that other flies
// along.
//
targetisclose (other, target)
{
  infront = targetisinfront (other, target);

  if (infront)
    dir = 1;
  else
    dir = -1;

  a = flat_origin (other.origin);
  b = a + Vector_Multiply (anglestoforward (flat_angle (other.angles)), (dir * 100000));
  point = pointOnSegmentNearestToPoint (a, b, target);
  dist = distance (a, point);

  if (dist < 3000)
    return true;
  else
    return false;
}

// Run the vending machine of this use trigger. The trigger targets a chain
// of entities:
//
//   machine model -> can start -> can stop -> launch from -> launch to
//
// The script_noteworthy of the machine model names its damaged model, and
// launch to can target the location of the sparks fx in turn.
//
vending_machine ()
{
  level endon ("game_ended");
  self endon ("death");

  self SetCursorHint ("HINT_ACTIVATE");

  self.vm_normal = getent (self.target, "targetname");
  assertex (isdefined (self.vm_normal), "Vending machine use trigger is missing target to the normal vending machine script_model");
  vm_soda_start = getent (self.vm_normal.target, "targetname");
  assertex (isdefined (vm_soda_start), "Vending machine normal script_model is missing target to the start-soda can script_model");
  vm_soda_stop = getent (vm_soda_start.target, "targetname");

  // @@ This assert tests vm_soda_start in place of vm_soda_stop.
  //
  assertex (isdefined (vm_soda_start), "Start-soda can script_model is missing target to the end-soda can script_model");
  self.vm_launch_from = getent (vm_soda_stop.target, "targetname");
  assertex (isdefined (self.vm_launch_from), "End-soda can script_model is missing target to the physics launch-from script_origin");
  self.vm_launch_to = getent (self.vm_launch_from.target, "targetname");
  assertex (isdefined (self.vm_launch_to), "launch-from can script_origin is missing target to the physics launch-to script_origin");

  if (isdefined (self.vm_launch_to.target))
    self.vm_fx_loc = getent (self.vm_launch_to.target, "targetname");

  self.vm_normal setCanDamage (true);

  self.vm_normal_model = self.vm_normal.model;
  self.vm_damaged_model = self.vm_normal.script_noteworthy;
  self.vm_soda_model = vm_soda_start.model;

  self.vm_soda_start_pos = vm_soda_start.origin;
  self.vm_soda_start_angle = vm_soda_start.angles;
  self.vm_soda_stop_pos = vm_soda_stop.origin;
  self.vm_soda_stop_angle = vm_soda_stop.angles;

  precacheModel (self.vm_damaged_model);

  vm_soda_start delete ();
  vm_soda_stop delete ();

  self.soda_array = [];
  self.soda_count = CONST_soda_count;
  self.soda_slot = undefined;
  self.hp = CONST_vending_machine_health;

  self thread vending_machine_damage_monitor (self.vm_normal);
  self playloopsound ("vending_machine_hum");

  while (1)
  {
    self waittill ("trigger", player);

    self playsound ("vending_machine_button_press");
    if (!self.soda_count)
      continue;

    // A press drops a can into the slot and shoots out the one already
    // there.
    //
    if (isdefined (self.soda_slot))
      self soda_can_eject ();
    soda_can_drop (spawn_soda ());
    wait 0.05;
  }
}

// Take the damage of vending_machine off its health. When the health runs
// out, break the machine and empty it.
//
vending_machine_damage_monitor (vending_machine)
{
  level endon ("game_ended");

  exp_dmg = "mod_grenade mod_projectile mod_explosive mod_grenade_splash mod_projectile_splash splash";
  sparks_fx = loadfx ("explosions/tv_explosion");

  while (1)
  {
    vending_machine waittill ("damage", damage, other, direction_vec, P, type);

    if (isdefined (type))
    {
      if (isSubStr (exp_dmg, ToLower (type)))
        damage *= CONST_soda_splash_dmg_scaler;

      self.hp -= damage;
      if (self.hp > 0)
        continue;

      // The death notify ends vending_machine(), and moving the trigger
      // 10000 units up puts it out of reach. Without an fx location we
      // place the sparks at a fixed offset from the machine.
      //
      self notify ("death");

      self.origin += (0, 0, 10000);

      if (!isdefined (self.vm_fx_loc))
        playfx_loc = self.vm_normal.origin + ((17, -13, 52) - (-20, 18, 0));
      else
        playfx_loc = self.vm_fx_loc.origin;

      playfx (sparks_fx, playfx_loc);

      self.vm_normal setmodel (self.vm_damaged_model);

      while (self.soda_count > 0)
      {
        // As in vending_machine(), until the machine runs dry.
        //
        if (isdefined (self.soda_slot))
          self soda_can_eject ();
        soda_can_drop (spawn_soda ());
        wait 0.05;
      }

      self stoploopsound ("vending_machine_hum");
      return;
    }
  }
}

spawn_soda ()
{
  soda = spawn ("script_model", self.vm_soda_start_pos);
  soda setmodel (self.vm_soda_model);
  soda.origin = self.vm_soda_start_pos;
  soda.angles = self.vm_soda_start_angle;
  return soda;
}

soda_can_drop (soda)
{
  soda MoveTo (self.vm_soda_stop_pos, CONST_soda_pop_time);
  soda playsound ("vending_machine_soda_drop");
  wait CONST_soda_pop_time;

  self.soda_slot = soda;
  self.soda_count--;
}

// Launch the can in the slot from launch from toward launch to, with the
// force varying by up to CONST_soda_random_factor on each axis.
//
soda_can_eject ()
{
  self endon ("death");

  if (isdefined (self.soda_slot.ejected) && self.soda_slot.ejected == true)
    return;

  force_max = CONST_soda_launch_force * (1 + CONST_soda_random_factor);
  force_min = force_max * 0.75 * (1 + CONST_soda_random_factor);

  launch_vec = vectorNormalize (self.vm_launch_to.origin - self.vm_launch_from.origin);
  force_vec = vector_multiply (launch_vec, randomfloatrange (force_min, force_max));
  launch_force_vec = (force_vec[0] * randomfloatrange (1, 1 + CONST_soda_random_factor), force_vec[1] * randomfloatrange (1, 1 + CONST_soda_random_factor), force_vec[2] * randomfloatrange (1, 1 + CONST_soda_random_factor));

  self.soda_slot PhysicsLaunchClient (self.vm_launch_from.origin, launch_force_vec);
  self.soda_slot.ejected = true;
}

// @@ Unused: init() doesn't register trigger_multiple_freefall.
//
freefall ()
{
  level endon ("game_ended");

  freefall_weapon = "briefcase_bomb_mp";
  precacheItem (freefall_weapon);

  while (1)
  {
    self waittill ("trigger_enter", player);

    if (!(player hasWeapon (freefall_weapon)))
    {
      player playsound ("freefall_death");

      player giveweapon (freefall_weapon);
      player setWeaponAmmoStock (freefall_weapon, 0);
      player setWeaponAmmoClip (freefall_weapon, 0);
      player switchToWeapon (freefall_weapon);
    }
  }
}

// Run a metal detector. The alarm goes off when:
//
// - anything touches the trigger
// - the damage trigger it targets takes damage (see alarm_validate_damage())
// - claymores and C4 lie inside its bounds
//
metal_detector ()
{
  level endon ("game_ended");
  assertex (isdefined (self.target), "trigger_multiple_dyn_metal_detector is missing target damage trigger used for detecting entities other than players");

  damage_trig = getent (self.target, "targetname");
  damage_trig EnableGrenadeTouchDamage ();

  bound_org_1 = getent (damage_trig.target, "targetname");
  bound_org_2 = getent (bound_org_1.target, "targetname");

  assertex (isdefined (bound_org_1) && isdefined (bound_org_2), "Metal detector missing bound origins for claymore test");

  detector_1 = getent (bound_org_2.target, "targetname");
  detector_2 = getent (detector_1.target, "targetname");

  assertex (isdefined (detector_1) && isdefined (detector_2), "Recompile the bsp to fix this, metal detector prefab changed.");

  bounds = [];
  bound_x_min = min (bound_org_1.origin[0], bound_org_2.origin[0]); bounds[0] = bound_x_min;
  bound_x_max = max (bound_org_1.origin[0], bound_org_2.origin[0]); bounds[1] = bound_x_max;
  bound_y_min = min (bound_org_1.origin[1], bound_org_2.origin[1]); bounds[2] = bound_y_min;
  bound_y_max = max (bound_org_1.origin[1], bound_org_2.origin[1]); bounds[3] = bound_y_max;
  bound_z_min = min (bound_org_1.origin[2], bound_org_2.origin[2]); bounds[4] = bound_z_min;
  bound_z_max = max (bound_org_1.origin[2], bound_org_2.origin[2]); bounds[5] = bound_z_max;

  bound_org_1 delete ();
  bound_org_2 delete ();

  if (!isSP ())
    self.alarm_interval = CONST_alarm_interval;
  else
    self.alarm_interval = CONST_alarm_interval_sp;

  self.alarm_playing = 0;
  self.alarm_annoyance = 0;
  self.tolerance = CONST_alarm_tolerance;

  self thread metal_detector_dmg_monitor (damage_trig);
  self thread metal_detector_touch_monitor ();
  self thread metal_detector_weapons (bounds, "weapon_claymore", "weapon_c4");

  light_pos1 = (detector_1.origin[0], detector_1.origin[1], bound_z_max);
  light_pos2 = (detector_2.origin[0], detector_2.origin[1], bound_z_max);

  md_light = loadfx ("props/metal_detector_light");

  while (1)
  {
    self waittill_any ("dmg_triggered", "touch_triggered", "weapon_triggered");
    self thread playsound_and_light ("alarm_metal_detector", md_light, light_pos1, light_pos2);
  }
}

// Sound the alarm and flash the lights, once per alarm interval. While the
// alarm is silenced, we only flash.
//
playsound_and_light (sound, light, light_pos1, light_pos2)
{
  level endon ("game_ended");

  if (!self.alarm_playing)
  {
    self.alarm_playing = 1;
    self thread annoyance_tracker ();

    if (!self.alarm_annoyance)
      self playsound (sound);

    playfx (light, light_pos1);
    playfx (light, light_pos2);

    wait self.alarm_interval;
    self.alarm_playing = 0;
  }
}

// Silence the alarm after CONST_alarm_tolerance alarms in a row. A quiet
// spell of more than the alarm interval plus 1.15 seconds resets the count.
//
// @@ Once the tolerance is down to 0 we return at the top, so
// alarm_annoyance never gets set.
//
annoyance_tracker ()
{
  level endon ("game_ended");

  if (!self.tolerance)
    return;

  interval = self.alarm_interval + 0.15;
  if (self.tolerance)
    self.tolerance--;
  else
    self.alarm_annoyance = 1;

  current_time = gettime ();

  alarm_timeout = CONST_alarm_interval;
  if (isSP ())
    alarm_timeout = CONST_alarm_interval_sp;

  self waittill_any_or_timeout ("dmg_triggered", "touch_triggered", "weapon_triggered", (alarm_timeout + 2));

  time_delta = (gettime () - current_time);
  if (time_delta > ((alarm_timeout * 1000) + 1150))
  {
    self.alarm_annoyance = 0;
    self.tolerance = CONST_alarm_tolerance;
  }
}

waittill_any_or_timeout (msg1, msg2, msg3, timer)
{
  level endon ("game_ended");

  self endon (msg1);
  self endon (msg2);
  self endon (msg3);
  wait timer;
}

// On every touch, look for weapon_1 and weapon_2 models inside bounds and
// keep the alarm going while they stay.
//
metal_detector_weapons (bounds, weapon_1, weapon_2)
{
  level endon ("game_ended");
  while (1)
  {
    self waittill_weapon_placed ();

    all_grenades = getentarray ("grenade", "classname");
    foreach (grenade in all_grenades)
    {
      if (isdefined (grenade.model) && (grenade.model == weapon_1 || grenade.model == weapon_2))
      {
        if (isInBound (grenade, bounds))
          self thread weapon_notify_loop (grenade, bounds);
      }
    }
  }
}

waittill_weapon_placed ()
{
  level endon ("game_ended");
  self endon ("dmg_triggered");
  self waittill ("touch_triggered");
}

weapon_notify_loop (grenade, bounds)
{
  grenade endon ("death");

  while (isInBound (grenade, bounds))
  {
    self notify ("weapon_triggered");
    wait self.alarm_interval;
  }
}

isInBound (ent, bounds)
{
  bound_x_min = bounds[0]; bound_x_max = bounds[1];
  bound_y_min = bounds[2]; bound_y_max = bounds[3];
  bound_z_min = bounds[4]; bound_z_max = bounds[5];

  ent_x = ent.origin[0];
  ent_y = ent.origin[1];
  ent_z = ent.origin[2];

  if (isInBound_single (ent_x, bound_x_min, bound_x_max))
  {
    if (isInBound_single (ent_y, bound_y_min, bound_y_max))
    {
      if (isInBound_single (ent_z, bound_z_min, bound_z_max))
        return true;
    }
  }
  return false;
}

isInBound_single (var, v_min, v_max)
{
  if (var > v_min && var < v_max)
    return true;
  return false;
}

metal_detector_dmg_monitor (damage_trig)
{
  level endon ("game_ended");
  while (1)
  {
    damage_trig waittill ("damage", damage, other, direction_vec, P, type);
    if (isdefined (type) && alarm_validate_damage (type))
      self notify ("dmg_triggered");
  }
}

metal_detector_touch_monitor ()
{
  level endon ("game_ended");
  while (1)
  {
    self waittill ("trigger_enter");
    while (anythingTouchingTrigger (self))
    {
      self notify ("touch_triggered");
      wait self.alarm_interval;
    }
  }
}

alarm_validate_damage (damageType)
{
  allowed_dmg = "mod_melee melee mod_grenade mod_projectile mod_explosive mod_impact";
  allowed_dmg_array = strtok (allowed_dmg, " ");

  foreach (dmg in allowed_dmg_array)
  {
    if (ToLower (dmg) == ToLower (damageType))
      return true;
  }
  return false;
}

creaky_board ()
{
  level endon ("game_ended");

  for (;;)
  {
    self waittill ("trigger_enter", player);
    player thread do_creak (self);
  }
}

do_creak (trigger)
{
  self endon ("disconnect");
  self endon ("death");

  self playSound ("step_walk_plr_woodcreak_on");

  for (;;)
  {
    self waittill ("trigger_leave", leftTrigger);
    if (trigger != leftTrigger)
      continue;

    self playSound ("step_walk_plr_woodcreak_off");
    return;
  }
}

// Turn the lights on when anything in the trigger moves and off again 10
// seconds after the last movement. Each light can target an info_null whose
// target names the fixture models to swap.
//
motion_light ()
{
  level endon ("game_ended");
  self.moveTracker = true;

  self.lightsOn = false;
  lights = getEntArray (self.target, "targetname");
  assertEx (lights.size, "ERROR: trigger_ * _motion_light with no targets at " + self.origin);

  precacheModel ("com_two_light_fixture_off");
  precacheModel ("com_two_light_fixture_on");

  foreach (light in lights)
  {
    light.lightRigs = [];
    infoNull = getEnt (light.target, "targetname");
    if (!isDefined (infoNull.target))
      continue;

    light.lightRigs = getEntArray (infoNull.target, "targetname");
  }

  for (;;)
  {
    self waittill ("trigger_enter");

    while (anythingTouchingTrigger (self))
    {
      objectMoved = false;
      foreach (object in self.touchList)
      {
        if (isDefined (object.distMoved) && object.distMoved > 5.0)
          objectMoved = true;
      }

      if (objectMoved)
      {
        if (!self.lightsOn)
        {
          self.lightsOn = true;
          lights[0] playSound ("switch_auto_lights_on");

          foreach (light in lights)
          {
            light setLightIntensity (1.0);

            if (isdefined (light.lightRigs))
            {
              foreach (rig in light.lightRigs)
                rig setModel ("com_two_light_fixture_on");
            }
          }
        }
        self thread motion_light_timeout (lights, 10.0);
      }

      wait (0.05);
    }
  }
}

motion_light_timeout (lights, timeOut)
{
  self notify ("motion_light_timeout");
  self endon ("motion_light_timeout");

  wait (timeOut);

  foreach (light in lights)
  {
    light setLightIntensity (0);
    if (isdefined (light.lightRigs))
    {
      foreach (rig in light.lightRigs)
        rig setModel ("com_two_light_fixture_off");
    }
  }

  lights[0] playSound ("switch_auto_lights_off");

  self.lightsOn = false;
}

// As motion_light() but with fx lights that we spawn on the light origins of
// the rig.
//
outdoor_motion_dlight ()
{
  if (!isdefined (level.outdoor_motion_light))
  {
    level.outdoor_motion_light = loadFx ("misc/outdoor_motion_light");
  }

  level endon ("game_ended");
  self.moveTracker = true;

  self.lightsOn = false;
  lightRig = getEnt (self.target, "targetname");
  // @@ lightRig is one entity. Does lightRig.size mean anything here?
  //
  assertEx (lightRig.size, "ERROR: trigger_ * _motion_light with no targets at " + self.origin);
  lights = getEntArray (lightRig.target, "targetname");
  assertEx (lights.size, "ERROR: trigger_ * _motion_light model target with no light targets at " + lightRig.origin);

  precacheModel ("com_two_light_fixture_off");
  precacheModel ("com_two_light_fixture_on");

  for (;;)
  {
    self waittill ("trigger_enter");

    while (anythingTouchingTrigger (self))
    {
      objectMoved = false;
      foreach (object in self.touchList)
      {
        if (isDefined (object.distMoved) && object.distMoved > 5.0)
          objectMoved = true;
      }

      if (objectMoved)
      {
        if (!self.lightsOn)
        {
          self.lightsOn = true;
          lightRig playSound ("switch_auto_lights_on");
          lightRig setModel ("com_two_light_fixture_on");

          foreach (light in lights)
          {
            assert (!isDefined (light.lightEnt));
            light.lightEnt = spawn ("script_model", light.origin);
            light.lightEnt setModel ("tag_origin");
            playFxOnTag (level.outdoor_motion_light, light.lightEnt, "tag_origin");
          }
        }
        self thread outdoor_motion_dlight_timeout (lightRig, lights, 10.0);
      }

      wait (0.05);
    }
  }
}

outdoor_motion_dlight_timeout (lightRig, lights, timeOut)
{
  self notify ("motion_light_timeout");
  self endon ("motion_light_timeout");

  wait (timeOut);

  foreach (light in lights)
  {
    assert (isDefined (light.lightEnt));
    light.lightEnt delete ();
  }

  lightRig playSound ("switch_auto_lights_off");
  lightRig setModel ("com_two_light_fixture_off");

  self.lightsOn = false;
}

// Bark at anyone in the trigger who moves faster than a crouch (see
// movementTracker()), more often the faster they go.
//
dog_bark ()
{
  level endon ("game_ended");
  self.moveTracker = true;

  dogOrigin = getEnt (self.target, "targetname");
  assertEx (isDefined (dogOrigin), "ERROR: trigger_multiple_dog_bark with no target at " + self.origin);

  for (;;)
  {
    self waittill ("trigger_enter", player);

    while (anythingTouchingTrigger (self))
    {
      maxDistMoved = 0;
      foreach (object in self.touchList)
      {
        if (isDefined (object.distMoved) && object.distMoved > maxDistMoved)
          maxDistMoved = object.distMoved;
      }

      if (maxDistMoved > 6.0)
      {
        dogOrigin playSound ("dyn_anml_dog_bark");
        wait (randomFloatRange (16 / maxDistMoved, 16 / maxDistMoved + randomFloat (1.0)));
      }
      else
      {
        wait (0.05);
      }
    }
  }
}

// Swing the door away from whoever enters and close it 3 seconds after the
// trigger empties.
//
trigger_door ()
{
  doorEnt = getEnt (self.target, "targetname");
  assertEx (isDefined (doorEnt), "ERROR: trigger_multiple_dyn_door with no door brush at " + self.origin);

  self.doorEnt = doorEnt;
  self.doorAngle = getVectorRightAngle (vectorNormalize (self getOrigin () - doorEnt getOrigin ()));
  doorEnt.baseYaw = doorEnt.angles[1];
  openTime = 1.0;

  for (;;)
  {
    self waittill ("trigger_enter", player);

    doorEnt thread doorOpen (openTime, self getDoorSide (player));

    if (anythingTouchingTrigger (self))
      self waittill ("trigger_empty");

    wait (3.0);

    if (anythingTouchingTrigger (self))
      self waittill ("trigger_empty");

    doorEnt thread doorClose (openTime);
  }
}

doorOpen (openTime, doorSide)
{
  if (doorSide)
    self rotateTo ((0, self.baseYaw + 90, 1), openTime, 0.1, 0.75);
  else
    self rotateTo ((0, self.baseYaw - 90, 1), openTime, 0.1, 0.75);

  self playSound ("door_generic_house_open");

  wait (openTime + 0.05);
}

doorClose (openTime)
{
  self rotateTo ((0, self.baseYaw, 1), openTime);
  self playSound ("door_generic_house_close");

  wait (openTime + 0.05);
}

getDoorSide (player)
{
  return (vectorDot (self.doorAngle, vectornormalize (player.origin - self.doorEnt getOrigin ())) > 0);
}

getVectorRightAngle (vDir)
{
  return (vDir[1], 0 - vDir[0], vDir[2]);
}

// Toggle the lights of a trigger_use_touch on each use. They start on.
//
use_toggle ()
{
  if (self.classname != "trigger_use_touch")
    return;

  lights = getEntArray (self.target, "targetname");
  assert (lights.size);

  self.lightsOn = 1;
  foreach (light in lights)
    light setLightIntensity (1.5 * self.lightsOn);

  for (;;)
  {
    self waittill ("trigger");

    self.lightsOn = !self.lightsOn;
    if (self.lightsOn)
    {
      foreach (light in lights)
        light setLightIntensity (1.5);

      self playSound ("switch_auto_lights_on");
    }
    else
    {
      foreach (light in lights)
        light setLightIntensity (0);

      self playSound ("switch_auto_lights_off");
    }
  }
}

// @@ Does nothing.
//
bird_startle ()
{
}

// Find the copier of trigger with its copy bar and light, which starts out
// dark. On each copy the bar slides 30 units across the copier and back.
//
photo_copier_init (trigger)
{
  self.copier = get_photo_copier (trigger);
  assertex (self.copier.classname == "script_model", "Photocopier at " + trigger.origin + " doesn't target a photo copier");

  copy_bar = getent (self.copier.target, "targetname");
  assertex (copy_bar.classname == "script_brushmodel", "Photocopier at " + trigger.origin + " doesn't target a photo copier");

  light = getent (copy_bar.target, "targetname");
  assertex (light.classname == "light_spot" || light.classname == "light", "Photocopier at " + trigger.origin + " doesn't have a light");

  light.intensity = light getlightintensity ();
  light setlightintensity (0);
  trigger.copy_bar = copy_bar;
  trigger.start_pos = copy_bar.origin;
  trigger.light = light;

  angles = self.copier.angles + (0, 90, 0);
  forward = anglestoforward (angles);
  trigger.end_pos = trigger.start_pos + vector_multiply (forward, 30);
}

get_photo_copier (trigger)
{
  if (!isdefined (trigger.target))
  {
    // A trigger can't target a destructible toy, so without a target we
    // take the nearest toy_copier. Copiers with primary lights stand far
    // apart, so the nearest one is ours.
    //
    toys = getentarray ("destructible_toy", "targetname");
    copier = toys[0];
    foreach (toy in toys)
    {
      if (isdefined (toy.destructible_type) && toy.destructible_type == "toy_copier")
      {
        if (distance (trigger.origin, copier.origin) > distance (trigger.origin, toy.origin))
          copier = toy;
      }
    }
    assertex (distance (trigger.origin, copier.origin) < 128, "Photocopier at " + trigger.origin + " doesn't contain a photo copier");
  }
  else
  {
    copier = getent (trigger.target, "targetname");
    assertex (isdefined (copier), "Photocopier at " + trigger.origin + " doesn't target a photo copier");
    copier setcandamage (true);
  }

  return copier;
}

waittill_copier_copies ()
{
  self.copier endon ("FX_State_Change0");
  self.copier endon ("death");

  self waittill ("trigger_enter");
}

photo_copier ()
{
  level endon ("game_ended");
  photo_copier_init (self);

  // The FX_State_Change0 notify of the copier means it broke.
  //
  self.copier endon ("FX_State_Change0");
  self thread photo_copier_stop ();

  for (;;)
  {
    waittill_copier_copies ();

    self playSound ("mach_copier_run");

    if (isdefined (self.copy_bar))
    {
      reset_copier (self);
      thread photo_copier_copy_bar_goes ();
      thread photo_copier_light_on ();
    }
    wait (3);
  }
}

// As photo_copier() without the bar and the light.
//
photo_copier_no_light ()
{
  level endon ("game_ended");

  self.copier = get_photo_copier (self);
  assertex (self.copier.classname == "script_model", "Photocopier at " + self.origin + " doesn't target or contain a photo copier");
  self.copier endon ("FX_State_Change0");

  for (;;)
  {
    waittill_copier_copies ();
    self playSound ("mach_copier_run");
    wait (3);
  }
}

// Put the bar back and turn the light off, cutting short any copy in
// progress.
//
reset_copier (trigger)
{
  trigger.copy_bar moveto (trigger.start_pos, 0.2);
  trigger.light setlightintensity (0);
}

// Slide the bar across and back, then fade the light out.
//
photo_copier_copy_bar_goes ()
{
  self.copier notify ("bar_goes");
  self.copier endon ("bar_goes");
  self.copier endon ("FX_State_Change0");
  self.copier endon ("death");

  copy_bar = self.copy_bar;
  wait (2.0);
  copy_bar moveto (self.end_pos, 1.6);
  wait (1.8);
  copy_bar moveto (self.start_pos, 1.6);
  wait (1.6);

  light = self.light;
  timer = 0.2;
  steps = timer / 0.05;

  for (i = 0; i < steps; i++)
  {
    intensity = i * 0.05;
    intensity /= timer;
    intensity = 1 - (intensity * light.intensity);
    if (intensity > 0)
      light setlightintensity (intensity);
    wait (0.05);
  }
}

photo_copier_light_on ()
{
  self.copier notify ("light_on");
  self.copier endon ("light_on");
  self.copier endon ("FX_State_Change0");
  self.copier endon ("death");

  light = self.light;
  timer = 0.2;
  steps = timer / 0.05;

  for (i = 0; i < steps; i++)
  {
    intensity = i * 0.05;
    intensity /= timer;
    light setlightintensity (intensity * light.intensity);
    wait (0.05);
  }

  photo_light_flicker (light);
}

// Reset the copier once it breaks.
//
photo_copier_stop ()
{
  self.copier waittill ("FX_State_Change0");
  self.copier endon ("death");

  reset_copier (self);
}

photo_light_flicker (light)
{
  light setlightintensity (1);
  wait (0.05);
  light setlightintensity (0);
  wait (0.10);
  light setlightintensity (1);
  wait (0.05);
  light setlightintensity (0);
  wait (0.10);
  light setlightintensity (1);
}

// Spin the fan blade about its right vector, at 100 to 360 degrees per
// second when slow and 720 to 1000 when fast, scaled by its speed key.
//
fan_blade_rotate (type)
{
  assert (isdefined (type));

  speed = 0;
  time = 20000;

  speed_multiplier = 1.0;
  if (isdefined (self.speed))
  {
    speed_multiplier = self.speed;
  }

  if (type == "slow")
    speed = randomfloatrange (100 * speed_multiplier, 360 * speed_multiplier);
  else if (type == "fast")
    speed = randomfloatrange (720 * speed_multiplier, 1000 * speed_multiplier);
  else
    assertmsg ("Type must be fast or slow");

  wait randomfloatrange (0, 1);

  fan_angles = self.angles;
  fan_vec = Vector_multiply (AnglesToRight (self.angles), 100);
  fan_vec = VectorNormalize (fan_vec);

  while (true)
  {
    dot_x = abs (vectorDot (fan_vec, (1, 0, 0)));
    dot_y = abs (vectorDot (fan_vec, (0, 1, 0)));
    dot_z = abs (vectorDot (fan_vec, (0, 0, 1)));

    if (dot_x > 0.9)
      self rotatevelocity ((speed, 0, 0), time);
    else if (dot_y > 0.9)
      self rotatevelocity ((speed, 0, 0), time);
    else if (dot_z > 0.9)
      self rotatevelocity ((0, speed, 0), time);
    else
      self rotatevelocity ((0, speed, 0), time);

    wait time;
  }
}

// Start playerTouchTriggerThink() for each player that touches the trigger
// and isn't on it already. AI count once they finish spawning.
//
triggerTouchThink (enterFunc, exitFunc)
{
  level endon ("game_ended");

  self.entNum = self getEntityNumber ();

  while (true)
  {
    self waittill ("trigger", player);

    if (!isPlayer (player) && !isDefined (player.finished_spawning))
      continue;

    if (!isAlive (player))
      continue;

    if (!isDefined (player.touchTriggers[self.entNum]))
      player thread playerTouchTriggerThink (self, enterFunc, exitFunc);
  }
}

// Track self on trigger until it leaves. We notify trigger_enter and
// trigger_leave on both, and trigger_empty on the trigger once the last one
// leaves.
//
playerTouchTriggerThink (trigger, enterFunc, exitFunc)
{
  if (!isPlayer (self))
    self endon ("death");

  if (!isSP ())
    touchName = self.guid;
  else
    touchName = "player" + gettime ();

  trigger.touchList[touchName] = self;
  if (isDefined (trigger.moveTracker))
    self.moveTrackers++;

  trigger notify ("trigger_enter", self);
  self notify ("trigger_enter", trigger);

  if (isDefined (enterFunc))
    self thread [[enterFunc]] (trigger);

  self.touchTriggers[trigger.entNum] = trigger;

  while (isAlive (self) && self isTouching (trigger) && (isSP () || !level.gameEnded))
    wait (0.05);

  // A player that disconnected is gone by now. The trigger still needs its
  // touch list updated.
  //
  if (isDefined (self))
  {
    self.touchTriggers[trigger.entNum] = undefined;
    if (isDefined (trigger.moveTracker))
      self.moveTrackers--;

    self notify ("trigger_leave", trigger);

    if (isDefined (exitFunc))
      self thread [[exitFunc]] (trigger);
  }

  if (!isSP () && level.gameEnded)
    return;

  trigger.touchList[touchName] = undefined;
  trigger notify ("trigger_leave", self);

  if (!anythingTouchingTrigger (trigger))
    trigger notify ("trigger_empty");
}

// Measure in distMoved how far self moves per frame while it's in a trigger
// that tracks movement. That comes to about:
//
//   crouch  5.7 to 6.0
//   run     8.7 to 9.2
//   sprint  13.0 to 14.0
//
movementTracker ()
{
  self endon ("disconnect");

  if (!isPlayer (self))
    self endon ("death");

  self.moveTrackers = 0;
  self.distMoved = 0;

  for (;;)
  {
    self waittill ("trigger_enter");

    lastOrigin = self.origin;
    while (self.moveTrackers)
    {
      self.distMoved = distance (lastOrigin, self.origin);
      lastOrigin = self.origin;
      wait (0.05);
    }

    self.distMoved = 0;
  }
}

anythingTouchingTrigger (trigger)
{
  return (trigger.touchList.size);
}

playerTouchingTrigger (player, trigger)
{
  assert (isDefined (trigger.entNum));
  return (isDefined (player.touchTriggers[trigger.entNum]));
}
