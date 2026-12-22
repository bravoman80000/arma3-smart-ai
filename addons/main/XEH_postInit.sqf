#include "script_component.hpp"

if (!isServer && {hasInterface}) exitWith {};

// Men killed: nearby groups of their side hear about it (and about the killer).
GVAR(deaths) = [];
addMissionEventHandler ["EntityKilled", {
    params ["_unit", "_killer", "_instigator"];
    if !(_unit isKindOf "CAManBase") exitWith {};
    // Grenades the limit held back are on his body for looting.
    if (local _unit) then {[_unit] call FUNC(nadesBack)};
    if (isNull _instigator) then {_instigator = _killer};
    private _side = side group _unit;
    // Debug log: was a grenade (anyone's) next to him shortly before?
    if (GVAR(debug)) then {
        GVAR(stats) set ["killed", (GVAR(stats) getOrDefault ["killed", 0]) + 1];
        (_unit getVariable [QGVAR(blast), [-1e9]]) params ["_t", ["_who", ""], ["_whoSide", sideUnknown], ["_mag", ""], ["_d", 0], ["_open", false], ["_own", false]];
        if (CBA_missionTime - _t < 20) then {
            ["nadekill", ["%1 (%2) died %3 s after a %4 thrown by %5 (%6) went off %7 m away%8: %9", _unit, _side, (CBA_missionTime - _t) toFixed 1, _mag, _who, _whoSide,
                _d toFixed 1, [", behind a wall", ""] select _open, ["ENEMY grenade", "FRIENDLY grenade", "HIS OWN grenade"] select (if (_own) then {2} else {parseNumber ((_whoSide getFriend _side) >= 0.6)})]] call FUNC(debugLog);
        } else {
            if (!isNull _instigator && {_instigator != _unit} && {_instigator isKindOf "CAManBase"} && {(_side getFriend side group _instigator) >= 0.6}) then {
                ["friendlyfire", ["%1 (%2) killed by his own side's %3, %4 m away", _unit, _side, _instigator, round (_unit distance _instigator)]] call FUNC(debugLog);
            };
        };
    };
    private _kpos = [];
    if (!isNull _instigator && {_instigator != _unit} && {(_side getFriend side group _instigator) < 0.6}) then {
        _kpos = getPosASL _instigator;
        [_unit, _instigator, 1.5] call FUNC(shareContact);
    };
    GVAR(deaths) pushBack [getPosASL _unit, CBA_missionTime, _side, _kpos];
}];

// Debug log: every hand grenade, walked man or not, and who's close when it goes off.
["CAManBase", "Fired", {
    params ["_unit", "_weapon", "", "", "", "_mag", "_projectile"];
    if (_weapon != "Throw" || {!GVAR(debug)} || {!local _unit} || {isNull _projectile} || {isNil QGVAR(nadeMags)} || {!((toLowerANSI _mag) in GVAR(nadeMags))}) exitWith {};
    if (isNil {_unit getVariable QGVAR(state)}) then {["nade", ["%1 (%2) threw a %3: not walked by TrueNavMesh", _unit, groupId group _unit, _mag]] call FUNC(debugLog)};
    GVAR(flying) = GVAR(flying) select {!isNull (_x select 0)};
    // (Where ours was meant to land, to see how far off it goes off.)
    (_unit getVariable [QGVAR(lastThrow), [[], -1e9]]) params ["_spot", "_at"];
    if (CBA_missionTime - _at > 3) then {_spot = []};
    GVAR(flying) pushBack [_projectile, _unit, side group _unit, _mag, _spot];
    _projectile addEventHandler ["Explode", {
        params ["_projectile", "_pos"];
        private _i = GVAR(flying) findIf {(_x select 0) isEqualTo _projectile};
        if (_i == -1) exitWith {};
        (GVAR(flying) deleteAt _i) params ["", "_who", "_side", "_mag", "_spot"];
        private _friends = 0;
        private _enemies = 0;
        {
            private _d = (aimPos _x) distance _pos;
            if (alive _x && {_d < 20}) then {
                private _open = ([_pos vectorAdd [0, 0, 0.3], aimPos _x] call FUNC(rayHits)) isEqualTo [];
                _x setVariable [QGVAR(blast), [CBA_missionTime, str _who, _side, _mag, _d, _open, _x == _who]];
                if (_open && {_d < 12}) then {
                    if ((_side getFriend side group _x) >= 0.6) then {_friends = _friends + 1} else {_enemies = _enemies + 1};
                };
            };
        } forEach ((ASLToAGL _pos) nearEntities ["CAManBase", 20]);
        ["nade", ["%1 of %2 (%3) went off at %4: within 12 m and in the open %5 friendly, %6 enemy%7", _mag, _who, _side, _pos apply {round _x}, _friends, _enemies,
            if (_spot isEqualTo []) then {""} else {format [", %1 m from where it was aimed", (_pos distance _spot) toFixed 1]}]] call FUNC(debugLog);
    }];
}, true, [], true] call CBA_fnc_addClassEventHandler;

// Orders for groups this machine runs; others are passed to the machine that runs them.
[QGVAR(order), {
    params ["_group"];
    if (isNull _group) exitWith {};
    if (local _group) then {_this call FUNC(order)} else {
        if (isServer) then {[QGVAR(order), _this, leader _group] call CBA_fnc_targetEvent};
    };
}] call CBA_fnc_addEventHandler;

// Debug log: what's running, once at start and then every minute.
[{
    diag_log "[TrueNavMesh] Build: grenades, leaning, line of fire, flat throws (22 Dec 2026). Search this log for #holdfire #nade #nadekill #friendlyfire #lean #clutter #placed #jam #reach #offmesh #sight #lastknown #breach #spots #waypoint #frozen #wall";
    diag_log format ["[TrueNavMesh] Started on %1 (server %2, HC %3). Settings: walked men cap %4, leave Webknight alone %5, ownSpotting %6, reachFight %7, debug %8",
        profileName, isServer, !hasInterface && {!isServer}, GVAR(takeOverMax), GVAR(skipWebknight), GVAR(ownSpotting),
        missionNamespace getVariable [QGVAR(reachFight), "n/a"], GVAR(debug)];
}, [], 2] call CBA_fnc_waitAndExecute;
[{
    if (!GVAR(debug)) exitWith {};
    private _spots = 0;
    {_spots = _spots + count (_y getOrDefault ["pos", []])} forEach GVAR(areas);
    diag_log format ["[TrueNavMesh] %1 Status: %2 networks (%3 spots), %4 walked groups, %5 walked men, %6 AI men, FPS %7",
        CBA_missionTime toFixed 0, count GVAR(areas), _spots, count (GVAR(groups) select {!isNull _x}), {!isNil {_x getVariable QGVAR(state)}} count allUnits,
        {!isPlayer _x} count allUnits, round diag_fps];
    private _parts = [];
    {_parts pushBack format ["#%1 %2", _x, _y]} forEach GVAR(stats);
    _parts sort true;
    private _cut = 0;
    private _jam = 0;
    {
        _cut = _cut + count (_y getOrDefault ["objBlock", createHashMap]);
        _jam = _jam + count (_y getOrDefault ["blocked", createHashMap]);
    } forEach GVAR(areas);
    diag_log format ["[TrueNavMesh] %1 Totals: %2 | links cut by props/vehicles now %3, closed after jams now %4, teams %5, held by the cap %6",
        CBA_missionTime toFixed 0, _parts joinString ", ", _cut / 2, _jam / 2, count GVAR(teams), count GVAR(capMen)];
}, 60] call CBA_fnc_addPerFrameHandler;

// AI entering walk networks are taken over (and the fall guard)
// (A fifth of the men each time, a quarter of the teams each time: no spikes.)
[LINKFUNC(guideTick), 0.1] call CBA_fnc_addPerFrameHandler;
[LINKFUNC(wallGuardTick), 0.1] call CBA_fnc_addPerFrameHandler;
// Reach the fight: groups in walk networks go where they can see enemies they know about.
[LINKFUNC(intentTick), 1] call CBA_fnc_addPerFrameHandler;
// Squad brain: teams with jobs (replaces reach the fight while on).
[LINKFUNC(brainTick), 0.25] call CBA_fnc_addPerFrameHandler;
// No shooting through friendlies.
[LINKFUNC(fireLineTick), 0.1] call CBA_fnc_addPerFrameHandler;
// Grenade limit (walked men only throw what TrueNavMesh has checked).
[{[] call FUNC(nadeTick)}, 1] call CBA_fnc_addPerFrameHandler;
// Vehicles, and props Zeus places during the mission, cut walk networks.
[LINKFUNC(blockTick), 2] call CBA_fnc_addPerFrameHandler;
addMissionEventHandler ["EntityCreated", {
    params ["_obj"];
    if (CBA_missionTime < 3 || {isNull _obj} || {_obj isKindOf "CAManBase"} || {_obj isKindOf "AllVehicles"} || {_obj isKindOf "Logic"}) exitWith {};
    if !(_obj isKindOf "Static" || {_obj isKindOf "Thing"}) exitWith {};
    // Not dropped gear, effects or the remains of something blown up.
    if (["WeaponHolder", "GroundWeaponHolder", "WeaponHolderSimulated", "ThingEffect", "Crater", "Ruins"] findIf {_obj isKindOf _x} != -1) exitWith {};
    if ([_obj] call FUNC(isDoorObject)) exitWith {};
    // Only blocks once it's known that Zeus placed it (blockTick).
    GVAR(newProps) pushBack [_obj, CBA_missionTime];
}];

// Door classes listed by a converted Game Logic
{GVAR(doorClasses) set [_x, true]} forEach (missionNamespace getVariable [QGVAR(presetDoors), []]);
{GVAR(doorClasses) set [_x, false]} forEach (missionNamespace getVariable [QGVAR(presetNotDoors), []]);
{GVAR(noWalk) set [toLowerANSI _x, true]} forEach (missionNamespace getVariable [QGVAR(presetNoWalk), []]);

// Headless client: runs the smart groups and guided AI local to it, with copies of the
// server's walk networks.
if (!isServer) exitWith {
    [QGVAR(areaData), LINKFUNC(receiveArea)] call CBA_fnc_addEventHandler;
    [QGVAR(netForget), {GVAR(areas) deleteAt (_this select 0)}] call CBA_fnc_addEventHandler;
    [QGVAR(markDoorHC), {{GVAR(doorClasses) set _x} forEach (_this select 0)}] call CBA_fnc_addEventHandler;
    [QGVAR(hcHello), [clientOwner]] call CBA_fnc_serverEvent;
};

// A headless client asks for the walk networks.
[QGVAR(hcHello), {
    params ["_owner"];
    GVAR(hcClients) pushBackUnique _owner;
    {if (_y get "ready") then {[_y, _owner] call FUNC(sendToHC)}} forEach GVAR(areas);
    if (count GVAR(doorClasses) > 0) then {[QGVAR(markDoorHC), [GVAR(doorClasses) apply {[_x, _y]}], _owner] call CBA_fnc_ownerEvent};
}] call CBA_fnc_addEventHandler;

// Walk networks baked in the editor (Walk Network logics, also inside compositions)
[{
    // Walk Links: pairs of synced Walk Link modules, applied to networks as they load.
    GVAR(manualLinks) = [];
    private _linkMods = allMissionObjects QGVAR(linkModule);
    {
        private _a = _x;
        {
            if (typeOf _x == QGVAR(linkModule) && {_linkMods find _x > _linkMods find _a}) then {
                private _kind = (_a getVariable [QGVAR(linkKind), 0]) max (_x getVariable [QGVAR(linkKind), 0]);
                GVAR(manualLinks) pushBack [getPosASL _a, getPosASL _x, _kind];
            };
        } forEach (synchronizedObjects _a);
    } forEach _linkMods;
    GVAR(manualLinks) append (missionNamespace getVariable [QGVAR(presetLinks), []]);
    if (GVAR(manualLinks) isNotEqualTo []) then {diag_log format ["[TrueNavMesh] Walk Links: %1", count GVAR(manualLinks)]};

    private _loaded = [];
    // Walk Network modules, and plain Game Logics converted for players without the mod
    private _logics = (allMissionObjects QGVAR(navData))
        + ((allMissionObjects "Logic") select {(typeOf _x) == "Logic" && {!isNil {_x getVariable QGVAR(navData)}}});
    {
        private _area = [_x] call FUNC(loadBaked);
        if (count _area > 0) then {_loaded pushBack _area};
    } forEach _logics;
    diag_log format ["[TrueNavMesh] Walk Network logics: %1, baked networks loaded: %2", count _logics, count _loaded];
    if (_logics isNotEqualTo []) then {
        private _spots = 0;
        private _floor = 0;
        {_spots = _spots + count (_x get "pos"); _floor = _floor + (_x get "onFloor")} forEach _loaded;
        [{
            params ["_n", "_m", "_spots", "_floor"];
            [format ["Baked walk networks loaded: %1 of %2 Walk Network logic(s), %3 spots, %4 of them on a floor", _n, _m, _spots, _floor]] call FUNC(feedback);
        }, [count _loaded, count _logics, _spots, _floor], 10] call CBA_fnc_waitAndExecute;
    };
    if (_loaded isNotEqualTo []) then {
        // Overlapping ones (one big structure) become one network.
        _loaded spawn FUNC(joinBaked);
    };
}, [], 1] call CBA_fnc_waitAndExecute;


[QGVAR(scan), {
    params ["_center", "_radius", ["_spot", 0], ["_spacing", 0], ["_parkour", false]];
    private _area = [_center, _radius, false, GVAR(scanUp), GVAR(scanDown), _spacing, _parkour] call FUNC(scanArea);
    if (_spot > 0 && {!_parkour} && {_area isEqualType createHashMap} && {count _area > 0} && {!(_area getOrDefault ["ready", false])}) then {_area set ["spotSize", _spot]};
}] call CBA_fnc_addEventHandler;

// Forget the networks at a spot (after Zeus moves things around), so the next order rescans.
[QGVAR(forget), {
    params ["_posASL"];
    private _n = [_posASL, true] call FUNC(forgetAt);
    [format ["Forgot %1 walk network(s)", _n]] call FUNC(feedback);
}] call CBA_fnc_addEventHandler;

// Zeus marks a prop as breachable (or not)
[QGVAR(markBreach), {
    params ["_objects", "_on"];
    {_x setVariable [QGVAR(breachable), [nil, true] select _on, true]} forEach _objects;
    [format ["%1 object(s) %2", count _objects, ["no longer breachable", "marked breachable"] select _on]] call FUNC(feedback);
}] call CBA_fnc_addEventHandler;

// Zeus marks a prop's class as a door (all props of that type count as doors from now on)
[QGVAR(markDoor), {
    params ["_objects", ["_isDoor", true]];
    private _classes = [];
    {
        GVAR(doorClasses) set [typeOf _x, _isDoor];
        _x setVariable [QGVAR(isDoor), nil];
        _classes pushBackUnique typeOf _x;
    } forEach _objects;
    {[QGVAR(markDoorHC), [_classes apply {[_x, _isDoor]}], _x] call CBA_fnc_ownerEvent} forEach GVAR(hcClients);
    [format ["%1: %2. Forget and rescan the walk network there to use this.", ["Not doors", "Marked as doors"] select _isDoor, _classes joinString ", "]] call FUNC(feedback);
}] call CBA_fnc_addEventHandler;


// Zeus: never walk on these prop types (until the mission ends; for good, add them to the
// "Never walk on" setting).
[QGVAR(markNoWalk), {
    params ["_objects"];
    private _classes = [];
    {
        GVAR(noWalk) set [toLowerANSI typeOf _x, true];
        _classes pushBackUnique typeOf _x;
    } forEach _objects;
    [format ["Never walked on: %1. Forget and rescan the walk network there to use this. To keep it for good (and for Eden bakes), add the names to the Never walk on setting.", _classes joinString ", "]] call FUNC(feedback);
    diag_log format ["[TrueNavMesh] Never walk on (Zeus): %1", _classes joinString ","];
}] call CBA_fnc_addEventHandler;

// Zeus links two spots by hand (an opening the scan missed).
[QGVAR(addLink), {
    params ["_from", "_to"];
    private _area = [[_from, _to]] call FUNC(findArea);
    private _res = [_area, _from, _to] call FUNC(addLink);
    if (_res isEqualType "") exitWith {[format ["Link: %1", _res]] call FUNC(feedback)};
    [format ["Linked (%1)", ["walk", "door"] select (_res == EDGE_DOOR)]] call FUNC(feedback);
    [_area] call FUNC(sendNetwork);
}] call CBA_fnc_addEventHandler;

// A Zeus turns the network view on or off.
[QGVAR(netRequest), {
    params ["_owner", "_on"];
    if (_on) then {
        GVAR(netClients) pushBackUnique _owner;
        {[_y, _owner] call FUNC(sendNetwork)} forEach GVAR(areas);
    } else {
        GVAR(netClients) = GVAR(netClients) - [_owner];
    };
}] call CBA_fnc_addEventHandler;

addMissionEventHandler ["PlayerDisconnected", {
    params ["", "", "", "", "_owner"];
    GVAR(netClients) = GVAR(netClients) - [_owner];
    GVAR(hcClients) = GVAR(hcClients) - [_owner];
}];
