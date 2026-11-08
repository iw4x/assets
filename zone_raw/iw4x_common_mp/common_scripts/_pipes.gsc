#include common_scripts\utility;

// Shootable pipes (targetname pipe_shootable) leak steam or fire, by their
// script_noteworthy, where they are hit, for 25 seconds. A pipe can leak in
// a few places, and the map in a limited number of places at a time.
//
level_limit_pipe_fx = 8;
max_fires_from_entity = 4; // Per pipe.
level_pipe_fx_chance = 33; // Percent of later hits that don't leak.

main ()
{
  level._pipe_fx_time = 25;
  pipes = GetEntArray ("pipe_shootable", "targetname");
  if (!pipes.size)
    return;
  level._pipes = SpawnStruct ();
  level._pipes.num_pipe_fx = 0;

  pipes thread precacheFX ();
  pipes thread methodsInit ();

  waittillframeend; // For the structs to be initialized.
  array_thread (pipes, ::pipesetup);
}

// Make the pipe shootable and work out its center line, from A to B: along
// the struct it targets, if any, or else along the pipe's own angles.
//
pipesetup ()
{
  self SetCanDamage (true);
  self SetCanRadiusDamage (false);
  self.pipe_fx_array = [];

  node = undefined;

  if (IsDefined (self.target))
  {
    node = getstruct (self.target, "targetname");
    self.A = node.origin;
    vec = AnglesToForward (node.angles);
    vec = vector_multiply (vec, 128);
    self.B = self.A + vec;
  }
  else
  {
    vec = AnglesToForward (self.angles);
    vec1 = vector_multiply (vec, 64);
    self.A = self.origin + vec1;
    vec1 = vector_multiply (vec, -64);
    self.B = self.origin + vec1;
  }

  self thread pipe_wait_loop ();
}

pipe_wait_loop ()
{
  P = (0, 0, 0);

  hasTakenDamage = false;
  remaining = max_fires_from_entity;

  while (1)
  {
    self waittill ("damage", damage, other, direction_vec, P, type);

    // The first hit always leaks, the later ones only by chance, to keep
    // the number of effects down.
    //
    if (hasTakenDamage)
    {
      if (randomint (100) <= level_pipe_fx_chance)
        continue;
    }
    hasTakenDamage = true;

    result = self pipe_logic (direction_vec, P, type, other);
    if (result)
      remaining--;

    if (remaining <= 0)
      break;
  }

  self SetCanDamage (false);
}

// Start a leak at the point P of a hit of type, unless the hit can't leak
// or there is a leak at that point already. Return true if it leaked.
//
pipe_logic (direction_vec, P, type, damageOwner)
{
  if (level._pipes.num_pipe_fx > level_limit_pipe_fx)
    return false;

  if (!isDefined (level._pipes._pipe_methods[type]))
    P = self pipe_calc_nofx (P, type);
  else
    P = self [[level._pipes._pipe_methods[type]]] (P, type);

  if (!isdefined (P))
    return false;

  if (IsDefined (damageOwner.classname) && damageOwner.classname == "worldspawn")
    return false;

  foreach (value in self.pipe_fx_array)
  {
    if (DistanceSquared (P, value.origin) < 25)
      return false;
  }

  // The leak points away from the pipe's center line.
  //
  vec = VectorFromLineToPoint (self.A, self.B, P);
  self thread pipefx (P, vec, damageOwner);
  return true;
}

// Leak at P in the direction vec, with its sounds. The effect replays for
// the leak's time, unless the map is over its limit of leaks.
//
pipefx (P, vec, damageOwner)
{
  time = level._pipes.fx_time[self.script_noteworthy];
  intervals = Int (level._pipe_fx_time / time);
  hitsnd = level._pipes._sound[self.script_noteworthy + "_hit"];
  loopsnd = level._pipes._sound[self.script_noteworthy + "_loop"];
  endsnd = level._pipes._sound[self.script_noteworthy + "_end"];

  snd = Spawn ("script_origin", P);
  snd Hide ();
  snd PlaySound (hitsnd);
  snd PlayLoopSound (loopsnd);
  self.pipe_fx_array[self.pipe_fx_array.size] = snd;

  level._pipes.num_pipe_fx++;

  if (isSP () || self.script_noteworthy != "steam")
    self thread pipe_damage (P, vec, damageOwner, snd);

  // We are the newest leak, so the first play doesn't count against the
  // limit.
  //
  PlayFX (level._pipes._effect[self.script_noteworthy], P, vec);
  wait time;
  intervals--;

  while (level._pipes.num_pipe_fx <= level_limit_pipe_fx && intervals > 0)
  {
    PlayFX (level._pipes._effect[self.script_noteworthy], P, vec);
    wait time;
    intervals--;
  }
  snd PlaySound (endsnd);
  wait (.5);
  snd StopLoopSound (loopsnd);
  snd Delete ();
  self.pipe_fx_array = array_removeUndefined (self.pipe_fx_array);

  level._pipes.num_pipe_fx--;
}

// Hurt whoever stands in the leak, every 0.4 seconds while it lasts.
//
pipe_damage (P, vec, damageOwner, fx)
{
  if (!allow_pipe_damage ())
    return;

  fx endon ("death");

  origin = fx.origin + vector_multiply (VectorNormalize (vec), 40);
  dmg = level._pipes._dmg[self.script_noteworthy];

  while (1)
  {
    // Hurting as a trigger keeps the dirt effect off the screen. Note that
    // we only credit the shooter while they are still connected.
    //
    if (!isdefined (self.damageOwner))
    {
      self RadiusDamage (origin, 36, dmg, dmg * 0.75, undefined, "MOD_TRIGGER_HURT");
    }
    else
    {
      self RadiusDamage (origin, 36, dmg, dmg * 0.75, damageOwner, "MOD_TRIGGER_HURT");
    }

    wait (0.4);
  }
}

// Return true if leaks hurt, which only happens in the single player game.
//
allow_pipe_damage ()
{
  if (!isSP ())
    return false;

  if (!isDefined (level.pipesDamage))
    return true;

  return (level.pipesDamage);
}

// Map each means of damage to the function that places its leak. A bullet
// leaks where it hits, an explosion on the pipe's side nearest to it, and
// any other damage doesn't leak.
//
methodsInit ()
{
  level._pipes._pipe_methods = [];
  level._pipes._pipe_methods["MOD_UNKNOWN"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_PISTOL_BULLET"] = ::pipe_calc_ballistic;
  level._pipes._pipe_methods["MOD_RIFLE_BULLET"] = ::pipe_calc_ballistic;
  level._pipes._pipe_methods["MOD_GRENADE"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_GRENADE_SPLASH"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_PROJECTILE"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_PROJECTILE_SPLASH"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_TRIGGER_HURT"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_EXPLOSIVE"] = ::pipe_calc_splash;
  level._pipes._pipe_methods["MOD_EXPLOSIVE_BULLET"] = ::pipe_calc_splash;
}

pipe_calc_ballistic (P, type)
{
  return P;
}

pipe_calc_splash (P, type)
{
  vec = VectorNormalize (VectorFromLineToPoint (self.A, self.B, P));
  P = PointOnSegmentNearestToPoint (self.A, self.B, P);
  return (P + vector_multiply (vec, 4));
}

pipe_calc_nofx (P, type)
{
  return undefined;
}

// Load the effects and sounds of the leak kinds the map's pipes use. A
// water pipe leaks steam.
//
precacheFX ()
{
  steam = false;
  fire = false;
  foreach (value in self)
  {
    if (value.script_noteworthy == "water")
      value.script_noteworthy = "steam";

    if (value.script_noteworthy == "steam")
    {
      value willNeverChange ();
      steam = true;
    }
    else if (value.script_noteworthy == "fire")
    {
      value willNeverChange ();
      fire = true;
    }
    else
    {
      println ("Unknown 'pipe_shootable' script_noteworthy type '%s'\n", value.script_noteworthy);
    }
  }

  if (steam)
  {
    level._pipes._effect["steam"] = LoadFX ("impacts/pipe_steam");
    level._pipes._sound["steam_hit"] = "mtl_steam_pipe_hit";
    level._pipes._sound["steam_loop"] = "mtl_steam_pipe_hiss_loop";
    level._pipes._sound["steam_end"] = "mtl_steam_pipe_hiss_loop_end";
    level._pipes.fx_time["steam"] = 3;
    level._pipes._dmg["steam"] = 5;
  }

  if (fire)
  {
    level._pipes._effect["fire"] = LoadFX ("impacts/pipe_fire");
    level._pipes._sound["fire_hit"] = "mtl_gas_pipe_hit";
    level._pipes._sound["fire_loop"] = "mtl_gas_pipe_flame_loop";
    level._pipes._sound["fire_end"] = "mtl_gas_pipe_flame_end";
    level._pipes.fx_time["fire"] = 3;
    level._pipes._dmg["fire"] = 5;
  }
}
