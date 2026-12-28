#include common_scripts\utility;
#include common_scripts\_destructible;

// Destructibles of the types added by the DLC maps (see
// _destructible_types_dlc2.gsc). This is the setup of _destructible.gsc for
// those types, which we run first: an entity of a new type is renamed, so
// that _destructible.gsc skips it, and an entity of any other type is left
// to it.
//
main ()
{
  /#
  level.created_destructibles = [];
  #/

  if (!isdefined (level.func))
  {
    // Engine functions that only one of the single and multiplayer games
    // has, filled in by the game that has them.
    //
    level.func = [];
  }

  // Vehicles first, then the other destructibles.
  //
  vehicles = GetEntArray ("destructible_vehicle", "targetname");
  foreach (vehicle in vehicles)
    vehicle setup_destructibles_dlc2 ();

  destructible_toy = GetEntArray ("destructible_toy", "targetname");
  foreach (toy in destructible_toy)
    toy setup_destructibles_dlc2 ();

  /#
  total = 0;
  if (GetDvarInt ("destructibles_locate") > 0)
  {
    // Print the count of each type and where each one is.
    //
    PrintLn ("##################");
    PrintLn ("DESTRUCTIBLE LIST:");
    PrintLn ("##################");
    PrintLn ("");

    keys = GetArrayKeys (level.created_destructibles);
    foreach (key in keys)
    {
      PrintLn (key + ": " + level.created_destructibles[key].size);
      total += level.created_destructibles[key].size;
    }
    PrintLn ("");
    PrintLn ("Total: " + total);
    PrintLn ("");
    PrintLn ("Locations:");

    foreach (key in keys)
    {
      foreach (destructible in level.created_destructibles[key])
      {
        PrintLn (key + ": " + destructible.origin);
      }
    }

    PrintLn ("");
    PrintLn ("##################");
    PrintLn ("##################");
    PrintLn ("##################");

    level.created_destructibles = undefined;
  }
  #/
}

// Set the entity up as a destructible, if it is of a new type. If cached
// is true, then its type is already precached.
//
setup_destructibles_dlc2 (cached)
{
  if (!isdefined (cached))
    cached = false;

  destuctableInfo = undefined;
  AssertEx (IsDefined (self.destructible_type), "Destructible object with targetname 'destructible' does not have a 'destructible_type' key / value");

  self.modeldummyon = false; // Not swapped for a dummy model.
  self add_damage_owner_recorder (); // Track who damages it.

  self.destuctableInfo = common_scripts\_destructible_types_dlc2::makeType_dlc2 (self.destructible_type);

  if (!isdefined (self.destuctableInfo))
  {
    return;
  }

  if (self.destuctableInfo < 0)
    return;

  // Keep _destructible.gsc off this one.
  //
  self.targetname = self.targetname + "_dlc2";

  /#
  // Remember it for the destructibles_locate listing.
  //
  if (!isdefined (level.created_destructibles[self.destructible_type]))
    level.created_destructibles[self.destructible_type] = [];
  nextIndex = level.created_destructibles[self.destructible_type].size;
  level.created_destructibles[self.destructible_type][nextIndex] = self;
  #/

  if (!cached)
    precache_destructibles ();

  add_destructible_fx ();

  // Set up the parts of the entity, starting each in its first state. Part
  // 0 is the entity's own model.
  //
  if (IsDefined (level.destructible_type[self.destuctableInfo].parts))
  {
    self.destructible_parts = [];
    for (i = 0; i < level.destructible_type[self.destuctableInfo].parts.size; i++)
    {
      self.destructible_parts[i] = SpawnStruct ();

      self.destructible_parts[i].v["currentState"] = 0;

      if (IsDefined (level.destructible_type[self.destuctableInfo].parts[i][0].v["health"]))
        self.destructible_parts[i].v["health"] = level.destructible_type[self.destuctableInfo].parts[i][0].v["health"];

      // Pick one of the random attachments (e.g., the advertisement on a
      // taxi's roof).
      //
      if (IsDefined (level.destructible_type[self.destuctableInfo].parts[i][0].v["random_dynamic_attachment_1"]))
      {
        randAttachmentIndex = RandomInt (level.destructible_type[self.destuctableInfo].parts[i][0].v["random_dynamic_attachment_1"].size);
        attachTag = level.destructible_type[self.destuctableInfo].parts[i][0].v["random_dynamic_attachment_tag"][randAttachmentIndex];
        attach_model_1 = level.destructible_type[self.destuctableInfo].parts[i][0].v["random_dynamic_attachment_1"][randAttachmentIndex];
        attach_model_2 = level.destructible_type[self.destuctableInfo].parts[i][0].v["random_dynamic_attachment_2"][randAttachmentIndex];
        clipToRemove = level.destructible_type[self.destuctableInfo].parts[i][0].v["clipToRemove"][randAttachmentIndex];
        self thread do_random_dynamic_attachment (attachTag, attach_model_1, attach_model_2, clipToRemove);
      }

      if (i == 0)
        continue;

      // Hide the tags of the part's later states until it gets there.
      //
      modelName = level.destructible_type[self.destuctableInfo].parts[i][0].v["modelName"];
      tagName = level.destructible_type[self.destuctableInfo].parts[i][0].v["tagName"];

      stateIndex = 1;
      while (IsDefined (level.destructible_type[self.destuctableInfo].parts[i][stateIndex]))
      {
        stateTagName = level.destructible_type[self.destuctableInfo].parts[i][stateIndex].v["tagName"];
        stateModelName = level.destructible_type[self.destuctableInfo].parts[i][stateIndex].v["modelName"];
        if (IsDefined (stateTagName) && stateTagName != tagName)
        {
          self hideapart (stateTagName);
          if (self.modeldummyon)
            self.modeldummy hideapart (stateTagName);
        }
        stateIndex++;
      }
    }
  }

  // The collision of a destructible that changes shape when it blows up is
  // swapped along with it.
  //
  if (IsDefined (self.target))
    thread destructible_handles_collision_brushes ();

  if (self.code_classname != "script_vehicle")
    self SetCanDamage (true);
  if (isSP ())
    self thread connectTraverses ();
  self thread destructible_think ();
}
