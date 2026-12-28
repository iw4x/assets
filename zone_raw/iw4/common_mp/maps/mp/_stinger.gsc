// Stinger lock-on. Aiming down the sights of a Stinger (or an AT4) at a
// killstreak vehicle in the air locks onto it after a second in view, and
// the lock holds while the target stays in the reticle.
//
// The player's stage is kept in stingerStage:
//
//   0  searching
//   1  locking
//   2  locked
//

// Reset the lock-on state.
//
InitStingerUsage ()
{
  self.stingerStage = undefined;
  self.stingerTarget = undefined;
  self.stingerLockStartTime = undefined;
  self.stingerLostSightlineTime = undefined;

  self thread ResetStingerLockingOnDeath ();
  level.stingerTargets = [];
}

// Stop locking, with its feedback, and reset the state. Nothing happens if
// the player wasn't using the Stinger.
//
ResetStingerLocking ()
{
  if (!IsDefined (self.stingerUseEntered))
    return;
  self.stingerUseEntered = undefined;

  self notify ("stop_javelin_locking_feedback");
  self notify ("stop_javelin_locked_feedback");

  self WeaponLockFree ();
  InitStingerUsage ();
}

ResetStingerLockingOnDeath ()
{
  self endon ("disconnect");

  self notify ("ResetStingerLockingOnDeath");
  self endon ("ResetStingerLockingOnDeath");

  for (;;)
  {
    self waittill ("death");
    self ResetStingerLocking ();
  }
}

// Return true if the lock on ent can hold: it is still in the reticle, and
// the AC-130 still has its player.
//
StillValidStingerLock (ent)
{
  assert (IsDefined (self));

  if (!IsDefined (ent))
    return false;
  if (!(self WorldPointInReticle_Circle (ent.origin, 65, 85)))
    return false;

  if (self.stingerTarget == level.ac130.planeModel && !isDefined (level.ac130player))
    return false;

  return true;
}

// Beep while locking, also to the player of the targeted vehicle.
//
LoopStingerLockingFeedback ()
{
  self endon ("stop_javelin_locking_feedback");

  for (;;)
  {
    if (isDefined (level.chopper) && isDefined (level.chopper.gunner) && isDefined (self.stingerTarget) && self.stingerTarget == level.chopper.gunner)
      level.chopper.gunner playLocalSound ("missile_locking");

    if (isDefined (level.ac130player) && isDefined (self.stingerTarget) && self.stingerTarget == level.ac130.planeModel)
      level.ac130player playLocalSound ("missile_locking");

    self playLocalSound ("stinger_locking");
    self PlayRumbleOnEntity ("ac130_25mm_fire");

    wait 0.6;
  }
}

// As above, once locked, beeping faster.
//
LoopStingerLockedFeedback ()
{
  self endon ("stop_javelin_locked_feedback");

  for (;;)
  {
    if (isDefined (level.chopper) && isDefined (level.chopper.gunner) && isDefined (self.stingerTarget) && self.stingerTarget == level.chopper.gunner)
      level.chopper.gunner playLocalSound ("missile_locking");

    if (isDefined (level.ac130player) && isDefined (self.stingerTarget) && self.stingerTarget == level.ac130.planeModel)
      level.ac130player playLocalSound ("missile_locking");

    self playLocalSound ("stinger_locked");
    self PlayRumbleOnEntity ("ac130_25mm_fire");

    wait 0.25;
  }
}

/#
DrawStar (point)
{
  Line (point + (10, 0, 0), point - (10, 0, 0));
  Line (point + (0, 10, 0), point - (0, 10, 0));
  Line (point + (0, 0, 10), point - (0, 0, 10));
}
#/

// Return true if the player has a line of sight to the target. We try its
// center first, then its front and back ends.
//
LockSightTest (target)
{
  eyePos = self GetEye ();

  if (!isDefined (target)) // Gone while targeted.
    return false;

  passed = BulletTracePassed (eyePos, target.origin, false, target);
  if (passed)
    return true;

  front = target GetPointInBounds (1, 0, 0);
  passed = BulletTracePassed (eyePos, front, false, target);
  if (passed)
    return true;

  back = target GetPointInBounds (-1, 0, 0);
  passed = BulletTracePassed (eyePos, back, false, target);
  if (passed)
    return true;

  return false;
}

StingerDebugDraw (target)
{
  /#
  if (GetDVar ("missileDebugDraw") != "1")
    return;
  if (!IsDefined (target))
    return;

  org = target.origin;
  DrawStar (org);
  org = target GetPointInBounds (1, 0, 0);
  DrawStar (org);
  org = target GetPointInBounds (-1, 0, 0);
  DrawStar (org);
  #/
}

// Return true if the player sees the target, or has lost sight of it for
// less than half a second. After that, the lock is lost.
//
SoftSightTest ()
{
  LOST_SIGHT_LIMIT = 500;

  if (self LockSightTest (self.stingerTarget))
  {
    self.stingerLostSightlineTime = 0;
    return true;
  }

  if (self.stingerLostSightlineTime == 0)
    self.stingerLostSightlineTime = getTime ();

  timePassed = GetTime () - self.stingerLostSightlineTime;

  if (timePassed >= LOST_SIGHT_LIMIT)
  {
    ResetStingerLocking ();
    return false;
  }

  return true;
}

// Return the vehicles the player may lock onto. In team games these are
// the enemy's, and also the player's own aircraft.
//
GetTargetList ()
{
  targets = [];

  if (level.teamBased)
  {
    if (IsDefined (level.chopper) && (level.chopper.team != self.team || level.chopper.owner == self))
      targets[targets.size] = level.chopper;

    if (isDefined (level.ac130player) && level.ac130player.team != self.team)
      targets[targets.size] = level.ac130.planemodel;

    if (isDefined (level.harriers))
    {
      foreach (harrier in level.harriers)
      {
        if (isDefined (harrier) && (harrier.team != self.team || (isDefined (harrier.owner) && harrier.owner == self)))
          targets[targets.size] = harrier;
      }
    }

    if (level.UAVModels[level.otherTeam[self.team]].size)
    {
      foreach (UAV in level.UAVModels[level.otherTeam[self.team]])
        targets[targets.size] = UAV;
    }

    if (isDefined (level.littleBird))
    {
      foreach (bird in level.littleBird)
      {
        if (!isDefined (bird))
          continue;

        if (self.team != bird.owner.team || self == bird.owner)
          targets[targets.size] = bird;
      }
    }
  }
  else
  {
    if (IsDefined (level.chopper) && (level.chopper.owner != self))
      targets[targets.size] = level.chopper;

    if (isDefined (level.ac130player))
      targets[targets.size] = level.ac130.planemodel;

    if (isDefined (level.harriers))
    {
      foreach (harrier in level.harriers)
      {
        if (isDefined (harrier))
          targets[targets.size] = harrier;
      }
    }

    if (level.UAVModels.size)
    {
      foreach (ownerGuid, UAV in level.UAVModels)
      {
        if (isDefined (UAV.owner) && UAV.owner == self)
          continue;

        targets[targets.size] = UAV;
      }
    }
  }

  return targets;
}

// Run the player's lock-on every frame while they live.
//
StingerUsageLoop ()
{
  self endon ("death");
  self endon ("disconnect");

  LOCK_LENGTH = 1000;

  InitStingerUsage ();

  for (;;)
  {
    wait 0.05;

    weapon = self getCurrentWeapon ();

    if (weapon != "stinger_mp" && weapon != "at4_mp")
    {
      ResetStingerLocking ();
      continue;
    }

    if (self PlayerADS () < 0.95)
    {
      ResetStingerLocking ();
      continue;
    }

    self.stingerUseEntered = true;

    if (!IsDefined (self.stingerStage))
      self.stingerStage = 0;

    StingerDebugDraw (self.stingerTarget);

    // Lock onto the nearest target in the reticle that the player can see.
    //
    if (self.stingerStage == 0)
    {
      targets = GetTargetList ();
      if (targets.size == 0)
        continue;

      targetsInReticle = [];
      foreach (target in targets)
      {
        if (!isDefined (target))
          continue;

        insideReticle = self WorldPointInReticle_Circle (target.origin, 65, 75);

        if (insideReticle)
          targetsInReticle[targetsInReticle.size] = target;
      }
      if (targetsInReticle.size == 0)
        continue;

      sortedTargets = SortByDistance (targetsInReticle, self.origin);
      if (!(self LockSightTest (sortedTargets[0])))
        continue;

      thread LoopStingerLockingFeedback ();
      self.stingerTarget = sortedTargets[0];
      self.stingerLockStartTime = GetTime ();
      self.stingerStage = 1;
      self.stingerLostSightlineTime = 0;
    }

    // Finish locking once the target stayed in view for LOCK_LENGTH.
    // Harriers and little birds lock onto their origin, the rest at an
    // offset from it.
    //
    if (self.stingerStage == 1)
    {
      if (!(self StillValidStingerLock (self.stingerTarget)))
      {
        ResetStingerLocking ();
        continue;
      }

      passed = SoftSightTest ();
      if (!passed)
        continue;

      timePassed = getTime () - self.stingerLockStartTime;
      if (timePassed < LOCK_LENGTH)
        continue;

      self notify ("stop_javelin_locking_feedback");
      thread LoopStingerLockedFeedback ();

      if (self.stingerTarget.model == "vehicle_av8b_harrier_jet_mp" || self.stingerTarget.model == "vehicle_little_bird_armed")
        self WeaponLockFinalize (self.stingerTarget);
      else
        self WeaponLockFinalize (self.stingerTarget, (100, 0, -32));

      self.stingerStage = 2;
    }

    if (self.stingerStage == 2)
    {
      passed = SoftSightTest ();
      if (!passed)
        continue;

      if (!(self StillValidStingerLock (self.stingerTarget)))
      {
        ResetStingerLocking ();
        continue;
      }
    }
  }
}
