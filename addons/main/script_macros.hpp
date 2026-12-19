#include "\x\cba\addons\main\script_macros_common.hpp"
#include "\x\cba\addons\xeh\script_xeh.hpp"

#define DFUNC(var1) TRIPLES(ADDON,fnc,var1)
#define LINKFUNC(x) {_this call FUNC(x)}

#ifdef DISABLE_COMPILE_CACHE
    #undef PREP
    #define PREP(fncName) DFUNC(fncName) = compile preprocessFileLineNumbers QPATHTOF(functions\DOUBLES(fnc,fncName).sqf)
#else
    #undef PREP
    #define PREP(fncName) [QPATHTOF(functions\DOUBLES(fnc,fncName).sqf), QFUNC(fncName)] call CBA_fnc_compileFunction
#endif

#define SETTINGS_CATEGORY "TrueNavMesh"

// Link types in the walk network
#define EDGE_WALK 0
#define EDGE_DOOR 1
#define EDGE_CLIMB 2
#define EDGE_DROP 3
#define EDGE_VAULT 4
#define EDGE_LADDER 5
#define EDGE_JUMP 6
// Route step only (never a network link): a grav lift or other teleport from an add-on.
// Extra: [exit ASL, pad radius, pad object]. Lifts are listed in sai_main_navLinks.
#define EDGE_LIFT 7
// Link types a man can't simply walk (climbs, drops, vaults, ladders, jumps)
#define EDGES_ACT [2, 3, 4, 5, 6]

// Radius of one room spot of the light network (m)

// Trips longer than this (m) are walked by the game, then planned again near the end
#define FAR_TRIP 70
