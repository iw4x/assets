#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

// Battle chatter is the line a player says to their team when they reload,
// throw a grenade, and so on. To keep teammates from talking over each
// other, we keep a list of each team's speakers and stay quiet while one of
// them is in range (see isSpeakerInRange()).
//
init ()
{
  level.isTeamSpeaking["allies"] = false;
  level.isTeamSpeaking["axis"] = false;

  level.speakers["allies"] = [];
  level.speakers["axis"] = [];

  level.bcSounds = [];
  level.bcSounds["reload"] = "inform_reloading_generic";
  level.bcSounds["frag_out"] = "inform_attack_grenade";
  level.bcSounds["flash_out"] = "inform_attack_flashbang";
  level.bcSounds["smoke_out"] = "inform_attack_smoke";
  level.bcSounds["conc_out"] = "inform_attack_stun";
  level.bcSounds["c4_plant"] = "inform_attack_thwc4";
  level.bcSounds["claymore_plant"] = "inform_plant_claymore";
  level.bcSounds["kill"] = "inform_killfirm_infantry";
  level.bcSounds["casualty"] = "inform_casualty_generic";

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

onPlayerSpawned ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("spawned_player");

    // The trackers end on death, so we restart them on every spawn.
    //
    self thread claymoreTracking ();
    self thread reloadTracking ();
    self thread grenadeTracking ();
  }
}

claymoreTracking ()
{
  self endon ("death");
  self endon ("disconnect");

  while (1)
  {
    // Planting a claymore is firing it.
    //
    self waittill ("begin_firing");
    weaponName = self getCurrentWeapon ();
    if (weaponName == "claymore_mp")
      level thread sayLocalSound (self, "claymore_plant");
  }
}

reloadTracking ()
{
  self endon ("death");
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("reload_start");
    level thread sayLocalSound (self, "reload");
  }
}

grenadeTracking ()
{
  self endon ("death");
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("grenade_fire", grenade, weaponName);

    if (weaponName == "frag_grenade_mp")
      level thread sayLocalSound (self, "frag_out");
    else if (weaponName == "flash_grenade_mp")
      level thread sayLocalSound (self, "flash_out");
    else if (weaponName == "concussion_grenade_mp")
      level thread sayLocalSound (self, "conc_out");
    else if (weaponName == "smoke_grenade_mp")
      level thread sayLocalSound (self, "smoke_out");
    else if (weaponName == "c4_mp")
      level thread sayLocalSound (self, "c4_plant");
  }
}

sayLocalSoundDelayed (player, soundType, delay)
{
  player endon ("death");
  player endon ("disconnect");

  wait (delay);

  sayLocalSound (player, soundType);
}

// Say the soundType line to the player's team, unless a teammate in range
// is already speaking.
//
sayLocalSound (player, soundType)
{
  player endon ("death");
  player endon ("disconnect");

  if (isSpeakerInRange (player))
    return;

  if (player.team != "spectator")
  {
    prefix = maps\mp\gametypes\_teams::getTeamVoicePrefix (player.team) + "1_";
    soundAlias = prefix + level.bcSounds[soundType];
    player thread doSound (soundAlias);
  }
}

doSound (soundAlias)
{
  team = self.pers["team"];
  level addSpeaker (self, team);
  self playSoundToTeam (soundAlias, team, self);
  self thread timeHack (soundAlias);
  self waittill_any (soundAlias, "death", "disconnect");
  level removeSpeaker (self, team);
}

// The engine doesn't notify the end of a sound played with
// playSoundToTeam(), so we notify it ourselves after 2 seconds. Otherwise
// the speaker would stay on the list for good.
//
timeHack (soundAlias)
{
  self endon ("death");
  self endon ("disconnect");

  wait (2.0);
  self notify (soundAlias);
}

// Return true if a teammate within 1000 units is speaking. Note that a
// player who is speaking is in range of themselves.
//
isSpeakerInRange (player)
{
  player endon ("death");
  player endon ("disconnect");

  distSq = 1000 * 1000;

  // The player may have switched to spectator since (say, after throwing a
  // grenade), in which case they have no team to speak to.
  //
  if (isdefined (player) && isdefined (player.pers["team"]) && player.pers["team"] != "spectator")
  {
    for (index = 0; index < level.speakers[player.pers["team"]].size; index++)
    {
      teammate = level.speakers[player.pers["team"]][index];
      if (teammate == player)
        return true;

      if (distancesquared (teammate.origin, player.origin) < distSq)
        return true;
    }
  }

  return false;
}

addSpeaker (player, team)
{
  level.speakers[team][level.speakers[team].size] = player;
}

// @@ Copying the list on every removal is wasteful. We could track speaker
// ids and swap array slots.
//
removeSpeaker (player, team)
{
  newSpeakers = [];
  for (index = 0; index < level.speakers[team].size; index++)
  {
    if (level.speakers[team][index] == player)
      continue;

    newSpeakers[newSpeakers.size] = level.speakers[team][index];
  }

  level.speakers[team] = newSpeakers;
}
