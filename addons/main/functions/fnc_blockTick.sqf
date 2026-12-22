#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Vehicles, and props Zeus placed during the mission (every 2 s; not dropped weapons,
 * effects or other clutter from fights). Walk networks are built
 * without them, so a car driven into a hallway would be walked through. Each one's
 * footprint (plus half a man's width) cuts the links that run through it; routes go
 * around, and groups whose route now crosses one plan again. Links open again when the
 * object moves away. Nobody climbs onto them.
 */
private _now = CBA_missionTime;
// Links closed after a jam open again when their time is up.
{
    private _area = _y;
    private _shut = _y getOrDefault ["blocked", createHashMap];
    if (count _shut > 0) then {
        {
            if (_y isEqualType 0 && {_now >= _y}) then {
                _shut deleteAt _x;
                _area set ["reachCache", []];
                if ((_x select 0) < (_x select 1)) then {["jam", ["link %1-%2 open again", _x select 0, _x select 1]] call FUNC(debugLog)};
            };
        } forEach +_shut;
    };
} forEach GVAR(areas);

// Grav lifts inside a network: links of it, made again when the lifts change.
private _lifts = missionNamespace getVariable [QGVAR(navLinks), []];
{
    if ((_y getOrDefault ["ready", true]) && {(_y getOrDefault ["liftsFor", []]) isNotEqualTo _lifts}) then {[_y] call FUNC(linkLifts)};
} forEach GVAR(areas);

// New props: Zeus placed them (marked by the Zeus's machine, or editable by a Zeus), or
// they're clutter, dropped from the list after 20 s.
GVAR(dynProps) = GVAR(dynProps) select {!isNull _x};
if (GVAR(newProps) isNotEqualTo []) then {
    private _editable = [];
    if (isServer) then {{_editable append curatorEditableObjects _x} forEach allCurators};
    GVAR(newProps) = GVAR(newProps) select {
        _x params ["_obj", "_made"];
        private _placed = _obj getVariable [QGVAR(placed), false];
        if (!_placed && {!isNull _obj} && {_obj in _editable}) then {
            _placed = true;
            _obj setVariable [QGVAR(placed), true, true]; // (headless clients can't tell)
        };
        if (_placed) then {
            GVAR(dynProps) pushBackUnique _obj;
            _obj setVariable [QGVAR(propMade), _made];
            ["placed", ["%1 placed by Zeus: can block walk networks", [typeOf _obj, str _obj] select (typeOf _obj == "")]] call FUNC(debugLog);
        };
        private _keep = !isNull _obj && {!_placed} && {_now - _made < 20};
        if (GVAR(debug) && {!_keep} && {!_placed} && {!isNull _obj}) then {
            private _n = (GVAR(clutter) getOrDefault [typeOf _obj, 0]) + 1;
            GVAR(clutter) set [typeOf _obj, _n];
            if (_n == 1 || {_n % 25 == 0}) then {["clutter", ["%1 not placed by Zeus, doesn't block (%2 so far)", typeOf _obj, _n]] call FUNC(debugLog)};
        };
        _keep
    };
};

if (!GVAR(dynamicBlock)) exitWith {
    if (GVAR(blockers) isNotEqualTo []) then {
        GVAR(blockers) = [];
        {_y set ["objBlock", createHashMap]} forEach GVAR(areas);
    };
};
if (count GVAR(areas) == 0) exitWith {};

// What can block: vehicles (wrecks too) and props Zeus placed after the start.
private _objs = (entities [["LandVehicle", "Air", "Ship", "StaticWeapon"], [], false, false]) + GVAR(dynProps);
private _list = [];
{
    private _obj = _x;
    if (isNull _obj || {!isNull attachedTo _obj} || {!isNull ropeAttachedTo _obj}) then {continue};
    private _c = getPosASL _obj;
    private _in = false;
    {
        if ((_c distance2D (_y get "center")) < (_y get "radius") + 10) exitWith {_in = true};
    } forEach GVAR(areas);
    if (!_in) then {continue};
    // Part of a walk network: it was there when Zeus scanned (and hasn't moved since).
    if ((_obj getVariable [QGVAR(inScan), [0, 0, -1e6]]) distance _c < 0.5) then {continue};
    (boundingBoxReal _obj) params ["_mins", "_maxs", "_r"];
    if ((((_maxs select 0) - (_mins select 0)) max ((_maxs select 1) - (_mins select 1))) < 0.6) then {continue};
    if (((_maxs select 2) - (_mins select 2)) < 0.35) then {continue};
    // Room sized pieces (hallways, buildings) are hollow: only their real walls block.
    private _hollow = !(_obj isKindOf "AllVehicles") && {(_maxs select 2) - (_mins select 2) >= 2}
        && {((_maxs select 0) - (_mins select 0)) max ((_maxs select 1) - (_mins select 1)) >= 3};
    _list pushBack [_obj, _c, _r, _mins, _maxs, _hollow];
} forEach _objs;
GVAR(blockers) = _list;

{
    private _area = _y;
    private _areaId = _x;
    if !(_area getOrDefault ["ready", true]) then {continue};
    private _pos = _area get "pos";
    private _edges = _area get "edges";
    private _cells = _area get "cells";
    private _center = _area get "center";
    private _rad = _area get "radius";
    private _mine = _list select {((_x select 1) distance2D _center) < _rad + 10};
    private _new = createHashMap;
    private _cutBy = createHashMap; // class -> true (debug log)
    {
        _x params ["_obj", "_c", "_r"];
        // Spots near it (links reach about one spot further).
        private _near = createHashMap;
        private _n = ceil (_r + 3.5);
        private _cz = _c select 2;
        for "_dx" from -_n to _n do {
            for "_dy" from -_n to _n do {
                {
                    if (abs ((_x select 2) - _cz) < _r + 2) then {_near set [_x select 3, true]};
                } forEach (_cells getOrDefault [[floor (_c select 0) + _dx, floor (_c select 1) + _dy], []]);
            };
        };
        private _one = [_x];
        {
            private _s = _x;
            private _ps = _pos select _s;
            {
                _x params ["_nb", "", "_type", ["_extra", []], ["_via", []]];
                // (A door of the piece itself isn't a wall.)
                if (_type == EDGE_DOOR && {(_extra param [0, objNull]) isEqualTo _obj}) then {continue};
                if (_type == EDGE_WALK || {_type == EDGE_DOOR}) then {
                    if ([_s, _nb] in _new) then {continue};
                    private _pts = [_ps];
                    if (_via isNotEqualTo []) then {_pts append _via};
                    _pts pushBack (_pos select _nb);
                    private _hit = false;
                    for "_k" from 0 to (count _pts - 2) do {
                        if (!_hit && {[_pts select _k, _pts select (_k + 1), _one] call FUNC(segBlocked)}) then {_hit = true};
                    };
                    if (_hit) then {
                        _cutBy set [typeOf _obj, true];
                        _new set [[_s, _nb], true];
                        _new set [[_nb, _s], true];
                    };
                };
            } forEach (_edges select _s);
        } forEach (keys _near);
    } forEach _mine;

    private _old = _area getOrDefault ["objBlock", createHashMap];
    private _changed = count _old != count _new || {(keys _new) findIf {!(_x in _old)} != -1};
    _area set ["objBlock", _new];
    if (_changed) then {_area set ["losCache", createHashMap]; _area set ["reachCache", []]};
    if (_changed) then {
        ["placed", ["network %1: %2 link(s) cut now, by %3 (%4 vehicle(s)/prop(s) near)", _areaId, (count _new) / 2, keys _cutBy, count _mine]] call FUNC(debugLog);
        // Groups whose route runs through a cut link plan again.
        {
            private _st = _x getVariable QGVAR(state);
            if (!isNil "_st" && {(_st getOrDefault ["areaId", -1]) isEqualTo _areaId} && {(_st get "task") in ["MOVE", "DEFEND"]}) then {
                private _path = _st getOrDefault ["path", []];
                private _wp = _st getOrDefault ["wp", 0];
                private _cut = false;
                for "_k" from (_wp max 0) to (count _path - 1) do {
                    (_path select _k) params ["", "", "", ["_node", -1], ["_prev", -1]];
                    if (!_cut && {[_prev, _node] in _new}) then {_cut = true};
                };
                if (_cut) then {
                    _st set ["path", []];
                    _st set ["needPlan", true];
                    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 %2: route blocked by a vehicle or prop, planning again", CBA_missionTime toFixed 1, groupId _x]};
                };
            };
        } forEach (GVAR(groups) select {!isNull _x});
    };
} forEach GVAR(areas);
