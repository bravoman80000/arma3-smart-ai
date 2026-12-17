#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The smallest scanned (or scanning) area that holds all the given positions.
 * A network baked in the editor wins over scans.
 *
 * Arguments:
 * 0: Positions <ARRAY>
 *
 * Return Value:
 * Area, or an empty hashmap <HASHMAP>
 */
params ["_points"];

private _best = createHashMap;
private _bestR = 1e9;
{
    private _area = _y;
    private _c = _area get "center";
    private _r = (_area get "radius") - 1;
    if (_area getOrDefault ["baked", false]) then {_r = _r - 1000};
    // Joined baked networks are made of several circles: every point must be in one of them.
    private _parts = _area getOrDefault ["parts", [[_c, _area get "radius"]]];
    if (_r < _bestR && {_points findIf {private _p = _x; _parts findIf {_p distance2D (_x select 0) <= (_x select 1) - 1} == -1} == -1}) then {
        _best = _area;
        _bestR = _r;
    };
} forEach GVAR(areas);
_best
