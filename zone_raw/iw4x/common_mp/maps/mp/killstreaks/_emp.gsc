#include maps\mp\_utility;
#include common_scripts\utility;

// The EMP kill streak: for 60 seconds it jams the enemies, which takes away
// their radar and kill streaks, and it destroys the killstreak vehicles in
// the air. In free-for-all it jams everyone but its owner.
//
init ()
{
  level._effect["emp_flash"] = loadfx ("explosions/emp_flash_mp");

  level.teamEMPed["allies"] = false;
  level.teamEMPed["axis"] = false;
  level.empPlayer = undefined;

  if (level.teamBased)
    level thread EMP_TeamTracker ();
  else
    level thread EMP_PlayerTracker ();

  level.killstreakFuncs["emp"] = ::EMP_Use;

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);
    player thread onPlayerSpawned ();
  }
}

// Jam the player on spawning while their team is under an EMP.
//
onPlayerSpawned ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("spawned_player");

    if ((level.teamBased && level.teamEMPed[self.team]) || (!level.teamBased && isDefined (level.empPlayer) && level.empPlayer != self))
      self setEMPJammed (true);
  }
}

// Set off the EMP. Return true, since nothing prevents it.
//
// @@ The delay is passed along but never waited for.
//
EMP_Use (lifeId, delay)
{
  assert (isDefined (self));

  if (!isDefined (delay))
    delay = 5.0;

  myTeam = self.pers["team"];
  otherTeam = level.otherTeam[myTeam];

  if (level.teamBased)
    self thread EMP_JamTeam (otherTeam, 60.0, delay);
  else
    self thread EMP_JamPlayers (self, 60.0, delay);

  self maps\mp\_matchdata::logKillstreakEvent ("emp", self.origin);
  self notify ("used_emp");

  return true;
}

// Jam teamName for duration seconds. A new EMP on the same team takes over
// from the one in progress.
//
EMP_JamTeam (teamName, duration, delay)
{
  level endon ("game_ended");

  assert (teamName == "allies" || teamName == "axis");

  thread teamPlayerCardSplash ("used_emp", self);

  level notify ("EMP_JamTeam" + teamName);
  level endon ("EMP_JamTeam" + teamName);

  foreach (player in level.players)
  {
    player playLocalSound ("emp_activate");

    if (player.team != teamName)
      continue;

    // Scrambler's radar jamming stops while its owner is jammed.
    //
    if (player _hasPerk ("specialty_localjammer"))
      player RadarJamOff ();
  }

  visionSetNaked ("coup_sunblind", 0.1);
  thread empEffects ();

  wait (0.1);

  // Set the blinding vision again. Normally this changes nothing, but a
  // client that got both changes in one packet then fades from the bright
  // vision to the normal one instead of skipping it.
  //
  visionSetNaked ("coup_sunblind", 0);
  visionSetNaked (getDvar ("mapname"), 3.0);

  level.teamEMPed[teamName] = true;
  level notify ("emp_update");

  level destroyActiveVehicles (self);

  maps\mp\gametypes\_hostmigration::waitLongDurationWithHostMigrationPause (duration);

  level.teamEMPed[teamName] = false;

  foreach (player in level.players)
  {
    if (player.team != teamName)
      continue;

    if (player _hasPerk ("specialty_localjammer"))
      player RadarJamOn ();
  }

  level notify ("emp_update");
}

// As above, for free-for-all: jam everyone but owner.
//
EMP_JamPlayers (owner, duration, delay)
{
  level notify ("EMP_JamPlayers");
  level endon ("EMP_JamPlayers");

  assert (isDefined (owner));

  foreach (player in level.players)
  {
    player playLocalSound ("emp_activate");

    if (player == owner)
      continue;

    if (player _hasPerk ("specialty_localjammer"))
      player RadarJamOff ();
  }

  visionSetNaked ("coup_sunblind", 0.1);
  thread empEffects ();

  wait (0.1);

  // As above.
  //
  visionSetNaked ("coup_sunblind", 0);
  visionSetNaked (getDvar ("mapname"), 3.0);

  level notify ("emp_update");

  level.empPlayer = owner;
  level.empPlayer thread empPlayerFFADisconnect ();
  level destroyActiveVehicles (owner);

  level notify ("emp_update");

  maps\mp\gametypes\_hostmigration::waitLongDurationWithHostMigrationPause (duration);

  foreach (player in level.players)
  {
    if (player == owner)
      continue;

    if (player _hasPerk ("specialty_localjammer"))
      player RadarJamOn ();
  }

  level.empPlayer = undefined;
  level notify ("emp_update");
  level notify ("emp_ended");
}

// Update the jamming when the EMP's owner leaves.
//
// @@ Their EMP still holds, since empPlayer stays set until it ends.
//
empPlayerFFADisconnect ()
{
  level endon ("EMP_JamPlayers");
  level endon ("emp_ended");

  self waittill ("disconnect");
  level notify ("emp_update");
}

// Show each player the flash high up in front of them.
//
empEffects ()
{
  foreach (player in level.players)
  {
    playerForward = anglestoforward (player.angles);
    playerForward = (playerForward[0], playerForward[1], 0);
    playerForward = VectorNormalize (playerForward);

    empDistance = 20000;

    empEnt = Spawn ("script_model", player.origin + (0, 0, 8000) + Vector_Multiply (playerForward, empDistance));
    empEnt setModel ("tag_origin");
    empEnt.angles = empEnt.angles + (270, 0, 0);
    empEnt thread empEffect (player);
  }
}

empEffect (player)
{
  player endon ("disconnect");

  wait (0.5);
  PlayFXOnTagForClients (level._effect["emp_flash"], self, "tag_origin", player);
}

// Keep each player's jamming in line with their team's EMP state.
//
EMP_TeamTracker ()
{
  level endon ("game_ended");

  for (;;)
  {
    level waittill_either ("joined_team", "emp_update");

    foreach (player in level.players)
    {
      if (player.team == "spectator")
        continue;

      player setEMPJammed (level.teamEMPed[player.team]);
    }
  }
}

// As above, for free-for-all.
//
EMP_PlayerTracker ()
{
  level endon ("game_ended");

  for (;;)
  {
    level waittill_either ("joined_team", "emp_update");

    foreach (player in level.players)
    {
      if (player.team == "spectator")
        continue;

      if (isDefined (level.empPlayer) && level.empPlayer != player)
        player setEMPJammed (true);
      else
        player setEMPJammed (false);
    }
  }
}

// Destroy the killstreak vehicles in play. If attacker is specified, then
// the kills are theirs.
//
destroyActiveVehicles (attacker)
{
  if (isDefined (attacker))
  {
    foreach (heli in level.helis)
      radiusDamage (heli.origin, 384, 5000, 5000, attacker);

    foreach (littleBird in level.littleBird)
      radiusDamage (littleBird.origin, 384, 5000, 5000, attacker);

    foreach (turret in level.turrets)
      radiusDamage (turret.origin, 16, 5000, 5000, attacker);

    foreach (rocket in level.rockets)
      rocket notify ("death");

    if (level.teamBased)
    {
      foreach (uav in level.uavModels["allies"])
        radiusDamage (uav.origin, 384, 5000, 5000, attacker);

      foreach (uav in level.uavModels["axis"])
        radiusDamage (uav.origin, 384, 5000, 5000, attacker);
    }
    else
    {
      foreach (uav in level.uavModels)
        radiusDamage (uav.origin, 384, 5000, 5000, attacker);
    }

    if (isDefined (level.ac130player))
      radiusDamage (level.ac130.planeModel.origin + (0, 0, 10), 1000, 5000, 5000, attacker);
  }
  else
  {
    foreach (heli in level.helis)
      radiusDamage (heli.origin, 384, 5000, 5000);

    foreach (littleBird in level.littleBird)
      radiusDamage (littleBird.origin, 384, 5000, 5000);

    foreach (turret in level.turrets)
      radiusDamage (turret.origin, 16, 5000, 5000);

    foreach (rocket in level.rockets)
      rocket notify ("death");

    if (level.teamBased)
    {
      foreach (uav in level.uavModels["allies"])
        radiusDamage (uav.origin, 384, 5000, 5000);

      foreach (uav in level.uavModels["axis"])
        radiusDamage (uav.origin, 384, 5000, 5000);
    }
    else
    {
      foreach (uav in level.uavModels)
        radiusDamage (uav.origin, 384, 5000, 5000);
    }

    if (isDefined (level.ac130player))
      radiusDamage (level.ac130.planeModel.origin + (0, 0, 10), 1000, 5000, 5000);
  }
}