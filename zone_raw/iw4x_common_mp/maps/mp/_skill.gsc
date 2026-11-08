#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include common_scripts\utility;

// Skill rating. The kill rating update is all there is: the trackers below
// were meant to tag the likely targets of a player's shots and never got
// past the waiting.
//
init ()
{
  level thread onPlayerConnect ();
  level thread onPlayerDisconnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player.connectTime = getTime ();
    player.targets = [];

    player thread onWeaponFired ();
    player thread onDeath ();
  }
}

onPlayerDisconnect ()
{
  for (;;)
  {
    level waittill ("disconnected", player);

    player.targets = [];
  }
}

// @@ Waits for shots and does nothing. Note also that the player never
// notifies "disconnected", so this runs until the game ends.
//
onWeaponFired ()
{
  level endon ("game_ended");
  self endon ("disconnected");

  for (;;)
  {
    self waittill ("weapon_fired");
  }
}

// @@ As above, for deaths.
//
onDeath ()
{
  level endon ("game_ended");
  self endon ("disconnected");

  for (;;)
  {
    self waittill ("death");
  }
}

// Update the skill ratings of both players for the kill. Every game type
// is rated as team deathmatch.
//
processKill (attacker, defender)
{
  updateSkill (attacker, defender, "tdm", 1.0);
}