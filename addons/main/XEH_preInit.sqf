#include "script_component.hpp"

ADDON = false;

#include "XEH_PREP.hpp"
#include "initSettings.inc.sqf"

GVAR(areas) = createHashMap;   // area id -> area (server)
GVAR(nextAreaId) = 0;
GVAR(groups) = [];             // smart groups run by this machine
GVAR(pfh) = -1;
GVAR(lastTick) = 0;
GVAR(netClients) = [];         // Zeus clients watching the walk network

// Animation sets per skeleton (CfgVehicles "moves"). Only the normal human skeleton
// is known; units on other skeletons path around climbs. See fnc_skeleton.sqf.
GVAR(skeletons) = createHashMapFromArray [
    ["CfgMovesMaleSdr", createHashMapFromArray [["climb", true]]]
];

ADDON = true;
