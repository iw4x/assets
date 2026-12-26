main ()
{
  maps\mp\mp_underpass_precache::main ();
  maps\createart\mp_underpass_art::main ();
  maps\mp\mp_underpass_fx::main ();
  maps\mp\_load::main ();

  maps\mp\_compass::setupMiniMap ("compass_map_mp_underpass");
  setdvar ("compassmaxrange", "2800");

  ambientPlay ("ambient_mp_rain");

  // The side that attacks in the game types that have one (e.g., sd).
  //
  game["attackers"] = "axis";
  game["defenders"] = "allies";

  setdvar ("r_specularcolorscale", "3.1");
  setdvar ("r_diffusecolorscale", ".78");
  setdvar ("r_lightGridEnableTweaks", 1);
  setdvar ("r_lightGridIntensity", 1.3);
  setdvar ("r_lightGridContrast", .5);
}
