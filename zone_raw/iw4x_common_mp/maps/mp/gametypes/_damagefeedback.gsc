// Hit markers: the crosshair mark that tells the attacker their shot
// landed.
//
init ()
{
  precacheShader ("damage_feedback");
  precacheShader ("damage_feedback_j");
  precacheShader ("damage_feedback_endgame");
  precacheShader ("scavenger_pickup");

  level thread onPlayerConnect ();
}

onPlayerConnect ()
{
  for (;;)
  {
    level waittill ("connected", player);

    player.hud_damagefeedback = newClientHudElem (player);
    player.hud_damagefeedback.horzAlign = "center";
    player.hud_damagefeedback.vertAlign = "middle";
    player.hud_damagefeedback.x = -12;
    player.hud_damagefeedback.y = -12;
    player.hud_damagefeedback.alpha = 0;
    player.hud_damagefeedback.archived = true;
    player.hud_damagefeedback setShader ("damage_feedback", 24, 48);
  }
}

// Flash the hit marker for a hit of typeHit (see the damage callback in
// _damage.gsc). Note that a scavenger pickup also goes through here, to show
// its icon below the crosshair.
//
updateDamageFeedback (typeHit)
{
  if (!isPlayer (self))
    return;

  x = -12;
  y = -12;

  // Follow the crosshair, which may sit off center.
  //
  if (getDvarInt ("camera_thirdPerson"))
    yOffset = self GetThirdPersonCrosshairOffset () * 240;
  else
    yOffset = getdvarfloat ("cg_crosshairVerticalOffset") * 240;

  feedbackDurationOverride = 0;
  startAlpha = 1;

  if (typeHit == "hitBodyArmor")
  {
    self.hud_damagefeedback setShader ("damage_feedback_j", 24, 48);
    self playlocalsound ("MP_hit_alert"); // @@ Same sound as a regular hit.
  }
  else if (typeHit == "hitEndGame")
  {
    self.hud_damagefeedback setShader ("damage_feedback_endgame", 24, 48);
    self playlocalsound ("MP_hit_alert");
  }
  else if (typeHit == "stun")
  {
    return;
  }
  else if (typeHit == "none")
  {
    return;
  }
  else if (typeHit == "scavenger" && !level.hardcoreMode)
  {
    x = -36;
    y = 32;
    self.hud_damagefeedback setShader ("scavenger_pickup", 64, 32);
    feedbackDurationOverride = 2.5;
  }
  else
  {
    self.hud_damagefeedback setShader ("damage_feedback", 24, 48);
    self playlocalsound ("MP_hit_alert");
  }

  self.hud_damagefeedback.alpha = startAlpha;
  if (feedBackDurationOverride != 0)
    self.hud_damagefeedback fadeOverTime (feedbackDurationOverride);
  else
    self.hud_damagefeedback fadeOverTime (1);

  self.hud_damagefeedback.alpha = 0;

  // Every assignment to a HUD element goes out to the client, so we only
  // set the position when it changes.
  //
  if (self.hud_damagefeedback.x != x)
    self.hud_damagefeedback.x = x;

  y = y - int (yOffset);
  if (self.hud_damagefeedback.y != y)
    self.hud_damagefeedback.y = y;
}