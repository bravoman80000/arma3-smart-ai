#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Walking distance on the walk network from a spot to every spot within reach (walking
 * and doors only; cut links skipped). Capped, so it stays cheap.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Start spot <NUMBER>
 * 2: Furthest (m) <NUMBER>
 *
 * Return Value:
 * Spot -> metres <HASHMAP>
 */
params ["_area", "_start", "_max"];
if (_start < 0) exitWith {createHashMap};
private _edges = _area get "edges";
private _blocked = _area get "blocked";
private _objBlock = _area getOrDefault ["objBlock", createHashMap];
private _dist = createHashMapFromArray [[_start, 0]];
private _open = [[0, _start]];
private _iter = 0;
while {_open isNotEqualTo [] && {_iter < 400}} do {
    _iter = _iter + 1;
    _open sort true;
    (_open deleteAt 0) params ["_d", "_n"];
    if (_d > (_dist getOrDefault [_n, 1e9])) then {continue};
    {
        _x params ["_m", "_cost", "_type"];
        private _nd = _d + _cost;
        if (_type in [EDGE_WALK, EDGE_DOOR] && {_nd <= _max} && {_nd < (_dist getOrDefault [_m, 1e9])}
            && {!([_n, _m] in _blocked)} && {!([_n, _m] in _objBlock)}
        ) then {
            _dist set [_m, _nd];
            _open pushBack [_nd, _m];
        };
    } forEach (_edges select _n);
};
_dist
