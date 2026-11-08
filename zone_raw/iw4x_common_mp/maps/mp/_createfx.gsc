#include common_scripts\utility;
#include maps\mp\_utility;
#include common_scripts\_createFxMenu;
#include common_scripts\_createfx;
#include common_scripts\_fx;

// Run the map in createfx, the effects editor, instead of a match. The
// first player to connect becomes the editor, and anyone after is kicked.
//
createfx ()
{
  level.func_position_player = ::void;
  level.func_position_player_get = ::func_position_player_get;
  level.func_loopfxthread = ::loopfxthread;
  level.func_oneshotfxthread = ::oneshotfxthread;
  level.func_create_loopsound = ::create_loopsound;
  level.func_updatefx = ::restart_fx_looper;
  level.func_process_fx_rotater = ::process_fx_rotater;

  level.mp_createfx = true;

  // No match runs, so the multiplayer callbacks do nothing, except for
  // connect, which sets up the editor (see Callback_PlayerConnect()).
  //
  level.callbackStartGameType = ::void;
  level.callbackPlayerConnect = ::void;
  level.callbackPlayerDisconnect = ::void;
  level.callbackPlayerDamage = ::void;
  level.callbackPlayerKilled = ::void;
  level.callbackCodeEndGame = ::void;
  level.callbackPlayerLastStand = ::void;
  level.callbackPlayerConnect = ::Callback_PlayerConnect;
  level.callbackPlayerMigrated = ::void;

  thread func_get_level_fx ();
  createfx_common ();

  level waittill ("eternity"); // Never comes.
}

func_position_player_get (lastPlayerOrigin)
{
  return level.player.origin;
}

Callback_PlayerConnect ()
{
  self waittill ("begin");

  if (!isdefined (level.player))
  {
    spawnpoints = getentarray ("mp_global_intermission", "classname");
    self spawn (spawnpoints[0].origin, spawnpoints[0].angles);
    self maps\mp\gametypes\_playerlogic::updateSessionState ("playing", "");
    // Make the editor all but unkillable.
    //
    self.maxhealth = 10000000;
    self.health = 10000000;
    level.player = self;

    thread createFxLogic ();
    thread ufo_mode ();
  }
  else
    kick (self GetEntityNumber ());
}

// Put the editor in ufo mode, which flies through walls. Scripts can't run
// console commands, so the painter menu runs them when it opens.
//
ufo_mode ()
{
  level.player openpopupmenu ("painter_mp");
  level.player closepopupmenu ("painter_mp");
}
