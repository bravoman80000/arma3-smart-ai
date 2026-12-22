#include "script_component.hpp"

ADDON = false;

#include "XEH_PREP.hpp"

GVAR(lifts) = createHashMap;   // (server) lift id -> lift
GVAR(nextId) = 0;
GVAR(pfh) = -1;

ADDON = true;
