#include "script_component.hpp"

ADDON = false;

#include "XEH_PREP.hpp"

GVAR(lifts) = createHashMap;   // (server) lift id -> lift
GVAR(nextId) = 0;
GVAR(pfh) = -1;

// This player's own choice (beams already standing change when they're next made)
[
    QGVAR(solidBeam), "CHECKBOX",
    ["Solid grav lift beam", "Grav lift beams as a see-through glowing tube with flowing rings. Off: a purple haze column instead (lighter, and the fallback if the tube ever looks wrong)."],
    [SETTINGS_CATEGORY, "Grav lifts"], true, 0
] call CBA_fnc_addSetting;

ADDON = true;
