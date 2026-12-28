#include maps\mp\_utility;
#include common_scripts\utility;

giveHighlight (ref, value)
{
  highlightCount = getClientMatchData ("highlightCount");

  // The match data has room for MaxHighlights entries (see its definition),
  // so the later highlights are dropped.
  //
  if (highlightCount < 18)
  {
    setClientMatchData ("highlights", highlightCount, "award", ref);
    setClientMatchData ("highlights", highlightCount, "clientId", self.clientMatchDataId);
    setClientMatchData ("highlights", highlightCount, "value", value);

    highlightCount++;
    setClientMatchData ("highlightCount", highlightCount);
  }
}
