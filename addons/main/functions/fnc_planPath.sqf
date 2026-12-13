#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Plans a route in the background (scanning the area first if needed) and stores it
 * in the holder as "path" with "wp" 0. A newer plan or order cancels an older one.
 *
 * Arguments:
 * 0: Route holder (group or unit state) <HASHMAP>
 * 1: From ASL <ARRAY>
 * 2: To ASL <ARRAY>
 * 3: Link types not to use <ARRAY> (default: [])
 * 4: Skip the start point (the unit kept moving while planning) <BOOL> (default: false)
 * 5: If there's no way there, go as close as possible (with a line of sight if it can) <BOOL> (default: false)
 */
params ["_holder", "_from", "_to", ["_skip", []], ["_moving", false], ["_closest", false]];

private _id = (_holder getOrDefault ["planId", 0]) + 1;
_holder set ["planId", _id];
_holder set ["planning", true];
_holder set ["planFail", ""];

[_holder, _from, _to, _skip, _id, _moving, _closest] spawn {
    params ["_holder", "_from", "_to", "_skip", "_id", "_moving", "_closest"];
    private _area = [_from, _to] call FUNC(requestArea);
    private _fail = "";
    private _route = [];
    if (count _area == 0) then {
        _fail = "too far for one scan";
    } else {
        private _timeout = time + 180;
        waitUntil {sleep 0.2; (_area get "ready") || {(_holder get "planId") != _id} || {time > _timeout}};
        if ((_holder get "planId") == _id) then {
            if !(_area get "ready") exitWith {_fail = "scan timed out"};
            private _s = [_area, _from, 3] call FUNC(nearestNode);
            private _g = [_area, _to, 5] call FUNC(nearestNode);
            if (_s < 0 || {_g < 0 && {!_closest}}) exitWith {_fail = "no walkable spot there"};
            private _nodes = [_area, _s, _g, _skip, [[], _to] select _closest] call FUNC(findPath);
            if (_nodes isEqualTo []) exitWith {_fail = "no route"};
            _route = [_area, _nodes] call FUNC(buildRoute);
        };
    };
    if ((_holder get "planId") == _id) then {
        _holder set ["path", _route];
        _holder set ["wp", [0, 1 min (count _route - 1) max 0] select _moving];
        _holder set ["areaId", _area getOrDefault ["id", -1]];
        _holder set ["planFail", _fail];
        _holder set ["planning", false];
    };
};
