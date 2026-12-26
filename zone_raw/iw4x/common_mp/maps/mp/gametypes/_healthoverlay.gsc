#include maps\mp\_utility;

// Health regeneration. A hurt player heals once nothing has hit them for
// the healthregentime tweakable, and a healthregentime of 0 turns healing
// off.
//
// Below the overlay cutoff (55% of maximum health) the player is very hurt,
// which shows on screen and makes them heal gradually.
//
init ()
{
  level.healthOverlayCutoff = 0.55;

  regenTime = 5;
  regenTime = maps\mp\gametypes\_tweakables::getTweakableValue ("player", "healthregentime");

  level.playerHealth_RegularRegenDelay = regenTime * 1000;

  level.healthRegenDisabled = (level.playerHealth_RegularRegenDelay <= 0);

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player thread onPlayerSpawned ();
  }
}

onPlayerSpawned ()
{
  self endon ("disconnect");

  for (;;)
  {
    self waittill ("spawned_player");
    self thread playerHealthRegen ();

    self thread showTempDamage ();
  }
}

// Pulse the crash damage vision, to tune it with the scr_damage_*
// development dvars.
//
showTempDamage ()
{
  self endon ("death");
  self endon ("disconnect");
  /#
  setDevDvar ("scr_damage_wait", 0);
  setDevDvar ("scr_damage_fadein", 0.25);
  setDevDvar ("scr_damage_fadeout", 0.5);
  setDevDvar ("scr_damage_holdtime", 0.5);
  setDevDvar ("scr_damage_numfades", 5);

  for (;;)
  {
    while (getDvarFloat ("scr_damage_wait") <= 0)
      wait (1.0);

    wait (getDvarFloat ("scr_damage_wait"));

    for (i = 0; i < getDvarInt ("scr_damage_numfades"); i++)
    {
      self VisionSetNakedForPlayer ("mp_crash_damage", getDvarFloat ("scr_damage_fadein") * (getDvarInt ("scr_damage_numfades") - i));
      wait (getDvarFloat ("scr_damage_fadein") + getDvarFloat ("scr_damage_holdtime"));
      self VisionSetNakedForPlayer ("mp_crash", getDvarFloat ("scr_damage_fadeout") * getDvarInt ("scr_damage_numfades"));
      wait (getDvarFloat ("scr_damage_fadeout"));
    }
  }
  #/
}

// Heal the player after the regeneration delay: at once if they are not
// very hurt, or else by 10% of their maximum every frame.
//
// With healing off, the player's health becomes their new maximum 3 seconds
// after the delay.
//
playerHealthRegen ()
{
  self endon ("death");
  self endon ("disconnect");
  self endon ("joined_team");
  self endon ("joined_spectators");

  if (self.health <= 0)
  {
    assert (!isalive (self));
    return;
  }

  oldhealth = self.maxhealth;

  regenRate = 0.1;
  veryHurt = false;

  self.breathingStopTime = -10000;

  thread playerBreathingSound (self.maxhealth * 0.35);

  lastSoundTime_Recover = 0;
  hurtTime = 0;
  newHealth = 0;

  for (;;)
  {
    // Time spent in a host migration doesn't count.
    //
    wait (0.05);
    if (isDefined (level.hostMigrationTimer))
    {
      timePassed = maps\mp\gametypes\_hostmigration::waitTillHostMigrationDone ();

      hurtTime += timePassed;
      lastSoundTime_Recover += timePassed;
    }

    // Die hard clamps how far the player heals.
    //
    if (self.health == self.maxhealth || (level.dieHardMode && isDefined (self.healthClamped) && self.health >= self.healthClamped))
    {
      oldHealth = self.maxhealth;
      veryHurt = false;
      self.atBrinkOfDeath = false;
      continue;
    }

    if (self.health <= 0)
      return;

    curTime = getTime ();

    ratio = self.health / self.maxHealth;

    if (ratio <= level.healthOverlayCutoff)
    {
      if (!veryHurt)
        hurtTime = curTime;

      veryHurt = true;
      self.atBrinkOfDeath = true;
    }

    if (self.health >= oldhealth)
    {
      if (curTime - hurtTime < level.playerHealth_RegularRegenDelay)
        continue;

      if (level.healthRegenDisabled)
      {
        wait (3.0);
        self.maxHealth = int (max (self.health, 2));
        self.health = self.maxHealth;

        continue;
      }

      if (curTime - lastSoundTime_Recover > level.playerHealth_RegularRegenDelay)
      {
        lastSoundTime_Recover = curTime;
        if (!level.gameEnded)
          self playLocalSound ("breathing_better");
      }

      if (veryHurt)
      {
        newHealth = ratio;
        if (curTime > hurtTime + 3000)
          newHealth += regenRate;
      }
      else
      {
        newHealth = 1;
      }

      if (newHealth >= 1.0)
      {
        if (veryHurt)
          self maps\mp\gametypes\_missions::healthRegenerated ();

        self maps\mp\gametypes\_damage::resetAttackerList ();
        newHealth = 1.0;
      }

      if (newHealth <= 0)
      {
        return;
      }

      self setNormalHealth (newHealth);
      oldHealth = self.health;
      continue;
    }

    // The player took damage since the last frame, so the delay starts
    // over.
    //
    oldHealth = self.health;
    hurtTime = curTime;
    self.breathingStopTime = hurtTime + 6000;
  }
}

// Breathe hard while the player's health is below healthcap. With healing
// off, only in the 6 seconds after each hit.
//
playerBreathingSound (healthcap)
{
  level endon ("game_ended");
  self endon ("death");
  self endon ("disconnect");
  self endon ("joined_team");
  self endon ("joined_spectators");

  wait (2);

  for (;;)
  {
    wait (0.2);

    if (self.health <= 0)
      return;

    if (self.health >= healthcap)
      continue;

    if (level.healthRegenDisabled && gettime () > self.breathingStopTime)
      continue;

    self playLocalSound ("breathing_hurt");

    wait (.784);
    wait (0.1 + randomfloat (0.8));
  }
}
