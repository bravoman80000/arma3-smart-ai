#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Lines to draw a walk network with. A link that goes from one spot to the next around a
 * corner is drawn the way men walk it, through the points where the two patches of floor
 * meet, not straight through the wall between.
 *
 * Arguments:
 * 0: Spots <ARRAY>
 * 1: Links of each spot: [to, cost, type, extra, [point, point] or []] <ARRAY>
 *
 * Return Value:
 * [points (the spots first), flat lines [from, to, type, ...]] <ARRAY>
 */
params ["_spots", "_edges"];

private _pos = +_spots;
private _lines = [];
{
    private _i = _forEachIndex;
    private _a = _spots select _i;
    {
        _x params ["_j", "", "_type", "", ["_via", []]];
        // Two-way links once.
        if (_j < _i && {!(_type in [EDGE_CLIMB, EDGE_DROP, EDGE_JUMP, EDGE_LIFT])}) then {continue};
        private _from = _i;
        if (_type in [EDGE_WALK, EDGE_DOOR]) then {
            private _dir = (_spots select _j) vectorDiff _a;
            private _len = (vectorMagnitude _dir) max 0.01;
            {
                // Only where it bends (fewer lines to draw).
                if ((vectorMagnitude ((_x vectorDiff _a) vectorCrossProduct _dir)) / _len > 0.3) then {
                    private _k = _pos pushBack _x;
                    _lines append [_from, _k, _type];
                    _from = _k;
                };
            } forEach _via;
        };
        _lines append [_from, _j, _type];
    } forEach _x;
} forEach _edges;
[_pos, _lines]
