#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Who of his own would a grenade at this spot hit? Friendlies (himself too) in the blast, or
 * about to walk into it. Behind a wall from it, 4 m off or more, is fine.
 *
 * Arguments:
 * 0: Thrower <OBJECT>
 * 1: Spot on the floor ASL <ARRAY>
 * 2: How far to stay clear (m) <NUMBER>
 *
 * Return Value:
 * First one found, or objNull <OBJECT>
 */
params ["_unit", "_spot", "_radius"];

private _side = side group _unit;
private _from = getPosASL _unit;
private _chest = _spot vectorAdd [0, 0, 0.4];
// (A flat toss skids on: up to 4 m further counts as well, or up to the wall there.)
private _on = _chest vectorAdd ((vectorNormalized [(_spot select 0) - (_from select 0), (_spot select 1) - (_from select 1), 0]) vectorMultiply 4);
private _wall = [_chest, _on, 1] call FUNC(rayHits);
if (_wall isNotEqualTo []) then {_on = _chest vectorAdd ((((_wall select 0) select 0) vectorDiff _chest) vectorMultiply 0.8)};
private _men = (ASLToAGL _spot) nearEntities ["CAManBase", _radius + 19];
private _i = _men findIf {
    alive _x && {(_side getFriend side group _x) >= 0.6} && {
        private _p = getPosASL _x;
        private _then = _p vectorAdd ((velocity _x) vectorMultiply 3);
        private _aim = aimPos _x;
        [_chest, _on] findIf {
            private _near = (_p distance _x) min (_then distance _x);
            _near < (4 min _radius) || {_near < _radius && {([_x, _aim] call FUNC(rayHits)) isEqualTo []}}
        } != -1
    }
};
if (_i == -1) then {objNull} else {_men select _i}
