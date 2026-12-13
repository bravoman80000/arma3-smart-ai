#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Prepares a clear order: scans if needed, then lists every network point in the
 * area the group can actually reach. The group visits spots until it has seen them all.
 *
 * Arguments:
 * 0: Group state <HASHMAP>
 * 1: Leader <OBJECT>
 * 2: Centre ASL <ARRAY>
 * 3: Radius <NUMBER>
 * 4: Share of the spots to visit, 1 = all (patrols take a random part each round) <NUMBER> (default: 1)
 */
params ["_state", "_leader", "_center", "_radius", ["_share", 1]];

_state set ["sweepSpec", [_center, _radius, _share]];
private _id = (_state getOrDefault ["planId", 0]) + 1;
_state set ["planId", _id];
_state set ["planning", true];
_state set ["planFail", ""];

[_state, getPosASL _leader, _center, _radius, _id, _share] spawn {
    params ["_state", "_from", "_center", "_radius", "_id", "_share"];
    private _area = [_from, _center] call FUNC(requestArea);
    private _fail = "";
    private _pending = createHashMap;
    if (count _area == 0) then {
        _fail = ["no walk network here: scan it from Zeus (Smart AI > Scan area here)", "too far for one scan"] select GVAR(autoScan);
    } else {
        private _timeout = time + 180;
        waitUntil {sleep 0.2; (_area get "ready") || {(_state get "planId") != _id} || {time > _timeout}};
        if ((_state get "planId") != _id) exitWith {};
        if !(_area get "ready") exitWith {_fail = "scan timed out"};
        private _start = [_area, _from] call FUNC(nearestNode);
        if (_start < 0) exitWith {_fail = "no walkable spot there"};

        // Flood fill: what can be reached at all
        private _pos = _area get "pos";
        private _edges = _area get "edges";
        private _skip = _state getOrDefault ["skip", []];
        private _seen = createHashMapFromArray [[_start, true]];
        private _queue = [_start];
        private _qi = 0;
        while {_qi < count _queue} do {
            private _n = _queue select _qi;
            _qi = _qi + 1;
            {
                _x params ["_to", "", "_type"];
                if (!(_to in _seen) && {!(_type in _skip)}) then {
                    _seen set [_to, true];
                    _queue pushBack _to;
                };
            } forEach (_edges select _n);
        };
        {
            private _p = _pos select _x;
            if (_p distance2D _center <= _radius && {abs ((_p select 2) - (_center select 2)) < 12} && {_share >= 1 || {random 1 < _share}}) then {
                _pending set [_x, true];
            };
        } forEach _queue;
        if (count _pending == 0) then {_fail = "nothing reachable to clear"};
    };
    if ((_state get "planId") == _id) then {
        _state set ["pending", _pending];
        _state set ["total", count _pending];
        _state set ["clearArea", _area getOrDefault ["id", -1]];
        _state set ["seenOff", 0];
        _state set ["planFail", _fail];
        _state set ["planning", false];
    };
};
