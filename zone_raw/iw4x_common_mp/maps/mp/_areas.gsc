#include maps\mp\_utility;
#include common_scripts\utility;

// Soft landing areas are triggers where a fall is cushioned, by a car or a
// pile of boxes, say. An area of type car is tied to the destructible
// vehicle within 64 units of it, if any.
//
// @@ Nothing enters or leaves an area anymore (see playerEnterSoftLanding()),
// so player.softLanding stays undefined.
//
init ()
{
  level.softLandingTriggers = getEntArray ("trigger_multiple_softlanding", "classname");

  destructibles = getEntArray ("destructible_vehicle", "targetname");

  foreach (trigger in level.softLandingTriggers)
  {
    if (trigger.script_type != "car")
      continue;

    foreach (destructible in destructibles)
    {
      if (distance (trigger.origin, destructible.origin) > 64.0)
        continue;

      assert (!isDefined (trigger.destructible));

      trigger.destructible = destructible;
    }
  }

  thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player.softLanding = undefined;

    player thread softLandingWaiter ();
  }
}

// @@ Unused, as is playerLeaveSoftLanding().
//
playerEnterSoftLanding (trigger)
{
  self.softLanding = trigger;
}

playerLeaveSoftLanding (trigger)
{
  self.softLanding = undefined;
}

// @@ Waits for soft landings on a car and does nothing with them.
//
softLandingWaiter ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("soft_landing", trigger, damage);

    if (!isDefined (trigger.destructible))
      continue;
  }
}