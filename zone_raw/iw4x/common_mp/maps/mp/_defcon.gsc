#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

ICONSIZE = 20;

// Defcon mode counts the match down from defcon 4 to 1 as players reach
// kill streaks, scaling objective points on the way. The level is kept in
// game[], so it carries over from round to round.
//
// Note that nothing sets level.defconMode, so currently the mode stays
// off.
//
init ()
{
  if (!isDefined (level.defconMode) || level.defconMode == false)
    return;

  if (!isDefined (game["defcon"]))
    game["defcon"] = 4;

  makeDvarServerInfo ("scr_defcon", game["defcon"]);

  /# setDevDvarIfUninitialized ("scr_defconStreak", 10); #/

  // Kill streak adjustment and objective point multiplier per level.
  //
  // @@ Nothing reads defconStreakAdd.
  //
  level.defconStreakAdd[5] = 0;
  level.defconStreakAdd[4] = 0;
  level.defconStreakAdd[3] = -1;
  level.defconStreakAdd[2] = -1;
  level.defconStreakAdd[1] = -1;

  level.defconPointMod[5] = 1;
  level.defconPointMod[4] = 1;
  level.defconPointMod[3] = 1;
  level.defconPointMod[2] = 1;
  level.defconPointMod[1] = 2;

  updateDefcon (game["defcon"]);
  thread defconKillstreakThread ();
}

// Forward every kill streak of streakCount kills as a defcon_killstreak
// notification.
//
defconKillstreakWait (streakCount)
{
  for (;;)
  {
    level waittill ("player_got_killstreak_" + streakCount, player);
    level notify ("defcon_killstreak", streakCount, player);
  }
}

// Lower the level each time a player reaches a multiple of the required
// streak (10 kills, up to 30), and warn everyone two and one kills before.
//
defconKillstreakThread ()
{
  level endon ("game_ended");

  requiredKillCount = 10;

  /#
  requiredKillCount = getDvarInt ("scr_defconStreak");
  #/

  // Watch each of the three multiples together with the two streaks that
  // precede it.
  //
  level thread defconKillstreakWait (requiredKillCount);
  level thread defconKillstreakWait (requiredKillCount - 1);
  level thread defconKillstreakWait (requiredKillCount - 2);

  level thread defconKillstreakWait ((requiredKillCount * 2));
  level thread defconKillstreakWait ((requiredKillCount * 2) - 1);
  level thread defconKillstreakWait ((requiredKillCount * 2) - 2);

  level thread defconKillstreakWait ((requiredKillCount * 3));
  level thread defconKillstreakWait ((requiredKillCount * 3) - 1);
  level thread defconKillstreakWait ((requiredKillCount * 3) - 2);

  for (;;)
  {
    level waittill ("defcon_killstreak", streakCount, changingPlayer);

    if (game["defcon"] <= 1)
      continue; // Already at the lowest level.

    if ((streakCount % requiredKillCount) == requiredKillCount - 2)
    {
      foreach (player in level.players)
      {
        if (!isAlive (player))
          continue;

        player thread maps\mp\gametypes\_hud_message::playerCardSplashNotify ("two_from_defcon", changingPlayer);
      }
    }
    else if ((streakCount % requiredKillCount) == requiredKillCount - 1)
    {
      foreach (player in level.players)
      {
        if (!isAlive (player))
          continue;

        player thread maps\mp\gametypes\_hud_message::playerCardSplashNotify ("one_from_defcon", changingPlayer);
      }
    }
    else
    {
      updateDefcon (game["defcon"] - 1, changingPlayer, streakCount);
    }
  }
}

// Set the level to newDefcon and announce the change. If changingPlayer is
// specified, then it is the player whose kill streak of streakCount caused
// the change, and the announcement credits them.
//
updateDefcon (newDefcon, changingPlayer, streakCount)
{
  newDefcon = int (newDefcon);
  oldDefcon = game["defcon"];
  game["defcon"] = newDefcon;

  level.objectivePointsMod = level.defconPointMod[newDefcon];

  setDvar ("scr_defcon", game["defcon"]);

  if (isDefined (changingPlayer))
    changingPlayer notify ("changed_defcon");

  // There is nothing to announce when we set the initial level (see init()).
  //
  if (newDefcon == oldDefcon)
    return;

  // Reaching defcon 3 rewards the player with an emergency airdrop.
  //
  if (game["defcon"] == 3 && isDefined (changingPlayer))
  {
    changingPlayer maps\mp\killstreaks\_killstreaks::giveKillstreak ("airdrop_mega");
    changingPlayer thread maps\mp\gametypes\_hud_message::splashNotify ("caused_defcon", streakCount);
  }

  foreach (player in level.players)
  {
    if (isAlive (player))
    {
      player thread maps\mp\gametypes\_hud_message::defconSplashNotify (game["defcon"], newDefcon < oldDefcon);
      if (isDefined (changingPlayer))
        player thread maps\mp\gametypes\_hud_message::playerCardSplashNotify ("changed_defcon", changingPlayer);
    }
  }
}