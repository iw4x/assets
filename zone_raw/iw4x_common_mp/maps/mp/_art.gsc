#include common_scripts\utility;
#include common_scripts\_artCommon;

// Art tweaks: in a development build, with scr_art_tweak set, artists tune
// the map's fog and depth of field live and dump the result to its art
// script and vision file. This way they don't need the level designer for
// it. A release build has none of this.
//
main ()
{
  /#
  setDevDvarIfUninitialized ("scr_art_tweak", 0);
  setDevDvarIfUninitialized ("scr_dof_enable", "1");
  setDevDvarIfUninitialized ("scr_cmd_plr_sun", "0");
  setDevDvarIfUninitialized ("scr_cinematic_autofocus", "1");
  setDevDvarIfUninitialized ("scr_art_visionfile", level.script);

  if (!isDefined (level.dofDefault))
  {
    level.dofDefault["nearStart"] = 0;
    level.dofDefault["nearEnd"] = 1;
    level.dofDefault["farStart"] = 8000;
    level.dofDefault["farEnd"] = 10000;
    level.dofDefault["nearBlur"] = 6;
    level.dofDefault["farBlur"] = 0;
  }

  level.curDoF = (level.dofDefault["farStart"] - level.dofDefault["nearEnd"]) / 2;

  thread tweakart ();

  if (!isdefined (level.script))
    level.script = ToLower (GetDvar ("mapname"));
  #/
}

// Apply the fog sliders every tenth of a second while tweaking is on, and
// dump the settings when scr_art_dump is set.
//
tweakart ()
{
  /#
  if (!isdefined (level.tweakfile))
    level.tweakfile = false;

  // These two have no development menu entry.
  //
  SetDevDvar ("scr_fog_fraction", "1.0");
  SetDevDvar ("scr_art_dump", "0");

  // Start the menu's sliders from the current settings.
  //
  SetDevDvar ("scr_dof_nearStart", level.dofDefault["nearStart"]);
  SetDevDvar ("scr_dof_nearEnd", level.dofDefault["nearEnd"]);
  SetDevDvar ("scr_dof_farStart", level.dofDefault["farStart"]);
  SetDevDvar ("scr_dof_farEnd", level.dofDefault["farEnd"]);
  SetDevDvar ("scr_dof_nearBlur", level.dofDefault["nearBlur"]);
  SetDevDvar ("scr_dof_farBlur", level.dofDefault["farBlur"]);

  level.fogfraction = 1.0;

  file = undefined;
  filename = undefined;

  for (;;)
  {
    while (GetDvarInt ("scr_art_tweak", 0) == 0)
    {
      AssertEx (GetDvarInt ("scr_art_dump", 0) == 0, "Must Enable Art Tweaks to export _art file.");
      wait .05;
      if (!GetDvarInt ("scr_art_tweak", 0) == 0)
        common_scripts\_artCommon::setfogsliders ();
    }

    if (GetDvarInt ("scr_art_tweak_message"))
    {
      SetDevDvar ("scr_art_tweak_message", "0");
      IPrintLnBold ("ART TWEAK ENABLED");
    }

    common_scripts\_artCommon::translateFogSlidersToScript ();

    fovslidercheck ();

    dump = dumpsettings ();

    common_scripts\_artCommon::updateFogFromScript ();

    if (dump)
    {
      IPrintLnBold ("Art settings dumped success!");
      SetdevDvar ("scr_art_dump", "0");
    }
    wait .1;
  }
  #/
}

// Keep the depth of field sliders consistent: each start before its end,
// the near range before the far one, and the far blur below the near blur.
// A slider pushed past another is moved back next to it.
//
fovslidercheck ()
{
  /#
  if (level.dofDefault["nearStart"] >= level.dofDefault["nearEnd"])
  {
    level.dofDefault["nearStart"] = level.dofDefault["nearEnd"] - 1;
    SetDevDvar ("scr_dof_nearStart", level.dofDefault["nearStart"]);
  }
  if (level.dofDefault["nearEnd"] <= level.dofDefault["nearStart"])
  {
    level.dofDefault["nearEnd"] = level.dofDefault["nearStart"] + 1;
    SetDevDvar ("scr_dof_nearEnd", level.dofDefault["nearEnd"]);
  }
  if (level.dofDefault["farStart"] >= level.dofDefault["farEnd"])
  {
    level.dofDefault["farStart"] = level.dofDefault["farEnd"] - 1;
    SetDevDvar ("scr_dof_farStart", level.dofDefault["farStart"]);
  }
  if (level.dofDefault["farEnd"] <= level.dofDefault["farStart"])
  {
    level.dofDefault["farEnd"] = level.dofDefault["farStart"] + 1;
    SetDevDvar ("scr_dof_farEnd", level.dofDefault["farEnd"]);
  }
  if (level.dofDefault["farBlur"] >= level.dofDefault["nearBlur"])
  {
    level.dofDefault["farBlur"] = level.dofDefault["nearBlur"] - .1;
    SetDevDvar ("scr_dof_farBlur", level.dofDefault["farBlur"]);
  }
  if (level.dofDefault["farStart"] <= level.dofDefault["nearEnd"])
  {
    level.dofDefault["farStart"] = level.dofDefault["nearEnd"] + 1;
    SetDevDvar ("scr_dof_farStart", level.dofDefault["farStart"]);
  }
  #/
}

// Write the fog to the map's art script and the glow and film settings to
// its vision file, if scr_art_dump is set. Return true if both were
// written.
//
dumpsettings ()
{
  /#
  if (GetDvarInt ("scr_art_dump") == 0)
    return false;

  filename = "createart/" + GetDvar ("scr_art_visionfile") + "_art.gsc";

  artStartFogFileExport ();
  fileprint_launcher ("// _createart generated.  modify at your own risk. Changing values should be fine.");
  fileprint_launcher ("main()");
  fileprint_launcher ("{");

  fileprint_launcher ("");
  fileprint_launcher ("\tlevel.tweakfile = true;");
  fileprint_launcher (" ");

  artfxprintlnFog ();
  fileprint_launcher ("\tVisionSetNaked( \"" + level.script + "\", 0 );");

  fileprint_launcher ("");
  fileprint_launcher ("}");
  artEndFogFileExport ();

  visionFilename = "vision/" + GetDvar ("scr_art_visionfile") + ".vision";

  artStartVisionFileExport ();

  fileprint_launcher ("r_glow                    \"" + GetDvar ("r_glowTweakEnable") + "\"");
  fileprint_launcher ("r_glowRadius0             \"" + GetDvar ("r_glowTweakRadius0") + "\"");
  fileprint_launcher ("r_glowBloomCutoff         \"" + GetDvar ("r_glowTweakBloomCutoff") + "\"");
  fileprint_launcher ("r_glowBloomDesaturation   \"" + GetDvar ("r_glowTweakBloomDesaturation") + "\"");
  fileprint_launcher ("r_glowBloomIntensity0     \"" + GetDvar ("r_glowTweakBloomIntensity0") + "\"");
  fileprint_launcher (" ");
  fileprint_launcher ("r_filmEnable              \"" + GetDvar ("r_filmTweakEnable") + "\"");
  fileprint_launcher ("r_filmContrast            \"" + GetDvar ("r_filmTweakContrast") + "\"");
  fileprint_launcher ("r_filmBrightness          \"" + GetDvar ("r_filmTweakBrightness") + "\"");
  fileprint_launcher ("r_filmDesaturation        \"" + GetDvar ("r_filmTweakDesaturation") + "\"");
  fileprint_launcher ("r_filmDesaturationDark    \"" + GetDvar ("r_filmTweakDesaturationDark") + "\"");
  fileprint_launcher ("r_filmInvert              \"" + GetDvar ("r_filmTweakInvert") + "\"");
  fileprint_launcher ("r_filmLightTint           \"" + GetDvar ("r_filmTweakLightTint") + "\"");
  fileprint_launcher ("r_filmMediumTint          \"" + GetDvar ("r_filmTweakMediumTint") + "\"");
  fileprint_launcher ("r_filmDarkTint            \"" + GetDvar ("r_filmTweakDarkTint") + "\"");
  fileprint_launcher (" ");
  fileprint_launcher ("r_primaryLightUseTweaks              \"" + GetDvar ("r_primaryLightUseTweaks") + "\"");
  fileprint_launcher ("r_primaryLightTweakDiffuseStrength   \"" + GetDvar ("r_primaryLightTweakDiffuseStrength") + "\"");
  fileprint_launcher ("r_primaryLightTweakSpecularStrength  \"" + GetDvar ("r_primaryLightTweakSpecularStrength") + "\"");

  if (!artEndVisionFileExport ())
    return false;

  IPrintLnBold ("ART DUMPED SUCCESSFULLY");
  return true;
  #/
}
