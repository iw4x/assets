// Friend icons are the team icons drawn above the heads of teammates. They
// are off unless scr_drawfriend turns them on, which we check every 5
// seconds for the rest of the match.
//
init ()
{
  level.drawfriend = 0;

  game["headicon_allies"] = maps\mp\gametypes\_teams::getTeamHeadIcon ("allies");
  game["headicon_axis"] = maps\mp\gametypes\_teams::getTeamHeadIcon ("axis");

  precacheHeadIcon (game["headicon_allies"]);
  precacheHeadIcon (game["headicon_axis"]);

  precacheShader ("waypoint_revive");

  level thread onPlayerConnect ();

  for (;;)
  {
    updateFriendIconSettings ();
    wait 5;
  }
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player thread onPlayerSpawned ();
    player thread onPlayerKilled ();
  }
}

onPlayerSpawned ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("spawned_player");

    self thread showFriendIcon ();
  }
}

onPlayerKilled ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("killed_player");
    self.headicon = "";
  }
}

// Show the player's team icon to their team, if friend icons are on.
//
showFriendIcon ()
{
  if (level.drawfriend)
  {
    if (self.pers["team"] == "allies")
    {
      self.headicon = game["headicon_allies"];
      self.headiconteam = "allies";
    }
    else
    {
      self.headicon = game["headicon_axis"];
      self.headiconteam = "axis";
    }
  }
}

updateFriendIconSettings ()
{
  drawfriend = maps\mp\_utility::getIntProperty ("scr_drawfriend", level.drawfriend);
  if (level.drawfriend != drawfriend)
  {
    level.drawfriend = drawfriend;
    updateFriendIcons ();
  }
}

// Show or hide the icons of the players in the game, following
// level.drawfriend.
//
// @@ The hiding branch runs its own loop over the same players and i,
// which is redundant and ends the outer loop when it finishes.
//
updateFriendIcons ()
{
  players = level.players;
  for (i = 0; i < players.size; i++)
  {
    player = players[i];

    if (isDefined (player.pers["team"]) && player.pers["team"] != "spectator" && player.sessionstate == "playing")
    {
      if (level.drawfriend)
      {
        if (player.pers["team"] == "allies")
        {
          player.headicon = game["headicon_allies"];
          player.headiconteam = "allies";
        }
        else
        {
          player.headicon = game["headicon_axis"];
          player.headiconteam = "axis";
        }
      }
      else
      {
        players = level.players;
        for (i = 0; i < players.size; i++)
        {
          player = players[i];

          if (isDefined (player.pers["team"]) && player.pers["team"] != "spectator" && player.sessionstate == "playing")
            player.headicon = "";
        }
      }
    }
  }
}
