#include maps\mp\_utility;

// Death icons mark where a teammate died. They only make sense in team
// games, so there is nothing to set up otherwise.
//
init ()
{
  if (!level.teambased)
    return;

  precacheShader ("headicon_dead");

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    // @@ Nothing reads this array: each player keeps a single icon in
    // lastDeathIcon (see addDeathIcon()).
    //
    player.selfDeathIcons = [];
  }
}

// @@ Empty and unused.
//
updateDeathIconsEnabled ()
{
}

// Show the team an icon above the body of their dying teammate for timeout
// seconds. Called on the dying player, with entity being the body.
//
// A player has at most one icon, so the icon from the previous death goes
// away. The icon is also never shown if the player respawns or disconnects
// before we get to it.
//
addDeathIcon (entity, dyingplayer, team, timeout)
{
  if (!level.teambased)
    return;

  // Take the position now: the body may move while we wait.
  //
  iconOrg = entity.origin;

  dyingplayer endon ("spawned_player");
  dyingplayer endon ("disconnect");

  // Many players can die in the same frame, so spread the work out.
  //
  wait .05;
  WaitTillSlowProcessAllowed ();

  assert (team == "allies" || team == "axis");

  // Respect the HUD setting and hardcore's minimal HUD.
  //
  if (getDvar ("ui_hud_showdeathicons") == "0")
    return;
  if (level.hardcoreMode)
    return;

  if (isdefined (self.lastDeathIcon))
    self.lastDeathIcon destroy ();

  newdeathicon = newTeamHudElem (team);
  newdeathicon.x = iconOrg[0];
  newdeathicon.y = iconOrg[1];
  newdeathicon.z = iconOrg[2] + 54; // Above the body.
  newdeathicon.alpha = .61;
  newdeathicon.archived = true;
  newdeathicon setShader ("headicon_dead", 7, 7);
  newdeathicon setwaypoint (true, false);

  self.lastDeathIcon = newdeathicon;

  newdeathicon thread destroySlowly (timeout);
}

// Fade the icon out over a second after timeout seconds and destroy it.
//
destroySlowly (timeout)
{
  self endon ("death");

  wait timeout;

  self fadeOverTime (1.0);
  self.alpha = 0;

  wait 1.0;
  self destroy ();
}
