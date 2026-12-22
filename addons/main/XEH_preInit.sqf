#include "script_component.hpp"

ADDON = false;

#include "XEH_PREP.hpp"
#include "initSettings.inc.sqf"

GVAR(areas) = createHashMap;   // area id -> area (server)
GVAR(nextAreaId) = 0;
GVAR(groups) = [];             // smart groups run by this machine
GVAR(pfh) = -1;
GVAR(lastTick) = 0;
GVAR(netClients) = [];
GVAR(hcClients) = [];             // headless clients (server): owner ids
GVAR(rayIgnore) = [];         // objects rays look through (door props while scanning)
GVAR(noWalk) = createHashMap;     // lowercase class -> never walked on (setting + Zeus)
GVAR(doorClasses) = createHashMap; // class -> is a standalone door prop
GVAR(busyLinks) = createHashMap;  // ladder or jump -> the man on it now
GVAR(wallGuardUnits) = [];        // men inside a walk network (wall guard)
GVAR(ladderClasses) = createHashMap; // class -> how many ladders its config lists
GVAR(intentGroups) = [];          // groups reaching a fight (intentTick)
GVAR(intentQueue) = [];           // groups waiting their turn to think (intentTick)
GVAR(doorNades) = createHashMap;  // doorway -> no more grenades through it until (throwGrenade)
GVAR(animOk) = createHashMap;     // animation name -> exists for that skeleton (moveAnim, leanOut)
// Leaning is switched off: the men lean, but hardly ever see or shoot anyone from it. No
// setting, so one saved earlier can't switch it back on.
GVAR(peeks) = false;
GVAR(leanReach) = createHashMap;  // stance and side -> how far the head really moves in that lean (peekTick)
GVAR(weaponKind) = createHashMap; // weapon class -> 0 close, 1 either, 2 from above (intentTick)
GVAR(blockers) = [];              // vehicles and placed props cutting walk networks (blockTick)
GVAR(dynProps) = [];              // props Zeus placed during the mission (blockTick)
GVAR(newProps) = [];              // [prop, time]: created lately, not known to be placed by Zeus (blockTick)
GVAR(capMen) = [];                // men held in place by the walked men cap (guideTick)
GVAR(teams) = [];                 // squad brain teams run by this machine (brainTick)
GVAR(sideNades) = [];             // [[side, pos, time], ...] grenade throws (nadeTick)
GVAR(liveNades) = [];             // friendly grenades that haven't gone off yet (nadeAhead)
GVAR(flying) = [];                // [[grenade, thrower, side, magazine, aimed at], ...] in the air (debug log)
GVAR(controlled) = [];            // [[man a Zeus controls, group he led], ...] (controlTick)
GVAR(stats) = createHashMap;      // debug log tag -> lines so far (debugLog)
GVAR(clutter) = createHashMap;    // class -> props not counted as placed (debug log, blockTick)
GVAR(perf) = createHashMap;       // part -> [ms in total, ms at worst] (perfAdd, debug log)
GVAR(perfFrames) = 0;             // frames since the last timing line (perfTick)
GVAR(perfWorst) = 0;              // longest of them (ms)
GVAR(perfT) = diag_tickTime;      // when the last timing line was written
GVAR(guardSlice) = 0;             // which fifth of the men is looked up next (wallGuardTick)
GVAR(fireSlice) = 0;              // which third of the men's lines of fire is checked next (fireLineTick)
GVAR(guideSlice) = 0;             // which fifth of the men is checked next (guideTick)
GVAR(brainSlice) = 0;             // which quarter of the teams thinks next (brainTick)

// Animation sets per skeleton (CfgVehicles "moves"). Only the normal human skeleton
// is known; units on other skeletons path around climbs. See fnc_skeleton.sqf.
GVAR(skeletons) = createHashMapFromArray [
    ["CfgMovesMaleSdr", createHashMapFromArray [["climb", true]]]
];

// Editor preview of Walk Network logics (the handler does nothing outside the editor)
if (is3DEN && {isNil QGVAR(edenDraw)}) then {
    GVAR(edenDraw) = addMissionEventHandler ["Draw3D", {call FUNC(drawEden)}];
};

ADDON = true;
