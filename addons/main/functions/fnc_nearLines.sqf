#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The lines of walk networks to draw around a spot, nearest blocks first, up to a number.
 *
 * Arguments:
 * 0: Networks (see lineBuckets) <ARRAY>
 * 1: Spot ASL <ARRAY>
 * 2: Range (m) <NUMBER>
 * 3: Most lines <NUMBER>
 *
 * Return Value:
 * Lines for drawLine3D <ARRAY>
 */
params ["_nets", "_at", "_range", "_most"];

private _near = [];
private _blocks = [];
{
    {
        private _d = _at distance (_x apply {_x * 8 + 4});
        if (_d < _range + 4) then {_near pushBack [_d, _blocks pushBack _y]};
    } forEach _x;
} forEach _nets;
_near sort true;
private _lines = [];
{
    if (count _lines >= _most) exitWith {};
    _lines append (_blocks select (_x select 1));
} forEach _near;
_lines
