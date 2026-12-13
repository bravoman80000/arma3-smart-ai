#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Turns a node path into waypoints. Straight-ish walking runs are merged into one
 * leg (removing grid zig-zag); doors, climbs, drops and vaults stay as their own steps.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Path from findPath <ARRAY>
 *
 * Return Value:
 * [[posASL, link type, extra, node, previous node], ...] <ARRAY>
 */
params ["_area", "_path"];

private _pos = _area get "pos";
private _tol = (_area get "spacing") * 0.7;
private _count = count _path;

private _route = [];
private _first = (_path select 0) select 0;
_route pushBack [_pos select _first, EDGE_WALK, [], _first, _first];

// Is every node between path indices a and b close to the straight line a-b?
private _fnc_straight = {
    params ["_ia", "_ib"];
    private _pa = _pos select ((_path select _ia) select 0);
    private _pb = _pos select ((_path select _ib) select 0);
    private _ab = _pb vectorDiff _pa;
    private _len2 = (_ab select 0) ^ 2 + (_ab select 1) ^ 2;
    private _ok = true;
    for "_m" from (_ia + 1) to (_ib - 1) do {
        if (_ok) then {
            private _pm = _pos select ((_path select _m) select 0);
            private _am = _pm vectorDiff _pa;
            private _t = if (_len2 > 0) then {(((_am select 0) * (_ab select 0) + (_am select 1) * (_ab select 1)) / _len2) max 0 min 1} else {0};
            private _closest = _pa vectorAdd (_ab vectorMultiply _t);
            if ((_pm distance2D _closest) > _tol || {abs ((_pm select 2) - (_closest select 2)) > 0.4}) then {_ok = false};
        };
    };
    _ok
};

private _anchor = 0;
private _k = 1;
while {_k < _count} do {
    (_path select _k) params ["_node", "_type", "_extra"];
    if (_type != EDGE_WALK) then {
        // Close the walking run before the special step, then add the step itself.
        if (_anchor != _k - 1) then {
            private _prev = (_path select (_k - 1)) select 0;
            _route pushBack [_pos select _prev, EDGE_WALK, [], _prev, (_path select (_k - 2)) select 0];
        };
        _route pushBack [_pos select _node, _type, _extra, _node, (_path select (_k - 1)) select 0];
        _anchor = _k;
    } else {
        if (_k - _anchor > 1 && {!([_anchor, _k] call _fnc_straight)}) then {
            private _prev = (_path select (_k - 1)) select 0;
            _route pushBack [_pos select _prev, EDGE_WALK, [], _prev, (_path select (_k - 2)) select 0];
            _anchor = _k - 1;
        };
    };
    _k = _k + 1;
};

private _last = (_path select (_count - 1)) select 0;
if ((_route select -1) select 3 != _last) then {
    _route pushBack [_pos select _last, EDGE_WALK, [], _last, (_path select ((_count - 2) max 0)) select 0];
};
_route
