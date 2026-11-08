#include maps\mp\_utility;
#include common_scripts\utility;

// The Predator missile kill streak: the player steers a missile from high
// above the map, watching through its camera in thermal vision.
//
// The map can place remoteMissileSpawn points, each targeting where its
// missile aims. Without them the missile comes from above and behind the
// player, at a launch geometry that suits most maps and is tuned for the
// two that need a lower launch.
//
init ()
{
  mapname = getDvar ("mapname");
  if (mapname == "mp_suburbia")
  {
    level.missileRemoteLaunchVert = 7000;
    level.missileRemoteLaunchHorz = 10000;
    level.missileRemoteLaunchTargetDist = 2000;
  }
  else if (mapname == "mp_mainstreet")
  {
    level.missileRemoteLaunchVert = 7000;
    level.missileRemoteLaunchHorz = 10000;
    level.missileRemoteLaunchTargetDist = 2000;
  }
  else
  {
    level.missileRemoteLaunchVert = 14000;
    level.missileRemoteLaunchHorz = 7000;
    level.missileRemoteLaunchTargetDist = 1500;
  }
  precacheItem ("remotemissile_projectile_mp");
  precacheShader ("ac130_overlay_grain");
  precacheString (&"MP_CIVILIAN_AIR_TRAFFIC");

  level.rockets = [];

  level.killstreakFuncs["predator_missile"] = ::tryUsePredatorMissile;

  level.missilesForSightTraces = [];
}

// Launch the missile and put the player in control of it. Return false if
// the player didn't get to ride it, or if civilian air traffic keeps the
// sky closed.
//
tryUsePredatorMissile (lifeId)
{
  if (isDefined (level.civilianJetFlyBy))
  {
    self iPrintLnBold (&"MP_CIVILIAN_AIR_TRAFFIC");
    return false;
  }

  self setUsingRemote ("remotemissile");
  result = self maps\mp\killstreaks\_killstreaks::initRideKillstreak ();
  if (result != "success")
  {
    if (result != "disconnect")
      self clearUsingRemote ();

    return false;
  }

  level thread _fire (lifeId, self);

  return true;
}

// Return the launch point with the most enemies in its view.
//
// Every enemy scores 2 for the launch point whose target is nearest to them.
// Then each launch point scores 1 for every enemy, plus 3 if the enemy can
// see it, and a tie goes to a coin toss.
//
getBestSpawnPoint (remoteMissileSpawnPoints)
{
  validEnemies = [];

  foreach (spawnPoint in remoteMissileSpawnPoints)
  {
    spawnPoint.validPlayers = [];
    spawnPoint.spawnScore = 0;
  }

  foreach (player in level.players)
  {
    if (!isReallyAlive (player))
      continue;

    if (player.team == self.team)
      continue;

    if (player.team == "spectator")
      continue;

    bestDistance = 999999999;
    bestSpawnPoint = undefined;

    foreach (spawnPoint in remoteMissileSpawnPoints)
    {
      spawnPoint.validPlayers[spawnPoint.validPlayers.size] = player;

      potentialBestDistance = Distance2D (spawnPoint.targetent.origin, player.origin);

      if (potentialBestDistance <= bestDistance)
      {
        bestDistance = potentialBestDistance;
        bestSpawnpoint = spawnPoint;
      }
    }

    assertEx (isDefined (bestSpawnPoint), "Closest remote-missile spawnpoint undefined for player: " + player.name);
    bestSpawnPoint.spawnScore += 2;
  }

  bestSpawn = remoteMissileSpawnPoints[0];
  foreach (spawnPoint in remoteMissileSpawnPoints)
  {
    foreach (player in spawnPoint.validPlayers)
    {
      // @@ The running score is compared after every enemy, so the best
      // point is picked from partial scores.
      //
      spawnPoint.spawnScore += 1;

      if (bulletTracePassed (player.origin + (0, 0, 32), spawnPoint.origin, false, player))
        spawnPoint.spawnScore += 3;

      if (spawnPoint.spawnScore > bestSpawn.spawnScore)
      {
        bestSpawn = spawnPoint;
      }
      else if (spawnPoint.spawnScore == bestSpawn.spawnScore)
      {
        if (coinToss ())
          bestSpawn = spawnPoint;
      }
    }
  }

  return (bestSpawn);
}

drawLine (start, end, timeSlice, color)
{
  drawTime = int (timeSlice * 20);
  for (time = 0; time < drawTime; time++)
  {
    line (start, end, color, false, 1);
    wait (0.05);
  }
}
// Fire the missile for the player, from the best launch point 14000 units
// back along its line to the target, or from the default geometry.
//
_fire (lifeId, player)
{
  remoteMissileSpawnArray = getEntArray ("remoteMissileSpawn", "targetname");

  foreach (spawn in remoteMissileSpawnArray)
  {
    if (isDefined (spawn.target))
      spawn.targetEnt = getEnt (spawn.target, "targetname");
  }

  if (remoteMissileSpawnArray.size > 0)
    remoteMissileSpawn = player getBestSpawnPoint (remoteMissileSpawnArray);
  else
    remoteMissileSpawn = undefined;

  if (isDefined (remoteMissileSpawn))
  {
    startPos = remoteMissileSpawn.origin;
    targetPos = remoteMissileSpawn.targetEnt.origin;

    vector = vectorNormalize (startPos - targetPos);
    startPos = vector_multiply (vector, 14000) + targetPos;

    rocket = MagicBullet ("remotemissile_projectile_mp", startpos, targetPos, player);
  }
  else
  {
    upVector = (0, 0, level.missileRemoteLaunchVert);
    backDist = level.missileRemoteLaunchHorz;
    targetDist = level.missileRemoteLaunchTargetDist;

    forward = AnglesToForward (player.angles);
    startpos = player.origin + upVector + forward * backDist * -1;
    targetPos = player.origin + forward * targetDist;

    rocket = MagicBullet ("remotemissile_projectile_mp", startpos, targetPos, player);
  }

  if (!IsDefined (rocket))
  {
    player clearUsingRemote ();
    return;
  }

  rocket thread maps\mp\gametypes\_weapons::AddMissileToSightTraces (player.team);

  rocket thread handleDamage ();

  rocket.lifeId = lifeId;
  rocket.type = "remote";
  MissileEyes (player, rocket);
}

/#
// Fire a missile and ride it for 2 seconds, for testing.
//
_fire_noplayer (lifeId, player)
{
  upVector = (0, 0, level.missileRemoteLaunchVert);
  backDist = level.missileRemoteLaunchHorz;
  targetDist = level.missileRemoteLaunchTargetDist;

  forward = AnglesToForward (player.angles);
  startpos = player.origin + upVector + forward * backDist * -1;
  targetPos = player.origin + forward * targetDist;

  rocket = MagicBullet ("remotemissile_projectile_mp", startpos, targetPos, player);

  if (!IsDefined (rocket))
    return;

  rocket thread handleDamage ();

  rocket.lifeId = lifeId;
  rocket.type = "remote";

  player CameraLinkTo (rocket, "tag_origin");
  player ControlsLinkTo (rocket);

  rocket thread Rocket_CleanupOnDeath ();

  wait (2.0);

  player ControlsUnlink ();
  player CameraUnlink ();
}
#/

// @@ Makes the missile take damage, which it then only prints.
//
handleDamage ()
{
  self endon ("death");
  self endon ("deleted");

  self setCanDamage (true);

  for (;;)
  {
    self waittill ("damage");

    println ("projectile damaged!");
  }
}

// Ride the missile in its camera until it explodes, then show a moment of
// static and give the player their view back.
//
MissileEyes (player, rocket)
{
  player endon ("joined_team");
  player endon ("joined_spectators");

  rocket thread Rocket_CleanupOnDeath ();
  player thread Player_CleanupOnGameEnded (rocket);
  player thread Player_CleanupOnTeamChange (rocket);

  player VisionSetMissilecamForPlayer ("black_bw", 0);

  player endon ("disconnect");

  if (isDefined (rocket))
  {
    player VisionSetMissilecamForPlayer (game["thermal_vision"], 1.0);
    player thread delayedFOFOverlay ();
    player CameraLinkTo (rocket, "tag_origin");
    player ControlsLinkTo (rocket);

    if (getDvarInt ("camera_thirdPerson"))
      player setThirdPersonDOF (false);

    rocket waittill ("death");

    // A missile that runs out of time deletes itself right after its death
    // notification, so it may be gone already.
    //
    if (isDefined (rocket))
      player maps\mp\_matchdata::logKillstreakEvent ("predator_missile", rocket.origin);

    player ControlsUnlink ();
    player freezeControlsWrapper (true);

    // A missile that made the final kill ends the match before we get
    // here, and we still show the static then.
    //
    if (!level.gameEnded || isDefined (player.finalKill))
      player thread staticEffect (0.5);

    wait (0.5);

    player ThermalVisionFOFOverlayOff ();

    player CameraUnlink ();

    if (getDvarInt ("camera_thirdPerson"))
      player setThirdPersonDOF (true);
  }

  player clearUsingRemote ();
}

// Turn on the thermal friend-or-foe overlay once the vision has switched.
//
delayedFOFOverlay ()
{
  self endon ("death");
  self endon ("disconnect");
  level endon ("game_ended");

  wait (0.15);

  self ThermalVisionFOFOverlayOn ();
}

// Cover the player's screen with static for duration seconds.
//
staticEffect (duration)
{
  self endon ("disconnect");

  staticBG = newClientHudElem (self);
  staticBG.horzAlign = "fullscreen";
  staticBG.vertAlign = "fullscreen";
  staticBG setShader ("white", 640, 480);
  staticBG.archive = true;
  staticBG.sort = 10;

  static = newClientHudElem (self);
  static.horzAlign = "fullscreen";
  static.vertAlign = "fullscreen";
  static setShader ("ac130_overlay_grain", 640, 480);
  static.archive = true;
  static.sort = 20;

  wait (duration);

  static destroy ();
  staticBG destroy ();
}

// Give the player their view back if they change team in flight.
//
Player_CleanupOnTeamChange (rocket)
{
  rocket endon ("death");
  self endon ("disconnect");

  self waittill_any ("joined_team", "joined_spectators");

  if (self.team != "spectator")
  {
    self ThermalVisionFOFOverlayOff ();
    self ControlsUnlink ();
    self CameraUnlink ();

    if (getDvarInt ("camera_thirdPerson"))
      self setThirdPersonDOF (true);
  }
  self clearUsingRemote ();

  level.remoteMissileInProgress = undefined;
}

// Keep the missile in level.rockets while it flies, for the EMP to destroy
// (see _emp.gsc).
//
Rocket_CleanupOnDeath ()
{
  entityNumber = self getEntityNumber ();
  level.rockets[entityNumber] = self;
  self waittill ("death");

  level.rockets[entityNumber] = undefined;
}

// Give the player their view back if the match ends in flight.
//
Player_CleanupOnGameEnded (rocket)
{
  rocket endon ("death");
  self endon ("death");

  level waittill ("game_ended");

  self ThermalVisionFOFOverlayOff ();
  self ControlsUnlink ();
  self CameraUnlink ();

  if (getDvarInt ("camera_thirdPerson"))
    self setThirdPersonDOF (true);
}
