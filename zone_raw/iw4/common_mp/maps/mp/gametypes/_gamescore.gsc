#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;
#include common_scripts\utility;

// Player and team scores, and the placement of the players by score.
//
// The score lives in pers["score"], which carries over between rounds,
// and is mirrored to the score field that the scoreboard shows. Note that
// once a nuke is incoming nobody scores anymore: the match is decided.
//

// Return the player in first place, or undefined if there are no players.
//
getHighestScoringPlayer ()
{
  updatePlacement ();

  if (!level.placement["all"].size)
    return (undefined);
  else
    return (level.placement["all"][0]);
}

// Return every placed player except the one in first place.
//
getLosingPlayers ()
{
  updatePlacement ();

  players = level.placement["all"];
  losingPlayers = [];

  foreach (player in players)
  {
    if (player == level.placement["all"][0])
      continue;

    losingPlayers[losingPlayers.size] = player;
  }

  return losingPlayers;
}

// Award the player the score for event (see _rank::getScoreInfoValue()),
// with victim being the other player involved, if any.
//
givePlayerScore (event, player, victim)
{
  if (isDefined (level.nukeIncoming))
    return;

  score = player.pers["score"];
  onPlayerScore (event, player, victim);

  if (score == player.pers["score"])
    return;

  // A ranked player sees the experience popup instead.
  //
  if (!player rankingEnabled () && !level.hardcoreMode)
    player thread maps\mp\gametypes\_rank::scorePopup ((player.pers["score"] - score), false, (0.85, 0.85, 0.85), 0);

  player maps\mp\gametypes\_persistence::statAdd ("score", (player.pers["score"] - score));

  player.score = player.pers["score"];
  player maps\mp\gametypes\_persistence::statSetChild ("round", "score", player.score);

  if (!level.teambased)
    thread sendUpdatedDMScores ();

  player maps\mp\gametypes\_gamelogic::checkPlayerScoreLimitSoon ();
  scoreEndedMatch = player maps\mp\gametypes\_gamelogic::checkScoreLimit ();

  // Mark the kill that ended the match for the challenges (see
  // _missions.gsc).
  //
  if (scoreEndedMatch && event == "kill")
    player.finalKill = true;
}

// Add the score for event to the player's persistent score, scaled by the
// objective points modifier (see _defcon.gsc). This is the default for game
// types that don't score players differently.
//
onPlayerScore (event, player, victim)
{
  score = maps\mp\gametypes\_rank::getScoreInfoValue (event);

  assert (isDefined (score));

  player.pers["score"] += score * level.objectivePointsMod;
}

// Set the player's score and see if it reached the score limit.
//
// This is how the damage handlers take away points, for example, for a
// suicide or a team kill (see the *pointloss tweakables).
//
_setPlayerScore (player, score)
{
  if (score == player.pers["score"])
    return;

  player.pers["score"] = score;
  player.score = player.pers["score"];

  player thread maps\mp\gametypes\_gamelogic::checkScoreLimit ();
}

_getPlayerScore (player)
{
  return player.pers["score"];
}

// Award the team score for an objective, scaled by the objective points
// modifier, and announce a change in the lead.
//
giveTeamScoreForObjective (team, score)
{
  if (isDefined (level.nukeIncoming))
    return;

  score *= level.objectivePointsMod;

  teamScore = game["teamScores"][team];

  otherTeam = level.otherTeam[team];

  // Remember who led before this score, so that we can tell if the lead
  // changed hands.
  //
  if (game["teamScores"][team] > game["teamScores"][otherTeam])
    level.wasWinning = team;
  else if (game["teamScores"][otherTeam] > game["teamScores"][team])
    level.wasWinning = otherTeam;

  _setTeamScore (team, _getTeamScore (team) + score);

  isWinning = "none";
  if (game["teamScores"][team] > game["teamScores"][otherTeam])
    isWinning = team;
  else if (game["teamScores"][otherTeam] > game["teamScores"][team])
    isWinning = otherTeam;

  // Announce the new leader at most every 5 seconds, and never in a match
  // decided by the first score.
  //
  if (isWinning != "none" && isWinning != level.wasWinning && getTime () - level.lastStatusTime > 5000 && getScoreLimit () != 1)
  {
    level.lastStatusTime = getTime ();
    leaderDialog ("lead_taken", isWinning, "status");
    if (level.wasWinning != "none")
      leaderDialog ("lead_lost", level.wasWinning, "status");
  }

  if (isWinning != "none")
    level.wasWinning = isWinning;
}

// Return the team with the higher score, or "none" on a tie.
//
getWinningTeam ()
{
  if (game["teamScores"]["allies"] > game["teamScores"]["axis"])
    return ("allies");
  else if (game["teamScores"]["allies"] < game["teamScores"]["axis"])
    return ("axis");

  return ("none");
}

// Set the team's score and check the score limit. In overtime the first
// score ends the round.
//
_setTeamScore (team, teamScore)
{
  if (teamScore == game["teamScores"][team])
    return;

  if (isDefined (level.nukeIncoming))
    return;

  game["teamScores"][team] = teamScore;

  updateTeamScore (team);

  if (game["status"] == "overtime")
    thread maps\mp\gametypes\_gamelogic::onScoreLimit ();
  else
  {
    thread maps\mp\gametypes\_gamelogic::checkTeamScoreLimitSoon (team);
    thread maps\mp\gametypes\_gamelogic::checkScoreLimit ();
  }
}

// Update the team score that the HUD shows. In a round based objective
// game type that is the number of rounds won.
//
updateTeamScore (team)
{
  assert (level.teamBased);

  teamScore = 0;
  if (!isRoundBased () || !isObjectiveBased ())
    teamScore = _getTeamScore (team);
  else
    teamScore = game["roundsWon"][team];

  setTeamScore (team, teamScore);
}

_getTeamScore (team)
{
  return game["teamScores"][team];
}

// Send every player the updated scores.
//
// The update waits a frame and starts over on each new call, so that the
// scores changed in the same frame go out together.
//
sendUpdatedTeamScores ()
{
  level notify ("updating_scores");
  level endon ("updating_scores");
  wait .05;

  WaitTillSlowProcessAllowed ();

  foreach (player in level.players)
    player updateScores ();
}

// Send every player the updated free-for-all scores. As above, the scores
// changed in the same frame go out together.
//
sendUpdatedDMScores ()
{
  level notify ("updating_dm_scores");
  level endon ("updating_dm_scores");
  wait .05;

  WaitTillSlowProcessAllowed ();

  for (i = 0; i < level.players.size; i++)
  {
    level.players[i] updateDMScores ();
    level.players[i].updatedDMScores = true;
  }
}

// Remove the disconnecting player from the placement, shifting the players
// below up by one. In free-for-all the others are told to update their
// outcome, since their place may have changed.
//
removeDisconnectedPlayerFromPlacement ()
{
  offset = 0;
  numPlayers = level.placement["all"].size;
  found = false;
  for (i = 0; i < numPlayers; i++)
  {
    if (level.placement["all"][i] == self)
      found = true;

    if (found)
      level.placement["all"][i] = level.placement["all"][i + 1];
  }
  if (!found)
    return;

  level.placement["all"][numPlayers - 1] = undefined;
  assert (level.placement["all"].size == numPlayers - 1);

  if (level.teamBased)
  {
    updateTeamPlacement ();
    return;
  }

  numPlayers = level.placement["all"].size;
  for (i = 0; i < numPlayers; i++)
  {
    player = level.placement["all"][i];
    player notify ("update_outcome");
  }
}

// Sort the players on a team into level.placement["all"], best first (see
// getBetterPlayer()), and split it by team in team games. Spectators and
// players who connected after the match ended have no place.
//
updatePlacement ()
{
  prof_begin ("updatePlacement");

  placementAll = [];
  foreach (player in level.players)
  {
    if (isDefined (player.connectedPostGame) || (player.pers["team"] != "allies" && player.pers["team"] != "axis"))
      continue;

    placementAll[placementAll.size] = player;
  }

  for (i = 1; i < placementAll.size; i++)
  {
    player = placementAll[i];
    playerScore = player.score;
    for (j = i - 1; j >= 0 && getBetterPlayer (player, placementAll[j]) == player; j--)
      placementAll[j + 1] = placementAll[j];
    placementAll[j + 1] = player;
  }

  level.placement["all"] = placementAll;

  if (level.teamBased)
    updateTeamPlacement ();

  prof_end ("updatePlacement");
}

// Return the better placed of the two players: the higher score wins, then
// the fewer deaths.
//
getBetterPlayer (playerA, playerB)
{
  if (playerA.score > playerB.score)
    return playerA;

  if (playerB.score > playerA.score)
    return playerB;

  if (playerA.deaths < playerB.deaths)
    return playerA;

  if (playerB.deaths < playerA.deaths)
    return playerB;

  // @@ A full tie is settled by a coin toss, so two equal players can trade
  // places from one update to the next.
  //
  if (cointoss ())
    return playerA;
  else
    return playerB;
}

updateTeamPlacement ()
{
  placement["allies"] = [];
  placement["axis"] = [];
  placement["spectator"] = [];

  assert (level.teamBased);

  placementAll = level.placement["all"];
  placementAllSize = placementAll.size;

  for (i = 0; i < placementAllSize; i++)
  {
    player = placementAll[i];
    team = player.pers["team"];

    placement[team][placement[team].size] = player;
  }

  level.placement["allies"] = placement["allies"];
  level.placement["axis"] = placement["axis"];
}

// Send each player the free-for-all scores for the first time.
//
// The first update for a player carries the whole scoreboard. So we send
// those here, one player every half a second, instead of all at once on the
// first kill of the match. Players who connect later are picked up on the
// next pass.
//
initialDMScoreUpdate ()
{
  wait .2;
  numSent = 0;
  while (1)
  {
    didAny = false;

    players = level.players;
    for (i = 0; i < players.size; i++)
    {
      player = players[i];

      if (!isdefined (player))
        continue;

      if (isdefined (player.updatedDMScores))
        continue;

      player.updatedDMScores = true;
      player updateDMScores ();

      didAny = true;
      wait .5;
    }

    if (!didAny)
      wait 3;
  }
}

// Credit the player with an assist on killedplayer. An assist on a teammate
// doesn't count.
//
processAssist (killedplayer)
{
  self endon ("disconnect");
  killedplayer endon ("disconnect");

  wait .05; // Leave the frame of the player killed callback.
  WaitTillSlowProcessAllowed ();

  if (self.pers["team"] != "axis" && self.pers["team"] != "allies")
    return;

  if (self.pers["team"] == killedplayer.pers["team"])
    return;

  self thread [[level.onXPEvent]] ("assist");
  self incPersStat ("assists", 1);
  self.assists = self getPersStat ("assists");
  self incPlayerStat ("assists", 1);

  givePlayerScore ("assist", self, killedplayer);
  self thread giveAdrenaline ("assist");

  self thread maps\mp\gametypes\_missions::playerAssist ();
}

// Credit the player with a riot shield assist on killedPlayer. This is an
// assist with twice the experience and its own splash.
//
processShieldAssist (killedPlayer)
{
  self endon ("disconnect");
  killedPlayer endon ("disconnect");

  wait .05; // Leave the frame of the player killed callback.
  WaitTillSlowProcessAllowed ();

  if (self.pers["team"] != "axis" && self.pers["team"] != "allies")
    return;

  if (self.pers["team"] == killedplayer.pers["team"])
    return;

  self thread [[level.onXPEvent]] ("assist");
  self thread [[level.onXPEvent]] ("assist");
  self incPersStat ("assists", 1);
  self.assists = self getPersStat ("assists");
  self incPlayerStat ("assists", 1);

  givePlayerScore ("assist", self, killedplayer);

  self thread maps\mp\gametypes\_hud_message::SplashNotifyDelayed ("shield_assist");

  self thread maps\mp\gametypes\_missions::playerAssist ();
}