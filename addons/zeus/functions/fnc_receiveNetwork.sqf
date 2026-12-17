#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Stores a walk network for drawing, bucketed by 8 m so only nearby lines are drawn.
 *
 * Arguments:
 * 0: Area id <NUMBER>
 * 1: Node positions ASL <ARRAY>
 * 2: Lines, flat [from, to, type, ...] <ARRAY>
 */
params ["_id", "_pos", "_lines"];

if (!GVAR(showNet)) exitWith {};
private _buckets = createHashMap;
for "_k" from 0 to (count _lines - 1) step 3 do {
    private _a = _pos select (_lines select _k);
    private _key = [floor ((_a select 0) / 8), floor ((_a select 1) / 8)];
    private _list = _buckets getOrDefault [_key, []];
    if (_list isEqualTo []) then {_buckets set [_key, _list]};
    _list pushBack _k;
};
GVAR(net) set [_id, [_pos, _lines, _buckets]];
