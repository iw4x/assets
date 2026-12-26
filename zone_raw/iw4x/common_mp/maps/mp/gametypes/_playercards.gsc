#include common_scripts\utility;
#include maps\mp\_utility;

// Calling cards, which identify a player to the others (e.g., on a kill).
//
init ()
{
  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    // @@ Nothing checks that the player unlocked what the stats select.
    //
    iconHandle = player maps\mp\gametypes\_persistence::statGet ("cardIcon");
    player SetCardIcon (iconHandle);

    titleHandle = player maps\mp\gametypes\_persistence::statGet ("cardTitle");
    player SetCardTitle (titleHandle);

    nameplateHandle = player maps\mp\gametypes\_persistence::statGet ("cardNameplate");
    player SetCardNameplate (nameplateHandle);
  }
}