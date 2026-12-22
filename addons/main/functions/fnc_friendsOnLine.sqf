#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * First friendly found (AI or player) in the way of a shot or throw: close to the straight
 * line from a man's eyes to a point, now or a moment from now the way he's moving, and not
 * behind a wall.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Point ASL <ARRAY>
 * 2: How close to the line counts (m), a little more further out <NUMBER>
 *
 * Return Value:
 * The friendly in the way, or objNull <OBJECT>
 */
params ["_unit", "_to", "_width"];
private _from = eyePos _unit;
private _len = _from distance _to;
if (_len < 0.5) exitWith {objNull};
private _dir = _from vectorFromTo _to;
private _side = side group _unit;
private _men = _unit nearEntities ["CAManBase", _len + 1];
private _i = _men findIf {
    _x != _unit && {alive _x} && {(_side getFriend side group _x) >= 0.6} && {
        private _soon = (velocity _x) vectorMultiply 0.4;
        private _chest = aimPos _x;
        private _head = eyePos _x;
        [_chest, _head, _chest vectorAdd _soon] findIf {
            private _rel = _x vectorDiff _from;
            private _along = _rel vectorDotProduct _dir;
            _along > 0.4 && {_along < _len}
                && {vectorMagnitude (_rel vectorDiff (_dir vectorMultiply _along)) < _width + 0.008 * _along}
        } != -1
            && {([_from, _chest, 1] call FUNC(rayHits)) isEqualTo [] || {([_from, _head, 1] call FUNC(rayHits)) isEqualTo []}}
    }
};
if (_i == -1) then {objNull} else {_men select _i}
