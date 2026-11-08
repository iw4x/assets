#include maps\mp\_utility;
#include common_scripts\utility;

// Host migration moves the match to a new host when the old one leaves.
// While it is in progress (level.hostMigrationTimer is set), the match
// timer is paused and the living players are frozen.
//

// Pause the match until the players are back on the new host. Called by
// the engine when the migration starts. Once the match has ended there is
// nothing to pause.
//
Callback_HostMigration ()
{
  level.hostMigrationReturnedPlayerCount = 0;

  if (level.gameEnded)
  {
    println ("Migration starting at time " + gettime () + ", but game has ended, so no countdown.");
    return;
  }

  println ("Migration starting at time " + gettime ());

  level.hostMigrationTimer = true;

  level notify ("host_migration_begin");
  maps\mp\gametypes\_gamelogic::UpdateTimerPausedness ();

  foreach (player in level.players)
  {
    player thread hostMigrationTimerThink ();
  }

  // A migration that starts while we wait takes over from here.
  //
  level endon ("host_migration_begin");
  hostMigrationWait ();

  level.hostMigrationTimer = undefined;
  println ("Migration finished at time " + gettime ());

  level notify ("host_migration_end");
  maps\mp\gametypes\_gamelogic::UpdateTimerPausedness ();
}

// Wait for the players to reconnect, then count down to resuming.
//
// The 20 second countdown is cut short after 15 seconds, or as soon as the
// engine reports enough players back, and the match resumes 5 seconds
// later.
//
hostMigrationWait ()
{
  level endon ("game_ended");
  level endon ("nuke_death");

  thread maps\mp\gametypes\_gamelogic::matchStartTimer ("waiting_for_players", 20.0);
  hostMigrationWaitForPlayers ();

  thread maps\mp\gametypes\_gamelogic::matchStartTimer ("match_resuming_in", 5.0);
  wait 5;
}

hostMigrationWaitForPlayers ()
{
  level endon ("hostmigration_enoughplayers");
  wait 15;
}

// Freeze the player once alive, until the migration ends. Note that we
// stop early if another migration starts.
//
hostMigrationTimerThink_Internal ()
{
  level endon ("host_migration_begin");
  level endon ("host_migration_end");

  self.hostMigrationControlsFrozen = false;

  while (!isReallyAlive (self))
  {
    self waittill ("spawned");
  }

  self.hostMigrationControlsFrozen = true;
  self freezeControlsWrapper (true);

  level waittill ("host_migration_end");
}

// Freeze the player for the migration, with the ping graph of the
// scoreboard turned off.
//
hostMigrationTimerThink ()
{
  self endon ("disconnect");

  self setClientDvar ("cg_scoreboardPingGraph", "0");

  hostMigrationTimerThink_Internal ();

  if (self.hostMigrationControlsFrozen)
    self freezeControlsWrapper (false);

  self setClientDvar ("cg_scoreboardPingGraph", "1");
}

// Wait for the migration in progress to end, if any, and return how long
// that took in milliseconds.
//
waitTillHostMigrationDone ()
{
  if (!isDefined (level.hostMigrationTimer))
    return 0;

  starttime = gettime ();
  level waittill ("host_migration_end");
  return gettime () - starttime;
}

// Wait duration seconds, or until a migration starts. Return right away if
// one is already in progress.
//
waitTillHostMigrationStarts (duration)
{
  if (isDefined (level.hostMigrationTimer))
    return;

  level endon ("host_migration_begin");
  wait duration;
}

// Wait duration seconds of match time, so the time spent in migrations
// doesn't count. Return the real time waited in milliseconds.
//
waitLongDurationWithHostMigrationPause (duration)
{
  if (duration == 0)
    return;
  assert (duration > 0);

  starttime = gettime ();

  endtime = gettime () + duration * 1000;

  while (gettime () < endtime)
  {
    waitTillHostMigrationStarts ((endtime - gettime ()) / 1000);

    if (isDefined (level.hostMigrationTimer))
    {
      timePassed = waitTillHostMigrationDone ();
      endtime += timePassed;
    }
  }

  assert (gettime () == endtime);
  waitTillHostMigrationDone ();

  return gettime () - starttime;
}

// As waitLongDurationWithHostMigrationPause(), but also push the end time
// that the clients count down to a second further for every second of
// migration.
//
waitLongDurationWithGameEndTimeUpdate (duration)
{
  if (duration == 0)
    return;
  assert (duration > 0);

  starttime = gettime ();

  endtime = gettime () + duration * 1000;

  while (gettime () < endtime)
  {
    waitTillHostMigrationStarts ((endtime - gettime ()) / 1000);

    while (isDefined (level.hostMigrationTimer))
    {
      endTime += 1000;
      setGameEndTime (int (endTime));
      wait 1;
    }
  }

  assert (gettime () == endtime);
  while (isDefined (level.hostMigrationTimer))
  {
    endTime += 1000;
    setGameEndTime (int (endTime));
    wait 1;
  }

  return gettime () - starttime;
}
