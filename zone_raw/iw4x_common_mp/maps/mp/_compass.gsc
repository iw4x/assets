// Set up the compass to show the map's minimap material.
//
// The map marks two opposite corners of the area the material covers with
// minimap_corner entities. If level.requiredMapAspectRatio is not 0, then
// the area is widened to that aspect ratio (width over height), keeping its
// center.
//
setupMiniMap (material)
{
  requiredMapAspectRatio = level.requiredMapAspectRatio;

  corners = getentarray ("minimap_corner", "targetname");
  if (corners.size != 2)
  {
    println ("^1Error: There are not exactly two \"minimap_corner\" entities in the map. Could not set up minimap.");
    return;
  }

  corner0 = (corners[0].origin[0], corners[0].origin[1], 0);
  corner1 = (corners[1].origin[0], corners[1].origin[1], 0);

  cornerdiff = corner1 - corner0;

  north = (cos (getnorthyaw ()), sin (getnorthyaw ()), 0);
  west = (0 - north[1], north[0], 0);

  // The minimap wants the northwest and southeast corners (relative to the
  // map's north), but the corners we have may be the other diagonal. In
  // that case we slide both along the north axis to the other pair.
  //
  if (vectordot (cornerdiff, west) > 0)
  {
    if (vectordot (cornerdiff, north) > 0)
    {
      northwest = corner1;
      southeast = corner0;
    }
    else
    {
      side = vecscale (north, vectordot (cornerdiff, north));
      northwest = corner1 - side;
      southeast = corner0 + side;
    }
  }
  else
  {
    if (vectordot (cornerdiff, north) > 0)
    {
      side = vecscale (north, vectordot (cornerdiff, north));
      northwest = corner0 + side;
      southeast = corner1 - side;
    }
    else
    {
      northwest = corner0;
      southeast = corner1;
    }
  }

  if (requiredMapAspectRatio > 0)
  {
    northportion = vectordot (northwest - southeast, north);
    westportion = vectordot (northwest - southeast, west);
    mapAspectRatio = westportion / northportion;
    if (mapAspectRatio < requiredMapAspectRatio)
    {
      incr = requiredMapAspectRatio / mapAspectRatio;
      addvec = vecscale (west, westportion * (incr - 1) * 0.5);
    }
    else
    {
      incr = mapAspectRatio / requiredMapAspectRatio;
      addvec = vecscale (north, northportion * (incr - 1) * 0.5);
    }
    northwest += addvec;
    southeast -= addvec;
  }

  level.mapSize = vectordot (northwest - southeast, north); // North extent.

  setMiniMap (material, northwest[0], northwest[1], southeast[0], southeast[1]);
}

vecscale (vec, scalar)
{
  return (vec[0] * scalar, vec[1] * scalar, vec[2] * scalar);
}
