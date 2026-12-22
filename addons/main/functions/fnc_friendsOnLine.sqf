#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Any friendly (AI or player) between a man and a point, close to the straight line?
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Point ASL <ARRAY>
 * 2: How close to the line counts (m) <NUMBER>
 *
 * Return Value:
 * Someone's in the way <BOOL>
 */
params ["_unit", "_to", "_width"];
private _from = eyePos _unit;
private _len = _from distance _to;
if (_len < 0.5) exitWith {false};
private _dir = _from vectorFromTo _to;
private _side = side group _unit;
((_unit nearEntities ["CAManBase", _len]) findIf {
    _x != _unit && {alive _x} && {(_side getFriend side group _x) >= 0.6} && {
        // (Chest and head: either one near the line.)
        [aimPos _x, eyePos _x] findIf {
            private _rel = _x vectorDiff _from;
            private _along = _rel vectorDotProduct _dir;
            _along > 0.4 && {_along < _len} && {vectorMagnitude (_rel vectorDiff (_dir vectorMultiply _along)) < _width}
        } != -1
    }
}) != -1
