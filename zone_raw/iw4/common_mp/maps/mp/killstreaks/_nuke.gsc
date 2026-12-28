#include common_scripts\utility;
#include maps\mp\_utility;

// The tactical nuke kill streak. After a countdown of scr_nukeTimer seconds
// (10 by default) it kills everyone and ends the match, won by the caller.
//
// With scr_nukeCancelMode 1, the caller dying during the countdown cancels
// the nuke, and with 2 the cancelled nuke also goes off as an EMP.
//
init ()
{
  precacheItem ("nuke_mp");
  precacheLocationSelector ("map_nuke_selector");
  precacheString (&"MP_TACTICAL_NUKE_CALLED");
  precacheString (&"MP_FRIENDLY_TACTICAL_NUKE");
  precacheString (&"MP_TACTICAL_NUKE");

  level._effect["nuke_player"] = loadfx ("explosions/player_death_nuke");
  level._effect["nuke_flash"] = loadfx ("explosions/player_death_nuke_flash");
  level._effect["nuke_aftermath"] = loadfx ("dust/nuke_aftermath_mp");

  game["strings"]["nuclear_strike"] = &"MP_TACTICAL_NUKE";

  level.killstreakFuncs["nuke"] = ::tryUseNuke;

  setDvarIfUninitialized ("scr_nukeTimer", 10);
  setDvarIfUninitialized ("scr_nukeCancelMode", 0);

  level.nukeTimer = getDvarInt ("scr_nukeTimer");
  level.cancelMode = getDvarInt ("scr_nukeCancelMode");

  /#
  setDevDvarIfUninitialized ("scr_nukeDistance", 5000);
  setDevDvarIfUninitialized ("scr_nukeEndsGame", true);
  setDevDvarIfUninitialized ("scr_nukeDebugPosition", false);
  #/
}

// Call in the nuke, unless one is already coming. Return true if it was
// called. If allowCancel is false, then the caller's death doesn't cancel
// it.
//
tryUseNuke (lifeId, allowCancel)
{
  if (isDefined (level.nukeIncoming))
  {
    self iPrintLnBold (&"MP_NUKE_ALREADY_INBOUND");
    return false;
  }

  if (self isUsingRemote () && (!isDefined (level.gtnw) || !level.gtnw))
    return false;

  if (!isDefined (allowCancel))
    allowCancel = true;

  self thread doNuke (allowCancel);
  self notify ("used_nuke");

  return true;
}

// Run func after delay seconds, unless the nuke is cancelled first.
//
delaythread_nuke (delay, func)
{
  level endon ("nuke_cancelled");

  wait (delay);

  thread [[func]] ();
}

// Count the nuke down, with the match timer paused and the clients showing
// the countdown, and stage what happens when it goes off.
//
doNuke (allowCancel)
{
  level endon ("nuke_cancelled");

  level.nukeInfo = spawnStruct ();
  level.nukeInfo.player = self;
  level.nukeInfo.team = self.pers["team"];

  level.nukeIncoming = true;

  maps\mp\gametypes\_gamelogic::pauseTimer ();
  level.timeLimitOverride = true;
  setGameEndTime (int (gettime () + (level.nukeTimer * 1000)));
  setDvar ("ui_bomb_timer", 4); // The nuke's timer, without the bomb icon.

  if (level.teambased)
  {
    thread teamPlayerCardSplash ("used_nuke", self, self.team);
  }
  else
  {
    if (!level.hardcoreMode)
      self iprintlnbold (&"MP_FRIENDLY_TACTICAL_NUKE");
  }

  level thread delaythread_nuke ((level.nukeTimer - 3.3), ::nukeSoundIncoming);
  level thread delaythread_nuke (level.nukeTimer, ::nukeSoundExplosion);
  level thread delaythread_nuke (level.nukeTimer, ::nukeSlowMo);
  level thread delaythread_nuke (level.nukeTimer, ::nukeEffects);
  level thread delaythread_nuke ((level.nukeTimer + 0.25), ::nukeVision);
  level thread delaythread_nuke ((level.nukeTimer + 1.5), ::nukeDeath);
  level thread delaythread_nuke ((level.nukeTimer + 1.5), ::nukeEarthquake);
  level thread nukeAftermathEffect ();

  if (level.cancelMode && allowCancel)
    level thread cancelNukeOnDeath (self);

  // Tick every second until it goes off.
  //
  // Note that a cancelled nuke ends this function mid-loop (see the endon
  // above), so the clock has to clean up after itself.
  //
  clockObject = spawn ("script_origin", (0, 0, 0));
  clockObject hide ();
  clockObject thread deleteOnNukeCancel ();

  while (!isDefined (level.nukeDetonated))
  {
    clockObject playSound ("ui_mp_nukebomb_timer");
    wait (1.0);
  }
}

// Delete this entity once the nuke is cancelled.
//
deleteOnNukeCancel ()
{
  level waittill ("nuke_cancelled");
  self delete ();
}

// Cancel the nuke if the caller dies or leaves before it goes off.
//
cancelNukeOnDeath (player)
{
  player waittill_any ("death", "disconnect");

  if (isDefined (player) && level.cancelMode == 2)
    player thread maps\mp\killstreaks\_emp::EMP_Use (0, 0);

  maps\mp\gametypes\_gamelogic::resumeTimer ();
  level.timeLimitOverride = false;

  setDvar ("ui_bomb_timer", 0);

  level notify ("nuke_cancelled");
}

nukeSoundIncoming ()
{
  level endon ("nuke_cancelled");

  foreach (player in level.players)
    player playlocalsound ("nuke_incoming");
}

nukeSoundExplosion ()
{
  level endon ("nuke_cancelled");

  foreach (player in level.players)
  {
    player playlocalsound ("nuke_explosion");
    player playlocalsound ("nuke_wave");
  }
}

// Detonate: destroy the killstreak vehicles and show each player the
// flash, 5000 units in front of them, so that everyone sees it wherever
// they look from.
//
nukeEffects ()
{
  level endon ("nuke_cancelled");

  setDvar ("ui_bomb_timer", 0);
  setGameEndTime (0);

  level.nukeDetonated = true;
  level maps\mp\killstreaks\_emp::destroyActiveVehicles (level.nukeInfo.player);

  foreach (player in level.players)
  {
    playerForward = anglestoforward (player.angles);
    playerForward = (playerForward[0], playerForward[1], 0);
    playerForward = VectorNormalize (playerForward);

    nukeDistance = 5000;
    /# nukeDistance = getDvarInt ("scr_nukeDistance"); #/

    nukeEnt = Spawn ("script_model", player.origin + Vector_Multiply (playerForward, nukeDistance));
    nukeEnt setModel ("tag_origin");
    nukeEnt.angles = (0, (player.angles[1] + 180), 90);

    /#
    if (getDvarInt ("scr_nukeDebugPosition"))
    {
      lineTop = (nukeEnt.origin[0], nukeEnt.origin[1], (nukeEnt.origin[2] + 500));
      thread draw_line_for_time (nukeEnt.origin, lineTop, 1, 0, 0, 10);
    }
    #/

    nukeEnt thread nukeEffect (player);
    player.nuked = true;
  }
}

nukeEffect (player)
{
  level endon ("nuke_cancelled");

  player endon ("disconnect");

  waitframe ();
  PlayFXOnTagForClients (level._effect["nuke_flash"], self, "tag_origin", player);
}

// Show the dust of the aftermath over the intermission view.
//
nukeAftermathEffect ()
{
  level endon ("nuke_cancelled");

  level waittill ("spawning_intermission");

  afermathEnt = getEntArray ("mp_global_intermission", "classname");
  afermathEnt = afermathEnt[0];
  up = anglestoup (afermathEnt.angles);
  right = anglestoright (afermathEnt.angles);

  PlayFX (level._effect["nuke_aftermath"], afermathEnt.origin, up, right);
}

nukeSlowMo ()
{
  level endon ("nuke_cancelled");

  setSlowMotion (1.0, 0.25, 0.5);
  level waittill ("nuke_death");
  setSlowMotion (0.25, 1, 2.0);
}

nukeVision ()
{
  level endon ("nuke_cancelled");

  level.nukeVisionInProgress = true;
  visionSetNaked ("mpnuke", 3);

  level waittill ("nuke_death");

  visionSetNaked ("mpnuke_aftermath", 5);
  wait 5;
  level.nukeVisionInProgress = undefined;
}

// Kill every living player, credited to the caller, and end the match won
// by the caller's team, or the caller in free-for-all.
//
nukeDeath ()
{
  level endon ("nuke_cancelled");

  level notify ("nuke_death");

  maps\mp\gametypes\_hostmigration::waitTillHostMigrationDone ();

  AmbientStop (1);

  foreach (player in level.players)
  {
    if (isAlive (player))
      player thread maps\mp\gametypes\_damage::finishPlayerDamageWrapper (level.nukeInfo.player, level.nukeInfo.player, 999999, 0, "MOD_EXPLOSIVE", "nuke_mp", player.origin, player.origin, "none", 0, 0);
  }

  level.postRoundTime = 10;

  nukeEndsGame = true; // @@ Unused.

  if (level.teamBased)
    thread maps\mp\gametypes\_gamelogic::endGame (level.nukeInfo.team, game["strings"]["nuclear_strike"], true);
  else
  {
    if (isDefined (level.nukeInfo.player))
      thread maps\mp\gametypes\_gamelogic::endGame (level.nukeInfo.player, game["strings"]["nuclear_strike"], true);
    else
      thread maps\mp\gametypes\_gamelogic::endGame (level.nukeInfo, game["strings"]["nuclear_strike"], true);
  }
}

// @@ Shakes nothing, for want of a position to shake from.
//
nukeEarthquake ()
{
  level endon ("nuke_cancelled");

  level waittill ("nuke_death");
}

// @@ Unused, as are the location selection functions below: the nuke has
// no target to select.
//
waitForNukeCancel ()
{
  self waittill ("cancel_location");
  self setblurforplayer (0, 0.3);
}

endSelectionOn (waitfor)
{
  self endon ("stop_location_selection");
  self waittill (waitfor);
  self thread stopNukeLocationSelection ((waitfor == "disconnect"));
}

endSelectionOnGameEnd ()
{
  self endon ("stop_location_selection");
  level waittill ("game_ended");
  self thread stopNukeLocationSelection (false);
}

stopNukeLocationSelection (disconnected)
{
  if (!disconnected)
  {
    self setblurforplayer (0, 0.3);
    self endLocationSelection ();
    self.selectingLocation = undefined;
  }
  self notify ("stop_location_selection");
}
