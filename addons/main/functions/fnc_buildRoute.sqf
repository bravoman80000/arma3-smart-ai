#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Turns a spot path into the points a man actually walks: through each crossing
 * (doorway, ledge...) and then pulled tight, so he cuts straight across rooms and only
 * stops where the way really bends. Doors, climbs, drops and vaults stay their own steps.
 * Each walking leg also says whether the game's own walking may do it (open floor).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Path from findPath <ARRAY>
 * 2: Start position ASL (where the man stands) <ARRAY> (default: [])
 * 3: End position ASL (exactly where he should end up) <ARRAY> (default: [])
 *
 * Return Value:
 * [[posASL, link type, extra, spot, previous spot, how, (arrive, parkour)], ...]
 *  how: 0 scripted walking, 1 the game walks it in a straight line
 *  parkour: true on points in a parkour area <ARRAY>
 */
params ["_area", "_path", ["_from", []], ["_to", []]];

private _pos = _area get "pos";
private _info = _area get "info";

// Every point along the way: [pos, type, extra, spot, prev spot]
private _pts = [];
private _first = (_path select 0) select 0;
if (_from isNotEqualTo []) then {_pts pushBack [_from, EDGE_WALK, [], _first, _first]};
_pts pushBack [_pos select _first, EDGE_WALK, [], _first, _first];
for "_k" from 1 to (count _path - 1) do {
    (_path select _k) params ["_node", "_type", "_extra", "_via"];
    private _prev = (_path select (_k - 1)) select 0;
    if (_via isNotEqualTo []) then {
        _via params ["_va", "_vb"];
        if (_type == EDGE_LIFT) then {
            // (A lift's step is its pad: he walks onto it, and it brings him to the exit.)
            _pts pushBack [_va, EDGE_LIFT, _extra, _node, _prev];
            _pts pushBack [_vb, EDGE_WALK, [], _node, _node];
        } else {
            _pts pushBack [_va, EDGE_WALK, [], _prev, _prev];
            _pts pushBack [_vb, _type, _extra, _node, _prev];
        };
        _pts pushBack [_pos select _node, EDGE_WALK, [], _node, _node];
    } else {
        _pts pushBack [_pos select _node, _type, _extra, _node, _prev];
    };
};
if (_to isNotEqualTo []) then {
    private _lastP = (_pts select -1) select 0;
    if (_to distance _lastP > 0.4 && {[_lastP, _to] call FUNC(canWalk)}) then {
        private _last = (_pts select -1) select 3;
        _pts pushBack [_to, EDGE_WALK, [], _last, _last];
    };
};

// Parkour spots: every point is kept (no cutting across the air between beams), and
// the legs are always scripted.
private _fnc_parkour = {(_info select _this) param [3, false]};

// May the game walk a leg through these spots? (Setting) Open floor anywhere: the legs
// are straight and checked clear, and the game's walking looks much less stiff. Outside
// only: open ground outdoors. Never: every leg scripted.
private _fnc_engineOk = {
    params ["_spots"];
    if (_spots findIf {_x call _fnc_parkour} != -1) exitWith {false};
    switch (GVAR(gameWalk)) do {
        case "OPEN": {_spots findIf {!((_info select _x) select 1)} == -1};
        case "OUTSIDE": {_spots findIf {(_info select _x) params ["_t", "_o", "_r"]; !(_t && {_o} && {!_r})} == -1};
        default {false};
    }
};

// Pull tight: from each kept point, skip ahead while the straight line is walkable.
private _route = [];
private _count = count _pts;
private _anchor = 0;
(_pts select 0) params ["_p0", "_t0", "_e0", "_n0", "_pr0"];
_route pushBack [_p0, _t0, _e0, _n0, _pr0, 0];
private _spots = [_n0];
private _k = 1;
while {_k < _count} do {
    (_pts select _k) params ["_p", "_type", "_extra", "_node", "_prev"];
    _spots pushBackUnique _node;
    private _skip = false;
    if (_type == EDGE_WALK && {_k < _count - 1} && {!(_node call _fnc_parkour)}) then {
        private _next = _pts select (_k + 1);
        if ((_next select 1) == EDGE_WALK) then {
            private _pa = (_pts select _anchor) select 0;
            _skip = [_pa, _next select 0] call FUNC(canWalk) && {!([_pa, _next select 0] call FUNC(segBlocked))};
        };
    };
    if (!_skip) then {
        private _how = [0, 1] select (_type == EDGE_WALK && {[_spots] call _fnc_engineOk});
        if (_node call _fnc_parkour) then {
            _route pushBack [_p, _type, _extra, _node, _prev, 0, 15, true];
        } else {
            _route pushBack [_p, _type, _extra, _node, _prev, _how];
        };
        _anchor = _k;
        _spots = [_node];
    };
    _k = _k + 1;
};
_route
