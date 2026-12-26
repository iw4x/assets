#include common_scripts\utility;

#using_animtree ("animated_props");

// Animated models are props (targetname animated_model) that loop an
// animation for the whole match, such as trees swaying in the wind.
//
// The map's script fills level.anim_prop_models, mapping a prop model to
// its animations. Multiplayer needs these precached by the script.
//
main ()
{
  if (!isdefined (level.anim_prop_models))
    level.anim_prop_models = [];

  model_keys = GetArrayKeys (level.anim_prop_models);
  foreach (model_key in model_keys)
  {
    anim_keys = GetArrayKeys (level.anim_prop_models[model_key]);
    foreach (anim_key in anim_keys)
      PrecacheMpAnim (level.anim_prop_models[model_key][anim_key]);
  }

  // Wait for the end of the frame, so that a map can also add its props in
  // its _anim script, which may run after _load.
  //
  waittillframeend;

  level.init_animatedmodels = [];

  animated_models = getentarray ("animated_model", "targetname");

  array_thread (animated_models, ::animateModel);

  level.init_animatedmodels = undefined;
}

// Play the prop's animation: its own, if the map gave it one, or else a
// random one of its model's.
//
// @@ A random pick can leave props of one model mostly in step. Taking the
// animations in turn would spread them evenly.
//
animateModel ()
{
  if (IsDefined (self.animation))
  {
    animation = self.animation;
  }
  else
  {
    keys = GetArrayKeys (level.anim_prop_models[self.model]);
    animkey = keys[RandomInt (keys.size)];
    animation = level.anim_prop_models[self.model][animkey];
  }

  // @@ Every prop starts its animation at the beginning.
  //
  self ScriptModelPlayAnim (animation);
  self willNeverChange ();
}