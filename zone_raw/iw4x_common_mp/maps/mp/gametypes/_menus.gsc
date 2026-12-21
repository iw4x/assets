#include maps\mp\_utility;

// The team and class menus, and the menu responses that drive team and
// class changes.
//
// Each side has two menus: menu_class_<team> is the side's main menu, from
// which the player changes their team or class or leaves, and
// menu_changeclass_<team> is where they pick the class to play.
//
init ()
{
  if (!isDefined (game["gamestarted"]))
  {
    game["menu_team"] = "team_marinesopfor";
    game["menu_class_allies"] = "class_marines";
    game["menu_changeclass_allies"] = "changeclass_marines";
    game["menu_initteam_allies"] = "initteam_marines";
    game["menu_class_axis"] = "class_opfor";
    game["menu_changeclass_axis"] = "changeclass_opfor";
    game["menu_initteam_axis"] = "initteam_opfor";
    game["menu_class"] = "class";
    game["menu_changeclass"] = "changeclass";
    game["menu_onemanarmy"] = "onemanarmy";

    game["menu_muteplayer"] = "muteplayer";
    precacheMenu (game["menu_muteplayer"]);

    precacheMenu ("scoreboard");
    precacheMenu (game["menu_team"]);
    precacheMenu (game["menu_class_allies"]);
    precacheMenu (game["menu_changeclass_allies"]);
    precacheMenu (game["menu_initteam_allies"]);
    precacheMenu (game["menu_class_axis"]);
    precacheMenu (game["menu_changeclass_axis"]);
    precacheMenu (game["menu_class"]);
    precacheMenu (game["menu_changeclass"]);
    precacheMenu (game["menu_initteam_axis"]);
    precacheMenu (game["menu_onemanarmy"]);

    precacheString (&"MP_HOST_ENDED_GAME");
    precacheString (&"MP_HOST_ENDGAME_RESPONSE");
  }

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player thread onMenuResponse ();
  }
}

// Return true if menu is one that "back" leaves for the side's main menu.
//
isOptionsMenu (menu)
{
  if (menu == game["menu_changeclass"])
    return true;

  if (menu == game["menu_team"])
    return true;

  if (isSubStr (menu, "pc_options"))
    return true;

  return false;
}

// Act on the player's menu responses for as long as they are connected.
//
onMenuResponse ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("menuresponse", menu, response);

    if (response == "back")
    {
      self closepopupMenu ();
      self closeInGameMenu ();

      if (isOptionsMenu (menu))
      {
        if (self.pers["team"] == "allies")
          self openpopupMenu (game["menu_class_allies"]);
        if (self.pers["team"] == "axis")
          self openpopupMenu (game["menu_class_axis"]);
      }
      continue;
    }

    if (response == "changeteam")
    {
      self closepopupMenu ();
      self closeInGameMenu ();
      self openpopupMenu (game["menu_team"]);
    }

    if (response == "changeclass_marines")
    {
      self closepopupMenu ();
      self closeInGameMenu ();
      self openpopupMenu (game["menu_changeclass_allies"]);
      continue;
    }

    if (response == "changeclass_opfor")
    {
      self closepopupMenu ();
      self closeInGameMenu ();
      self openpopupMenu (game["menu_changeclass_axis"]);
      continue;
    }

    if (response == "changeclass_marines_splitscreen")
      self openpopupMenu ("changeclass_marines_splitscreen");

    if (response == "changeclass_opfor_splitscreen")
      self openpopupMenu ("changeclass_opfor_splitscreen");

    // @@ Does nothing.
    //
    if (response == "endgame")
    {
      continue;
    }

    // The host ends the round from the main menu. Once the match has ended
    // there is nothing to end, so we tell them.
    //
    if (response == "endround")
    {
      if (!level.gameEnded)
      {
        level thread maps\mp\gametypes\_gamelogic::forceEnd ();
      }
      else
      {
        self closepopupMenu ();
        self closeInGameMenu ();
        self iprintln (&"MP_HOST_ENDGAME_RESPONSE");
      }
      continue;
    }

    if (menu == game["menu_team"])
    {
      switch (response)
      {
        case "allies":
          self [[level.allies]] ();
          break;

        case "axis":
          self [[level.axis]] ();
          break;

        case "autoassign":
          self [[level.autoassign]] ();
          break;

        case "spectator":
          // The menu only disables the choice by the client's own copy of
          // the spectatetype dvar and by the team in its last snapshot, so
          // it can still be sent with spectating disabled (for example,
          // right after connecting). Ignore it then and leave the menu
          // open.
          //
          if (maps\mp\gametypes\_tweakables::getTweakableValue ("game", "spectatetype") == 0)
            break;

          self [[level.spectator]] ();
          break;
      }
    }
    else if (menu == game["menu_changeclass"] ||
             (isDefined (game["menu_changeclass_defaults_splitscreen"]) && menu == game["menu_changeclass_defaults_splitscreen"]) ||
             (isDefined (game["menu_changeclass_custom_splitscreen"]) && menu == game["menu_changeclass_custom_splitscreen"]))
    {
      // What remains of these menus' responses picks a class.
      //
      self closepopupMenu ();
      self closeInGameMenu ();

      self.selectedClass = true;
      self [[level.class]] (response);
    }
    else
    {
      if (menu == game["menu_quickcommands"])
        maps\mp\gametypes\_quickmessages::quickcommands (response);
      else if (menu == game["menu_quickstatements"])
        maps\mp\gametypes\_quickmessages::quickstatements (response);
      else if (menu == game["menu_quickresponses"])
        maps\mp\gametypes\_quickmessages::quickresponses (response);
    }
  }
}

// Return the team to put the player on. A player who has a team but hasn't
// played yet keeps it. Otherwise, the team with fewer players, or on a tie
// the one with the lower score, or else either at random.
//
getTeamAssignment ()
{
  teams[0] = "allies";
  teams[1] = "axis";

  if (!level.teamBased)
    return teams[randomInt (2)];

  if (self.sessionteam != "none" && self.sessionteam != "spectator" && self.sessionstate != "playing" && self.sessionstate != "dead")
  {
    assignment = self.sessionteam;
  }
  else
  {
    playerCounts = self maps\mp\gametypes\_teams::CountPlayers ();

    if (playerCounts["allies"] == playerCounts["axis"])
    {
      if (getTeamScore ("allies") == getTeamScore ("axis"))
        assignment = teams[randomInt (2)];
      else if (getTeamScore ("allies") < getTeamScore ("axis"))
        assignment = "allies";
      else
        assignment = "axis";
    }
    else if (playerCounts["allies"] < playerCounts["axis"])
    {
      assignment = "allies";
    }
    else
    {
      assignment = "axis";
    }
  }

  return assignment;
}

// Put the player on the assigned team and open the class choice. A player
// who has to switch teams dies on the way, without the death counting.
//
menuAutoAssign ()
{
  self closeMenus ();

  assignment = getTeamAssignment ();

  if (isDefined (self.pers["team"]) && (self.sessionstate == "playing" || self.sessionstate == "dead"))
  {
    if (assignment == self.pers["team"])
    {
      self beginClassChoice ();
      return;
    }
    else
    {
      self.switching_teams = true;
      self.joining_team = assignment;
      self.leaving_team = self.pers["team"];
      self suicide ();
    }
  }

  self addToTeam (assignment);
  self.pers["class"] = undefined;
  self.class = undefined;

  if (!isAlive (self))
    self.statusicon = "hud_status_dead";

  self notify ("end_respawn");

  self beginClassChoice ();
}

// Open the class choice of the player's side.
//
beginClassChoice (forceNewChoice)
{
  assert (self.pers["team"] == "axis" || self.pers["team"] == "allies");

  team = self.pers["team"];

  self openpopupMenu (game["menu_changeclass_" + team]);

  if (!isAlive (self))
    self thread maps\mp\gametypes\_playerlogic::predictAboutToSpawnPlayerOverTime (0.1);
}

beginTeamChoice ()
{
  self openpopupMenu (game["menu_team"]);
}

showMainMenuForTeam ()
{
  assert (self.pers["team"] == "axis" || self.pers["team"] == "allies");

  team = self.pers["team"];

  self openpopupMenu (game["menu_class_" + team]);
}

// Move the player to the allies, if the team balance allows, and open the
// class choice.
//
menuAllies ()
{
  self closeMenus ();

  if (self.pers["team"] != "allies")
  {
    if (level.teamBased && !maps\mp\gametypes\_teams::getJoinTeamPermissions ("allies"))
    {
      self openpopupMenu (game["menu_team"]);
      return;
    }

    // A player who switches during the grace period, without having
    // fought, may spawn again.
    //
    if (level.inGracePeriod && !self.hasDoneCombat)
      self.hasSpawned = false;

    if (self.sessionstate == "playing")
    {
      self.switching_teams = true;
      self.joining_team = "allies";
      self.leaving_team = self.pers["team"];
      self suicide ();
    }

    self addToTeam ("allies");
    self.pers["class"] = undefined;
    self.class = undefined;

    self notify ("end_respawn");
  }

  self beginClassChoice ();
}

// As above, for the axis.
//
menuAxis ()
{
  self closeMenus ();

  if (self.pers["team"] != "axis")
  {
    if (level.teamBased && !maps\mp\gametypes\_teams::getJoinTeamPermissions ("axis"))
    {
      self openpopupMenu (game["menu_team"]);
      return;
    }

    if (level.inGracePeriod && !self.hasDoneCombat)
      self.hasSpawned = false;

    if (self.sessionstate == "playing")
    {
      self.switching_teams = true;
      self.joining_team = "axis";
      self.leaving_team = self.pers["team"];
      self suicide ();
    }

    self addToTeam ("axis");
    self.pers["class"] = undefined;
    self.class = undefined;

    self notify ("end_respawn");
  }

  self beginClassChoice ();
}

menuSpectator ()
{
  self closeMenus ();

  if (isDefined (self.pers["team"]) && self.pers["team"] == "spectator")
    return;

  if (isAlive (self))
  {
    assert (isDefined (self.pers["team"]));
    self.switching_teams = true;
    self.joining_team = "spectator";
    self.leaving_team = self.pers["team"];
    self suicide ();
  }

  self addToTeam ("spectator");
  self.pers["class"] = undefined;
  self.class = undefined;

  self thread maps\mp\gametypes\_playerlogic::spawnSpectator ();
}

// Switch the player to the class of the menu response. A living player
// gets it right away during the grace period, as long as they haven't
// fought, and on their next spawn otherwise. A player who isn't alive
// spawns with it.
//
menuClass (response)
{
  self closeMenus ();

  // Picking a newly unlocked default class clears its new mark.
  //
  if (response == "demolitions_mp,0" && self getPlayerData ("featureNew", "demolitions"))
  {
    self setPlayerData ("featureNew", "demolitions", false);
  }
  if (response == "sniper_mp,0" && self getPlayerData ("featureNew", "sniper"))
  {
    self setPlayerData ("featureNew", "sniper", false);
  }

  // @@ Should probably be an assert.
  //
  if (!isDefined (self.pers["team"]) || (self.pers["team"] != "allies" && self.pers["team"] != "axis"))
    return;

  class = self maps\mp\gametypes\_class::getClassChoice (response);
  primary = self maps\mp\gametypes\_class::getWeaponChoice (response);

  if (class == "restricted")
  {
    self beginClassChoice ();
    return;
  }

  if ((isDefined (self.pers["class"]) && self.pers["class"] == class) &&
      (isDefined (self.pers["primary"]) && self.pers["primary"] == primary))
    return;

  if (self.sessionstate == "playing")
  {
    self.pers["class"] = class;
    self.class = class;
    self.pers["primary"] = primary;

    if (game["state"] == "postgame")
      return;

    if (level.inGracePeriod && !self.hasDoneCombat)
    {
      self maps\mp\gametypes\_class::setClass (self.pers["class"]);
      self.tag_stowed_back = undefined;
      self.tag_stowed_hip = undefined;
      self maps\mp\gametypes\_class::giveLoadout (self.pers["team"], self.pers["class"]);
    }
    else
    {
      self iPrintLnBold (game["strings"]["change_class"]);
    }
  }
  else
  {
    self.pers["class"] = class;
    self.class = class;
    self.pers["primary"] = primary;

    if (game["state"] == "postgame")
      return;

    if (game["state"] == "playing" && !isInKillcam ())
      self thread maps\mp\gametypes\_playerlogic::spawnClient ();
  }

  self thread maps\mp\gametypes\_spectating::setSpectatePermissions ();
}

// Put the player on team, which is the only place that sets self.team, and
// let the handlers know. If firstConnect is true, then the player connected
// in this frame.
//
addToTeam (team, firstConnect)
{
  if (isDefined (self.team))
    self maps\mp\gametypes\_playerlogic::removeFromTeamCount ();

  self.pers["team"] = team;
  self.team = team;

  // The engine sets the session team of a matchmaking player itself.
  //
  if (!matchMakingGame () || isDefined (self.pers["isBot"]))
  {
    if (level.teamBased)
    {
      self.sessionteam = team;
    }
    else
    {
      if (team == "spectator")
        self.sessionteam = "spectator";
      else
        self.sessionteam = "none";
    }
  }

  if (game["state"] != "postgame")
    self maps\mp\gametypes\_playerlogic::addToTeamCount ();

  self updateObjectiveText ();

  // The handlers of joined_team and joined_spectators are started on
  // connect, which can be in this very frame. So we wait for the end of
  // the frame, to make sure they are listening.
  //
  if (isDefined (firstConnect) && firstConnect)
    waittillframeend;

  self updateMainMenu ();

  if (team == "spectator")
  {
    self notify ("joined_spectators");
    level notify ("joined_team");
  }
  else
  {
    self notify ("joined_team");
    level notify ("joined_team");
  }
}
