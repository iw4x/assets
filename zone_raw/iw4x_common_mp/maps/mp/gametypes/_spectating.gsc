// Who a spectator may watch, following the spectatetype tweakable. A game
// type can widen it per team through level.spectateOverride (see
// setSpectatePermissions()).
//
init ()
{
  level.spectateOverride["allies"] = spawnstruct ();
  level.spectateOverride["axis"] = spawnstruct ();

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player thread onJoinedTeam ();
    player thread onJoinedSpectators ();
    player thread onSpectatingClient ();
  }
}

onJoinedTeam ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("joined_team");
    self setSpectatePermissions ();
  }
}

onJoinedSpectators ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("joined_spectators");
    self setSpectatePermissions ();
  }
}

onSpectatingClient ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("spectating_cycle");

    // Show the card of the player we now watch. There is none if the cycle
    // failed.
    //
    spectatedPlayer = self GetSpectatingPlayer ();
    if (isDefined (spectatedPlayer))
    {
      self SetCardDisplaySlot (spectatedPlayer, 6);
    }
  }
}

updateSpectateSettings ()
{
  level endon ("game_ended");

  for (index = 0; index < level.players.size; index++)
    level.players[index] setSpectatePermissions ();
}

getOtherTeam (team)
{
  if (team == "axis")
    return "allies";
  else if (team == "allies")
    return "axis";
  else
    return "none";
}

// Set what the player may watch as a spectator. Once the match has ended
// for 2 seconds, only the intermission view remains.
//
setSpectatePermissions ()
{
  team = self.sessionteam;

  if (level.gameEnded && gettime () - level.gameEndTime >= 2000)
  {
    self allowSpectateTeam ("allies", false);
    self allowSpectateTeam ("axis", false);
    self allowSpectateTeam ("freelook", false);
    self allowSpectateTeam ("none", true);
    return;
  }

  spectateType = maps\mp\gametypes\_tweakables::getTweakableValue ("game", "spectatetype");

  switch (spectateType)
  {
    case 0: // Disabled.
      self allowSpectateTeam ("allies", false);
      self allowSpectateTeam ("axis", false);
      self allowSpectateTeam ("freelook", false);
      self allowSpectateTeam ("none", false);

      break;
    case 1: // Own team only (anyone in free-for-all), no free look.
      if (!level.teamBased)
      {
        self allowSpectateTeam ("allies", true);
        self allowSpectateTeam ("axis", true);
        self allowSpectateTeam ("none", true);
        self allowSpectateTeam ("freelook", false);
      }
      else if (isDefined (team) && (team == "allies" || team == "axis"))
      {
        self allowSpectateTeam (team, true);
        self allowSpectateTeam (getOtherTeam (team), false);
        self allowSpectateTeam ("freelook", false);
        self allowSpectateTeam ("none", false);
      }
      else
      {
        self allowSpectateTeam ("allies", false);
        self allowSpectateTeam ("axis", false);
        self allowSpectateTeam ("freelook", false);
        self allowSpectateTeam ("none", false);
      }
      break;
    case 2: // Anything.
      self allowSpectateTeam ("allies", true);
      self allowSpectateTeam ("axis", true);
      self allowSpectateTeam ("freelook", true);
      self allowSpectateTeam ("none", true);
      break;
  }

  if (isDefined (team) && (team == "axis" || team == "allies"))
  {
    if (isdefined (level.spectateOverride[team].allowFreeSpectate))
      self allowSpectateTeam ("freelook", true);

    if (isdefined (level.spectateOverride[team].allowEnemySpectate))
      self allowSpectateTeam (getOtherTeam (team), true);
  }
}
