#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit: may this man's team throw one now? One throw per team (group) every 45 s,
 * and one per side at the same contact (within 30 m) every 20 s. A team going through a
 * door gets one for that door, whatever it threw before.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * May throw <BOOL>
 */
params ["_unit"];

private _group = group _unit;
private _entry = (_group getVariable [QGVAR(state), createHashMap]) getOrDefault ["entry", createHashMap];
private _now = CBA_missionTime;
private _last = _group getVariable [QGVAR(nadeT), -1e9];
// (Limit off: still not one after another.)
if (!GVAR(grenadeLimit)) exitWith {_now - _last > 10};
if (count _entry > 0) exitWith {_last < (_entry getOrDefault ["began", _now])};
private _p = getPosASL _unit;
private _side = side _group;
_now - _last > 45
    && {GVAR(sideNades) findIf {(_x select 0) == _side && {_now - (_x select 2) < 20} && {((_x select 1) distance _p) < 30}} == -1}
