#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * The smallest scanned (or scanning) area that holds all the given positions.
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
    if (_r < _bestR && {_points findIf {_x distance2D _c > _r} == -1}) then {
        _best = _area;
        _bestR = _r;
    };
} forEach GVAR(areas);
_best
