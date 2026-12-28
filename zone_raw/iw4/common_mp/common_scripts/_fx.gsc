#include common_scripts\utility;
#include common_scripts\_createfx;

// Map effects. The map's effects script fills level.createFXent with the
// effects that the createfx editor placed, and initFX() starts each one by
// its type. Exploders are created the same way
// and wait to be set off (see _load.gsc).
//
// The older functions below (loopfx(), gunfireloopfx(), and the like) are
// what maps called before createfx existed.
//

// Start the map's effects, once the map's effect scripts have run.
//
initFX ()
{
  if (!isdefined (level.func))
  {
    // As in _load.gsc.
    //
    level.func = [];
  }
  if (!isdefined (level.func["create_triggerfx"]))
    level.func["create_triggerfx"] = ::create_triggerfx;

  // An exploder set off before the effects exist has to wait for them, so
  // the exploder function changes once they do. This keeps that wait out of
  // every exploder call.
  //
  // The effects exist after two frame ends: the first for the map's effects
  // script, and the second for the effects that its start functions load.
  //
  level.exploderFunction = ::exploder_before_load;
  waittillframeend;
  waittillframeend;
  level.exploderFunction = ::exploder_after_load;

  /# setDevDvarIfUninitialized ("scr_map_exploder_dump", 0); #/

  for (i = 0; i < level.createFXent.size; i++)
  {
    ent = level.createFXent[i];
    ent set_forward_and_up_vectors ();

    if (ent.v["type"] == "loopfx")
      ent thread loopfxthread ();
    if (ent.v["type"] == "oneshotfx")
      ent thread oneshotfxthread ();
    if (ent.v["type"] == "soundfx")
      ent thread create_loopsound ();
  }
}

// Print the effect as a map entity, if the debug dvar is set.
//
print_org (fxcommand, fxId, fxPos, waittime)
{
  if (GetDvar ("debug") == "1")
  {
    println ("{");
    println ("\"origin\" \"" + fxPos[0] + " " + fxPos[1] + " " + fxPos[2] + "\"");
    println ("\"classname\" \"script_model\"");
    println ("\"model\" \"fx\"");
    println ("\"script_fxcommand\" \"" + fxcommand + "\"");
    println ("\"script_fxid\" \"" + fxId + "\"");
    println ("\"script_delay\" \"" + waittime + "\"");
    println ("}");
  }
}

// @@ Does nothing.
//
OneShotfx (fxId, fxPos, waittime, fxPos2)
{
}

// Create the exploder num with the effect fxId at fxPos, aimed at fxPos2.
//
// @@ The early return skips the old way that follows, so the arguments
// after waittime are unused.
//
exploderfx (num, fxId, fxPos, waittime, fxPos2, fireFx, fireFxDelay, fireFxSound, fxSound, fxQuake, fxDamage, soundalias, repeat, delay_min, delay_max, damage_radius, fireFxTimeout, exploder_group)
{
  if (1)
  {
    ent = createExploder (fxId);
    ent.v["origin"] = fxPos;
    ent.v["angles"] = (0, 0, 0);
    if (isdefined (fxPos2))
      ent.v["angles"] = vectortoangles (fxPos2 - fxPos);
    ent.v["delay"] = waittime;
    ent.v["exploder"] = num;
    return;
  }
  fx = spawn ("script_origin", (0, 0, 0));
  fx.origin = fxPos;
  fx.angles = vectortoangles (fxPos2 - fxPos);
  fx.script_exploder = num;
  fx.script_fxid = fxId;
  fx.script_delay = waittime;

  fx.script_firefx = fireFx;
  fx.script_firefxdelay = (fireFxDelay);
  fx.script_firefxsound = fireFxSound;

  fx.script_sound = fxSound;
  fx.script_earthquake = fxQuake;
  fx.script_damage = (fxDamage);
  fx.script_radius = (damage_radius);
  fx.script_soundalias = soundalias;
  fx.script_firefxtimeout = (fireFxTimeout);
  fx.script_repeat = (repeat);
  fx.script_delay_min = (delay_min);
  fx.script_delay_max = (delay_max);
  fx.script_exploder_group = exploder_group;

  forward = anglestoforward (fx.angles);
  forward = vector_multiply (forward, 150);
  fx.targetPos = fxPos + forward;

  if (!isdefined (level._script_exploders))
    level._script_exploders = [];
  level._script_exploders[level._script_exploders.size] = fx;

  createfx_showOrigin (fxid, fxPos, waittime, fxpos2, "exploderfx", fx, undefined, fireFx, fireFxDelay,
                       fireFxSound, fxSound, fxQuake, fxDamage, soundalias, repeat, delay_min, delay_max, damage_radius, fireFxTimeout);
}

// Create a looping effect at fxPos, aimed at fxPos2, that repeats every
// waittime seconds. Deprecated in favor of the createfx effects.
//
loopfx (fxId, fxPos, waittime, fxPos2, fxStart, fxStop, timeout)
{
  println ("Loopfx is deprecated!");
  ent = createLoopEffect (fxId);
  ent.v["origin"] = fxPos;
  ent.v["angles"] = (0, 0, 0);
  if (isdefined (fxPos2))
    ent.v["angles"] = vectortoangles (fxPos2 - fxPos);
  ent.v["delay"] = waittime;
}

create_looper ()
{
  self.looper = playLoopedFx (level._effect[self.v["fxid"]], self.v["delay"], self.v["origin"], 0, self.v["forward"], self.v["up"]);
  create_loopsound ();
}

// Start the effect's looping sound, if it has one. A stoppable sound ends
// with its effect.
//
create_loopsound ()
{
  self notify ("stop_loop");
  if (isdefined (self.v["soundalias"]) && (self.v["soundalias"] != "nil"))
  {
    if (isdefined (self.v["stopable"]) && self.v["stopable"])
    {
      if (isdefined (self.looper))
        self.looper thread loop_fx_sound (self.v["soundalias"], self.v["origin"], "death");
      else
        thread loop_fx_sound (self.v["soundalias"], self.v["origin"], "stop_loop");
    }
    else
    {
      if (isdefined (self.looper))
        self.looper thread loop_fx_sound (self.v["soundalias"], self.v["origin"]);
      else
        thread loop_fx_sound (self.v["soundalias"], self.v["origin"]);
    }
  }
}

// Run the looping effect. With fxStart and fxStop it starts and stops on
// the "start fx" and "stop fx" notifications of the level.
//
loopfxthread ()
{
  waitframe ();

  if (isdefined (self.fxStart))
    level waittill ("start fx" + self.fxStart);

  while (1)
  {
    create_looper ();

    if (isdefined (self.timeout))
      thread loopfxStop (self.timeout);

    if (isdefined (self.fxStop))
      level waittill ("stop fx" + self.fxStop);
    else
      return;

    if (isdefined (self.looper))
      self.looper delete ();

    if (isdefined (self.fxStart))
      level waittill ("start fx" + self.fxStart);
    else
      return;
  }
}

// @@ Unused, as are the three below: createfx editing hooks of the old
// effects.
//
loopfxChangeID (ent)
{
  self endon ("death");
  ent waittill ("effect id changed", change);
}

loopfxChangeOrg (ent)
{
  self endon ("death");
  for (;;)
  {
    ent waittill ("effect org changed", change);
    self.origin = change;
  }
}

loopfxChangeDelay (ent)
{
  self endon ("death");
  ent waittill ("effect delay changed", change);
}

loopfxDeletion (ent)
{
  self endon ("death");
  ent waittill ("effect deleted");
  self delete ();
}

loopfxStop (timeout)
{
  self endon ("death");
  wait (timeout);
  self.looper delete ();
}

// Play sound at Pos, looping, for the rest of the match.
//
loopSound (sound, Pos, waittime)
{
  level thread loopSoundthread (sound, Pos, waittime);
}

loopSoundthread (sound, pos, waittime)
{
  org = spawn ("script_origin", (pos));

  org.origin = pos;
  org playLoopSound (sound);
}

// Fire the effect in bursts at fxPos, as distant gunfire: a burst of
// shotsMin to shotsMax shots, shotdelayMin to shotdelayMax seconds apart,
// then a pause of betweenSetsMin to betweenSetsMax seconds.
//
gunfireloopfx (fxId, fxPos, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax)
{
  thread gunfireloopfxthread (fxId, fxPos, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax);
}

gunfireloopfxthread (fxId, fxPos, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax)
{
  level endon ("stop all gunfireloopfx");
  waitframe ();

  if (betweenSetsMax < betweenSetsMin)
  {
    temp = betweenSetsMax;
    betweenSetsMax = betweenSetsMin;
    betweenSetsMin = temp;
  }

  betweenSetsBase = betweenSetsMin;
  betweenSetsRange = betweenSetsMax - betweenSetsMin;

  if (shotdelayMax < shotdelayMin)
  {
    temp = shotdelayMax;
    shotdelayMax = shotdelayMin;
    shotdelayMin = temp;
  }

  shotdelayBase = shotdelayMin;
  shotdelayRange = shotdelayMax - shotdelayMin;

  if (shotsMax < shotsMin)
  {
    temp = shotsMax;
    shotsMax = shotsMin;
    shotsMin = temp;
  }

  shotsBase = shotsMin;
  shotsRange = shotsMax - shotsMin;

  fxEnt = spawnFx (level._effect[fxId], fxPos);

  if (!level.createFX_enabled)
    fxEnt willNeverChange ();

  for (;;)
  {
    shotnum = shotsBase + randomint (shotsRange);
    for (i = 0; i < shotnum; i++)
    {
      triggerFx (fxEnt);

      wait (shotdelayBase + randomfloat (shotdelayRange));
    }
    wait (betweenSetsBase + randomfloat (betweenSetsRange));
  }
}

// As above, aimed at fxPos2, and with the rate scaled by setfireloopmod().
//
gunfireloopfxVec (fxId, fxPos, fxPos2, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax)
{
  thread gunfireloopfxVecthread (fxId, fxPos, fxPos2, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax);
}

gunfireloopfxVecthread (fxId, fxPos, fxPos2, shotsMin, shotsMax, shotdelayMin, shotdelayMax, betweenSetsMin, betweenSetsMax)
{
  level endon ("stop all gunfireloopfx");
  waitframe ();

  if (betweenSetsMax < betweenSetsMin)
  {
    temp = betweenSetsMax;
    betweenSetsMax = betweenSetsMin;
    betweenSetsMin = temp;
  }

  betweenSetsBase = betweenSetsMin;
  betweenSetsRange = betweenSetsMax - betweenSetsMin;

  if (shotdelayMax < shotdelayMin)
  {
    temp = shotdelayMax;
    shotdelayMax = shotdelayMin;
    shotdelayMin = temp;
  }

  shotdelayBase = shotdelayMin;
  shotdelayRange = shotdelayMax - shotdelayMin;

  if (shotsMax < shotsMin)
  {
    temp = shotsMax;
    shotsMax = shotsMin;
    shotsMin = temp;
  }

  shotsBase = shotsMin;
  shotsRange = shotsMax - shotsMin;

  fxPos2 = vectornormalize (fxPos2 - fxPos);

  fxEnt = spawnFx (level._effect[fxId], fxPos, fxPos2);

  if (!level.createFX_enabled)
    fxEnt willNeverChange ();

  for (;;)
  {
    shotnum = shotsBase + randomint (shotsRange);
    for (i = 0; i < int (shotnum / level.fxfireloopmod); i++)
    {
      triggerFx (fxEnt);
      delay = ((shotdelayBase + randomfloat (shotdelayRange)) * level.fxfireloopmod);
      if (delay < .05)
        delay = .05;
      wait delay;
    }
    wait (shotdelayBase + randomfloat (shotdelayRange));
    wait (betweenSetsBase + randomfloat (betweenSetsRange));
  }
}

// Fire the gunfire effects value times as often.
//
setfireloopmod (value)
{
  level.fxfireloopmod = 1 / value;
}

// Create the effect that the entity describes with its script_fx* keys,
// then delete the entity.
//
setup_fx ()
{
  if ((!isdefined (self.script_fxid)) || (!isdefined (self.script_fxcommand)) || (!isdefined (self.script_delay)))
  {
    return;
  }

  if (isdefined (self.model))
    if (self.model == "toilet")
    {
      self thread burnville_paratrooper_hack ();
      return;
    }

  org = undefined;
  if (isdefined (self.target))
  {
    ent = getent (self.target, "targetname");
    if (isdefined (ent))
      org = ent.origin;
  }

  fxStart = undefined;
  if (isdefined (self.script_fxstart))
    fxStart = self.script_fxstart;

  fxStop = undefined;
  if (isdefined (self.script_fxstop))
    fxStop = self.script_fxstop;

  if (self.script_fxcommand == "OneShotfx")
    OneShotfx (self.script_fxId, self.origin, self.script_delay, org);
  if (self.script_fxcommand == "loopfx")
    loopfx (self.script_fxId, self.origin, self.script_delay, org, fxStart, fxStop);
  if (self.script_fxcommand == "loopsound")
    loopsound (self.script_fxId, self.origin, self.script_delay);

  self delete ();
}

// Play the effect of the toilet model of one single player level every 30
// to 70 seconds.
//
burnville_paratrooper_hack ()
{
  normal = (0, 0, self.angles[1]);
  id = level._effect[self.script_fxId];
  origin = self.origin;

  wait 1;
  level thread burnville_paratrooper_hack_loop (normal, origin, id);
  self delete ();
}

burnville_paratrooper_hack_loop (normal, origin, id)
{
  while (1)
  {
    playfx (id, origin);
    wait (30 + randomfloat (40));
  }
}

// Spawn the oneshot effect and play it, with its sound.
//
create_triggerfx ()
{
  if (!verify_effects_assignment (self.v["fxid"]))
    return;

  self.looper = spawnFx (level._effect[self.v["fxid"]], self.v["origin"], self.v["forward"], self.v["up"]);
  triggerFx (self.looper, self.v["delay"]);

  if (!level.createFX_enabled)
    self.looper willNeverChange ();

  create_loopsound ();
}

// Return true if the effect is loaded. Otherwise, collect it for the
// missing effects report and return false.
//
verify_effects_assignment (effectID)
{
  if (isdefined (level._effect[effectID]))
    return true;
  if (!isdefined (level._missing_FX))
    level._missing_FX = [];
  level._missing_FX[self.v["fxid"]] = effectID;
  verify_effects_assignment_print (effectID);
  return false;
}

// Print the missing effects and assert.
//
verify_effects_assignment_print (effectID)
{
  level notify ("verify_effects_assignment_print");
  level endon ("verify_effects_assignment_print");
  wait .05; // Collect the frame's misses into one report.

  println ("Error:");
  println ("Error:**********MISSING EFFECTS IDS**********");
  keys = getarraykeys (level._missing_FX);
  foreach (key in keys)
  {
    println ("Error: Missing Effects ID assignment for: " + key);
  }
  println ("Error:");

  assertmsg ("Missing Effects ID assignments ( see console )");
}

// Play the oneshot effect after its delay.
//
OneShotfxthread ()
{
  waitframe ();

  if (self.v["delay"] > 0)
    wait self.v["delay"];

  [[level.func["create_triggerfx"]]] ();
}