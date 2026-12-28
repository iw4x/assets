main ()
{
  precacheShellshock ("flashbang_mp");
}

// @@ Unused: the player logic starts monitorFlash() itself, and
// stopMonitoringFlash() is unused as well.
//
startMonitoringFlash ()
{
  self thread monitorFlash ();
}

stopMonitoringFlash (disconnected)
{
  self notify ("stop_monitoring_flash");
}

// Rumble the player's controller for duration seconds. A new call takes
// over from the one in progress.
//
flashRumbleLoop (duration)
{
  self endon ("stop_monitoring_flash");

  self endon ("flash_rumble_loop");
  self notify ("flash_rumble_loop");

  goalTime = getTime () + duration * 1000;

  while (getTime () < goalTime)
  {
    self PlayRumbleOnEntity ("damage_heavy");
    wait (0.05);
  }
}

// Blind the player for every flashbang that reaches them.
//
// The engine reports how much of the flash the player took by distance and
// by view angle, and the blindness lasts up to 6 seconds. With friendly
// fire on, a teammate's flash follows the friendly fire type: reflect
// blinds the thrower instead and share blinds both, each for half as long.
//
monitorFlash ()
{
  self endon ("disconnect");
  self.flashEndTime = 0;
  while (1)
  {
    self waittill ("flashbang", origin, amount_distance, amount_angle, attacker);

    if (!isalive (self))
      continue;

    if (isDefined (self.usingRemote))
      continue;

    hurtattacker = false;
    hurtvictim = true;

    if (amount_angle < 0.5)
      amount_angle = 0.5;
    else if (amount_angle > 0.8)
      amount_angle = 1;

    duration = amount_distance * amount_angle * 6;

    if (duration < 0.25)
      continue;

    rumbleduration = undefined;
    if (duration > 2)
      rumbleduration = 0.75;
    else
      rumbleduration = 0.25;

    assert (isdefined (self.pers["team"]));
    if (level.teamBased && isdefined (attacker) && isdefined (attacker.pers["team"]) && attacker.pers["team"] == self.pers["team"] && attacker != self)
    {
      if (level.friendlyfire == 0) // Off.
      {
        continue;
      }
      else if (level.friendlyfire == 1) // On.
      {
      }
      else if (level.friendlyfire == 2) // Reflect.
      {
        duration = duration * .5;
        rumbleduration = rumbleduration * .5;
        hurtvictim = false;
        hurtattacker = true;
      }
      else if (level.friendlyfire == 3) // Share.
      {
        duration = duration * .5;
        rumbleduration = rumbleduration * .5;
        hurtattacker = true;
      }
    }
    else
    {
      attacker notify ("flash_hit"); // For the awards.
    }

    if (hurtvictim)
      self thread applyFlash (duration, rumbleduration);
    if (hurtattacker)
      attacker thread applyFlash (duration, rumbleduration);
  }
}

// Blind the player for duration seconds. Several flashes in one frame don't
// add up: we wait for the end of the frame and apply the longest.
//
applyFlash (duration, rumbleduration)
{
  if (!isdefined (self.flashDuration) || duration > self.flashDuration)
    self.flashDuration = duration;
  if (!isdefined (self.flashRumbleDuration) || rumbleduration > self.flashRumbleDuration)
    self.flashRumbleDuration = rumbleduration;

  wait .05;

  // A new shock replaces the one in progress, so we only apply a flash that
  // ends after the current one. Otherwise a short flash would cut a long
  // one short.
  //
  if (isdefined (self.flashDuration))
  {
    endTime = getTime () + (self.flashDuration * 1000);

    if (!self isFlashbanged () || endTime > self.flashEndTime)
    {
      self shellshock ("flashbang_mp", self.flashDuration);
      self.flashEndTime = endTime;
    }
  }
  if (isdefined (self.flashRumbleDuration))
  {
    self thread flashRumbleLoop (self.flashRumbleDuration);
  }

  self.flashDuration = undefined;
  self.flashRumbleDuration = undefined;
}

isFlashbanged ()
{
  return isDefined (self.flashEndTime) && gettime () < self.flashEndTime;
}
