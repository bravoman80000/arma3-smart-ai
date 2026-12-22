#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The walk network a man is in (see findArea), remembered for half a second, so the wall
 * guard, the fall guard and the squad brain don't each look it up again.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Area, or an empty hashmap <HASHMAP>
 */
params ["_unit"];

private _p = getPosASL _unit;
(_unit getVariable [QGVAR(inArea), [-1, -1e9, [0, 0, 0], 0]]) params ["_id", "_when", "_at", "_count"];
private _have = CBA_missionTime - _when < 0.45 && {(_p distance _at) < 2} && {_count == count GVAR(areas)};
if (_have && {_id < 0}) exitWith {createHashMap};
if (_have && {_id in GVAR(areas)}) exitWith {GVAR(areas) get _id};
private _area = [[_p]] call FUNC(findArea);
_unit setVariable [QGVAR(inArea), [_area getOrDefault ["id", -1], CBA_missionTime, _p, count GVAR(areas)]];
_area
