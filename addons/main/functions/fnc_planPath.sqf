#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Plans a route in the background and stores it in the holder as "path" with "wp" 0.
 * A newer plan or order cancels an older one.
 *
 * Near: the area is scanned if needed (a small one) and the light network gives the way.
 * Far: the game's own pathfinding takes him most of the way (after first finding the
 * way out if he's inside a structure); the last stretch is planned again on arrival.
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
    private _fail = "";
    private _route = [];
    private _partial = false;
    private _area = createHashMap;

    private _fnc_wait = {
        private _timeout = time + 180;
        waitUntil {sleep 0.2; (_area get "ready") || {(_holder get "planId") != _id} || {time > _timeout}};
        (_area get "ready") && {(_holder get "planId") == _id}
    };

    private _dist = _from distance2D _to;

    // A walk network (baked or scanned) at one end only: the game walks him to the
    // structure's nearest way in (or from its nearest way out), the network does the rest.
    private _fnc_baked = {
        params ["_p"];
        private _a = [[_p]] call FUNC(findArea);
        [createHashMap, _a] select (count _a > 0 && {_a get "ready"})
    };
    private _fnc_door = {
        // Nearest spot on open ground (the way in or out), to a position
        params ["_a", "_near"];
        private _best = -1;
        private _bd = 1e9;
        {
            _x params ["_t", "_o", "_r"];
            private _d = ((_a get "pos") select _forEachIndex) distance2D _near;
            if (_t && {!_r} && {_d < _bd}) then {_bd = _d; _best = _forEachIndex};
        } forEach (_a get "info");
        _best
    };
    // Grav lifts (listed by the gravlift add-on): when the destination is on another walk
    // network, or on open ground, and a lift joins the two sides, go by lift. A plain way in
    // on the ground (a door of the network) wins when it's shorter.
    private _links = missionNamespace getVariable [QGVAR(navLinks), []];
    if (_links isNotEqualTo [] && {!(EDGE_LIFT in _skip)}) then {
        // Which network a point stands on (-1 = none, open ground)
        private _fnc_zone = {
            params ["_p"];
            private _a = [[_p]] call FUNC(findArea);
            if (count _a == 0 || {!(_a get "ready")} || {([_a, _p, 4] call FUNC(nearestNode)) < 0}) then {-1} else {_a get "id"}
        };
        private _zFrom = [_from] call _fnc_zone;
        private _zTo = [_to] call _fnc_zone;
        if (_zFrom isEqualTo _zTo) exitWith {};
        private _best = [];
        private _bestCost = 1e9;
        {
            _x params ["_in", "_out", "_obj"];
            if (isNull _obj) then {continue};
            if !(([_in] call _fnc_zone) isEqualTo _zFrom && {([_out] call _fnc_zone) isEqualTo _zTo}) then {continue};
            private _c = (_from distance _in) + (_out distance _to);
            if (_c < _bestCost) then {_bestCost = _c; _best = _x};
        } forEach _links;
        if (_best isEqualTo []) exitWith {};
        // A walk network at one end only: is its own way in or out on the ground shorter?
        if (_zFrom isEqualTo -1 || {_zTo isEqualTo -1}) then {
            private _net = GVAR(areas) get ([_zFrom, _zTo] select (_zFrom isEqualTo -1));
            private _door = [_net, [_to, _from] select (_zFrom isEqualTo -1)] call _fnc_door;
            if (_door >= 0) then {
                private _dp = (_net get "pos") select _door;
                if ((_from distance2D _dp) + (_dp distance _to) < _bestCost) then {_best = []};
            };
        };
        if (_best isEqualTo []) exitWith {};
        _best params ["_in", "_out", "_obj", ["_radius", 1.5]];
        private _ok = true;
        // To the pad
        private _leg1 = [];
        if (_zFrom isNotEqualTo -1) then {
            private _a = GVAR(areas) get _zFrom;
            private _s = [_a, _from] call FUNC(nearestNode);
            private _g = [_a, _in, 4] call FUNC(nearestNode);
            private _nodes = if (_s < 0 || {_g < 0}) then {[]} else {[_a, _s, _g, _skip] call FUNC(findPath)};
            if (_nodes isEqualTo []) exitWith {_ok = false};
            _leg1 = [_a, _nodes, _from, _in] call FUNC(buildRoute);
            _area = _a;
        };
        if (!_ok) exitWith {};
        // From the exit
        private _leg2 = [[_to, EDGE_WALK, [], -1, -1, 2, 3]];
        if (_zTo isNotEqualTo -1) then {
            private _a = GVAR(areas) get _zTo;
            private _s = [_a, _out, 4] call FUNC(nearestNode);
            private _g = [_a, _to, 5] call FUNC(nearestNode);
            if (_s < 0 || {_g < 0 && {!_closest}}) exitWith {_ok = false};
            private _nodes = [_a, _s, _g, _skip, [[], _to] select _closest] call FUNC(findPath);
            if (_nodes isEqualTo []) exitWith {_ok = false};
            _partial = _g < 0 || {((_nodes select -1) select 0) != _g};
            _leg2 = [_a, _nodes, _out, [_to, []] select _partial] call FUNC(buildRoute);
            _area = _a;
        };
        if (!_ok) exitWith {_partial = false};
        _route = _leg1 + [[_in, EDGE_LIFT, [_out, _radius, _obj], -1, -1, 2, 0.5]] + _leg2;
    };
    if (_route isEqualTo []) then {
    if (count ([[_from, _to]] call FUNC(findArea)) == 0) then {
        private _bTo = [_to] call _fnc_baked;
        private _bFrom = [_from] call _fnc_baked;
        if (count _bTo > 0 && {count _bFrom == 0}) then {
            private _g = [_bTo, _to, 5] call FUNC(nearestNode);
            private _in = [_bTo, _from] call _fnc_door;
            if (_g < 0 || {_in < 0}) exitWith {};
            private _nodes = [_bTo, _in, _g, _skip, [[], _to] select _closest] call FUNC(findPath);
            if (_nodes isEqualTo []) exitWith {};
            private _inPos = (_bTo get "pos") select _in;
            _partial = ((_nodes select -1) select 0) != _g;
            _route = [[_inPos, EDGE_WALK, [], -1, -1, 2, 2.5]] + ([_bTo, _nodes, _inPos, [_to, []] select _partial] call FUNC(buildRoute));
            _area = _bTo;
        };
        // No network at either end, and the AI don't scan by themselves: plain game movement.
        if (count _bFrom == 0 && {count _bTo == 0}) then {
            _route = [[_to, EDGE_WALK, [], -1, -1, 2, 3]];
        };
        if (count _bFrom > 0 && {count _bTo == 0}) then {
            private _s = [_bFrom, _from] call FUNC(nearestNode);
            private _out = [_bFrom, _to] call _fnc_door;
            // No way out to open ground (a ship, a sealed bunker, a floating composition),
            // or the destination is right by the network (a spot slightly off it, a flanking
            // point inside a wall): go to the spot nearest to it instead of walking off.
            private _near = -1;
            private _nd = 1e9;
            {
                private _d = _x distance _to;
                if (_d < _nd) then {_nd = _d; _near = _forEachIndex};
            } forEach (_bFrom get "pos");
            if (_out < 0 || {_nd < 25}) then {_out = _near};
            if (_s < 0 || {_out < 0}) exitWith {};
            private _nodes = [_bFrom, _s, _out, _skip] call FUNC(findPath);
            if (_nodes isEqualTo []) exitWith {};
            _route = ([_bFrom, _nodes, _from] call FUNC(buildRoute)) + [[_to, EDGE_WALK, [], -1, -1, 2]];
            _area = _bFrom;
        };
    };
    };
    if (_route isEqualTo []) then {
    // Far, unless one walk network holds both ends (a big ship or structure): then it's planned through.
    if ((_dist > FAR_TRIP || {_dist / 2 + 12 > GVAR(maxRadius)}) && {count ([[_from, _to]] call FUNC(findArea)) == 0}) then {
        // Far: inside a structure, first find the way out to open ground.
        if !([_from] call FUNC(outdoors)) then {
            _area = [_from, _from] call FUNC(requestArea);
            if (count _area > 0 && {call _fnc_wait}) then {
                private _s = [_area, _from] call FUNC(nearestNode);
                if (_s < 0) exitWith {};
                private _exits = createHashMap;
                {
                    _x params ["_t", "_o", "_r"];
                    if (_t && {!_r}) then {_exits set [_forEachIndex, true]};
                } forEach (_area get "info");
                if (count _exits == 0) exitWith {};
                private _nodes = [_area, _s, _exits, _skip] call FUNC(findPath);
                if (_nodes isNotEqualTo []) then {_route = [_area, _nodes, _from] call FUNC(buildRoute)};
            };
        };
        // Then the game walks him to the destination's neighbourhood.
        _route pushBack [_to, EDGE_WALK, [], -1, -1, 2];
    } else {
        _area = [_from, _to] call FUNC(requestArea);
        if (count _area == 0) exitWith {
            _route = [[_to, EDGE_WALK, [], -1, -1, 2, 3]];
        };
        if !(call _fnc_wait) exitWith {_fail = ["scan timed out", ""] select ((_holder get "planId") != _id)};
        private _s = [_area, _from] call FUNC(nearestNode);
        private _g = [_area, _to, 5] call FUNC(nearestNode);
        // That was someone else's scan and it doesn't reach: scan what's needed now.
        if (_s < 0 || {_g < 0}) then {
            private _again = [_from, _to] call FUNC(requestArea);
            if (count _again > 0 && {(_again get "id") isNotEqualTo (_area get "id")}) then {
                _area = _again;
                if (call _fnc_wait) then {
                    _s = [_area, _from] call FUNC(nearestNode);
                    _g = [_area, _to, 5] call FUNC(nearestNode);
                };
            };
        };
        if (_s < 0 || {_g < 0 && {!_closest}}) exitWith {_fail = "no walkable spot there"};
        private _nodes = [_area, _s, _g, _skip, [[], _to] select _closest] call FUNC(findPath);
        if (_nodes isEqualTo []) exitWith {_fail = "no route"};
        // Couldn't get all the way: only as close as possible.
        _partial = _g < 0 || {((_nodes select -1) select 0) != _g};
        _route = [_area, _nodes, _from, [_to, []] select _partial] call FUNC(buildRoute);
    };
    };
    if (GVAR(debug)) then {
        private _types = [];
        {_types pushBackUnique (_x param [1, 0])} forEach _route;
        diag_log format ["[TrueNavMesh] %1 Route %2 -> %3: %4", CBA_missionTime toFixed 1, _from apply {round _x}, _to apply {round _x},
            [format ["%1 steps, %2 m, link types %3%4", count _route, round (_from distance _to), _types, ["", ", only partway (as close as it gets)"] select _partial], "FAILED: " + _fail] select (_fail != "")];
    };
    if ((_holder get "planId") == _id) then {
        _holder set ["path", _route];
        _holder set ["wp", [0, 1 min (count _route - 1) max 0] select _moving];
        _holder set ["areaId", _area getOrDefault ["id", _holder getOrDefault ["areaId", -1]]];
        _holder set ["planFail", _fail];
        _holder set ["partial", _partial];
        _holder set ["planning", false];
    };
};
