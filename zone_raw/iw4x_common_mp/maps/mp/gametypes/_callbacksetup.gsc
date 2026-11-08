// The engine calls the CodeCallback_* functions below on game events, and
// each one forwards to the game type's handler in level.callback*. The
// defaults come from SetDefaultCallbacks() and a game type can replace any
// of them.
//
// Note that while the engine generates reflection probes, the map is only
// loaded for rendering, so the start and connect callbacks never return.
//

// Start the game type once, after the map's main script has run.
//
CodeCallback_StartGameType ()
{
  if (getDvar ("r_reflectionProbeGenerate") == "1")
    level waittill ("eternity");

  if (!isDefined (level.gametypestarted) || !level.gametypestarted)
  {
    [[level.callbackStartGameType]] ();

    level.gametypestarted = true;
  }
}

// Called when a player connects, and again on every map change.
//
CodeCallback_PlayerConnect ()
{
  if (getDvar ("r_reflectionProbeGenerate") == "1")
    level waittill ("eternity");

  self endon ("disconnect");
  [[level.callbackPlayerConnect]] ();
}

// Called on the player leaving the server, never between maps. Note that
// we notify disconnect first, which ends the player's threads.
//
CodeCallback_PlayerDisconnect ()
{
  self notify ("disconnect");
  [[level.callbackPlayerDisconnect]] ();
}

CodeCallback_PlayerDamage (eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, timeOffset)
{
  self endon ("disconnect");
  [[level.callbackPlayerDamage]] (eInflictor, eAttacker, iDamage, iDFlags, sMeansOfDeath, sWeapon, vPoint, vDir, sHitLoc, timeOffset);
}

CodeCallback_PlayerKilled (eInflictor, eAttacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, timeOffset, deathAnimDuration)
{
  self endon ("disconnect");
  [[level.callbackPlayerKilled]] (eInflictor, eAttacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, timeOffset, deathAnimDuration);
}

// Pass vehicle damage to the vehicle's own handler, if it has one, or else
// apply it as is.
//
CodeCallback_VehicleDamage (inflictor, attacker, damage, dFlags, meansOfDeath, weapon, point, dir, hitLoc, timeOffset, modelIndex, partName)
{
  if (isDefined (self.damageCallback))
    self [[self.damageCallback]] (inflictor, attacker, damage, dFlags, meansOfDeath, weapon, point, dir, hitLoc, timeOffset, modelIndex, partName);
  else
    self Vehicle_FinishDamage (inflictor, attacker, damage, dFlags, meansOfDeath, weapon, point, dir, hitLoc, timeOffset, modelIndex, partName);
}

// Called when the engine ends the match itself, for example, because the
// host's connection is too poor.
//
CodeCallback_CodeEndGame ()
{
  self endon ("disconnect");
  [[level.callbackCodeEndGame]] ();
}

// Called instead of the killed callback when the player has last stand.
//
CodeCallback_PlayerLastStand (eInflictor, eAttacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, timeOffset, deathAnimDuration)
{
  self endon ("disconnect");
  [[level.callbackPlayerLastStand]] (eInflictor, eAttacker, iDamage, sMeansOfDeath, sWeapon, vDir, sHitLoc, timeOffset, deathAnimDuration);
}

// Called for each player who reconnects after a host migration.
//
CodeCallback_PlayerMigrated ()
{
  self endon ("disconnect");
  [[level.callbackPlayerMigrated]] ();
}

// Called once when a host migration starts.
//
CodeCallback_HostMigration ()
{
  [[level.callbackHostMigration]] ();
}

// Flags of the damage callback's iDFlags argument.
//
SetupDamageFlags ()
{
  // Set by the engine.
  //
  level.iDFLAGS_RADIUS = 1; // Splash damage.
  level.iDFLAGS_NO_ARMOR = 2; // Ignores armor.
  level.iDFLAGS_NO_KNOCKBACK = 4; // View kick only.
  level.iDFLAGS_PENETRATION = 8; // Through a surface.
  level.iDFLAGS_STUN = 16; // Non-lethal.
  level.iDFLAGS_SHIELD_EXPLOSIVE_IMPACT = 32; // Into a shield.
  level.iDFLAGS_SHIELD_EXPLOSIVE_IMPACT_HUGE = 64; // As above, huge.
  level.iDFLAGS_SHIELD_EXPLOSIVE_SPLASH = 128; // Shield splash.

  // Set by the scripts.
  //
  level.iDFLAGS_NO_TEAM_PROTECTION = 256;
  level.iDFLAGS_NO_PROTECTION = 512;
  level.iDFLAGS_PASSTHRU = 1024;
}

SetupCallbacks ()
{
  SetDefaultCallbacks ();
  SetupDamageFlags ();
}

SetDefaultCallbacks ()
{
  level.callbackStartGameType = maps\mp\gametypes\_gamelogic::Callback_StartGameType;
  level.callbackPlayerConnect = maps\mp\gametypes\_playerlogic::Callback_PlayerConnect;
  level.callbackPlayerDisconnect = maps\mp\gametypes\_playerlogic::Callback_PlayerDisconnect;
  level.callbackPlayerDamage = maps\mp\gametypes\_damage::Callback_PlayerDamage;
  level.callbackPlayerKilled = maps\mp\gametypes\_damage::Callback_PlayerKilled;
  level.callbackCodeEndGame = maps\mp\gametypes\_gamelogic::Callback_CodeEndGame;
  level.callbackPlayerLastStand = maps\mp\gametypes\_damage::Callback_PlayerLastStand;
  level.callbackPlayerMigrated = maps\mp\gametypes\_playerlogic::Callback_PlayerMigrated;
  level.callbackHostMigration = maps\mp\gametypes\_hostmigration::Callback_HostMigration;
}

// Leave a map that doesn't support the game type, switching the game type
// to free-for-all for the next one.
//
AbortLevel ()
{
  println ("Aborting level - gametype is not supported");

  level.callbackStartGameType = ::callbackVoid;
  level.callbackPlayerConnect = ::callbackVoid;
  level.callbackPlayerDisconnect = ::callbackVoid;
  level.callbackPlayerDamage = ::callbackVoid;
  level.callbackPlayerKilled = ::callbackVoid;
  level.callbackCodeEndGame = ::callbackVoid;
  level.callbackPlayerLastStand = ::callbackVoid;
  level.callbackPlayerMigrated = ::callbackVoid;
  level.callbackHostMigration = ::callbackVoid;

  setdvar ("g_gametype", "dm");

  exitLevel (false);
}

callbackVoid ()
{
}
