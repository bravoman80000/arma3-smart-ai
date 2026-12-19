#include "script_component.hpp"

if (!isServer && {hasInterface}) exitWith {};

// Men killed: nearby groups of their side hear about it (and about the killer).
GVAR(deaths) = [];
addMissionEventHandler ["EntityKilled", {
    params ["_unit", "_killer", "_instigator"];
    if !(_unit isKindOf "CAManBase") exitWith {};
    if (isNull _instigator) then {_instigator = _killer};
    private _side = side group _unit;
    private _kpos = [];
    if (!isNull _instigator && {_instigator != _unit} && {(_side getFriend side group _instigator) < 0.6}) then {
        _kpos = getPosASL _instigator;
        [_unit, _instigator, 1.5] call FUNC(shareContact);
    };
    GVAR(deaths) pushBack [getPosASL _unit, CBA_missionTime, _side, _kpos];
}];

// Orders for groups this machine runs; others are passed to the machine that runs them.
[QGVAR(order), {
    params ["_group"];
    if (isNull _group) exitWith {};
    if (local _group) then {_this call FUNC(order)} else {
        if (isServer) then {[QGVAR(order), _this, leader _group] call CBA_fnc_targetEvent};
    };
}] call CBA_fnc_addEventHandler;

// Any AI (and Webknight AI, and AI in players' squads) guided through walk networks
[LINKFUNC(guideTick), 0.5] call CBA_fnc_addPerFrameHandler;
[LINKFUNC(wallGuardTick), 0.1] call CBA_fnc_addPerFrameHandler;

// Door classes listed by a converted Game Logic
{GVAR(doorClasses) set [_x, true]} forEach (missionNamespace getVariable [QGVAR(presetDoors), []]);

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
    if (count _area == 0 || {!(_area get "ready")}) exitWith {["Link: both ends must be inside one scanned area"] call FUNC(feedback)};
    private _a = [_area, _from] call FUNC(nearestNode);
    private _b = [_area, _to] call FUNC(nearestNode);
    if (_a < 0 || {_b < 0} || {_a == _b}) exitWith {["Link: no walk network at one of the ends (or both ends are in the same spot)"] call FUNC(feedback)};
    // A door in the way becomes a door link, so the AI open it.
    private _hits = ([_from vectorAdd [0, 0, 1], _to vectorAdd [0, 0, 1], 8] call FUNC(rayHits));
    private _door = [_hits] call FUNC(doorFromHits);
    if (_door isEqualTo [] && {_hits isNotEqualTo []}) then {
        // Something else in the way (modded door with odd names): open whatever it is.
        private _obj = (_hits select 0) select 3;
        if (isNull _obj) then {_obj = (_hits select 0) select 2};
        if (!isNull _obj) then {_door = [_obj, 1]};
    };
    private _type = [EDGE_WALK, EDGE_DOOR] select (_door isNotEqualTo []);
    private _pos = _area get "pos";
    private _cost = ((_pos select _a) distance _from) + (_from distance _to) + (_to distance (_pos select _b)) + 0.5;
    ((_area get "edges") select _a) pushBack [_b, _cost, _type, _door, [_from, _to]];
    ((_area get "edges") select _b) pushBack [_a, _cost, _type, _door, [_to, _from]];
    (_area get "blocked") deleteAt [_a, _b];
    (_area get "blocked") deleteAt [_b, _a];
    [format ["Linked (%1)", ["walk", "door"] select (_type == EDGE_DOOR)]] call FUNC(feedback);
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
