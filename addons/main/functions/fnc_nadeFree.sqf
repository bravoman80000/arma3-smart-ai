#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit: what may this man's team throw now?
 *  - Frags: one per team (group) every 45 s, and one per side at the same contact (within
 *    30 m) every 20 s.
 *  - Flashbangs: one per team every 20 s, one per side at the same contact every 10 s.
 * A team going through a door gets one for that door, whatever it threw before.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * 0 nothing, 1 a flashbang, 2 a frag too <NUMBER>
 */
params ["_unit"];

private _group = group _unit;
private _entry = (_group getVariable [QGVAR(state), createHashMap]) getOrDefault ["entry", createHashMap];
private _now = CBA_missionTime;
private _last = _group getVariable [QGVAR(nadeT), -1e9];
private _lastFrag = _group getVariable [QGVAR(fragT), -1e9];
// (Limit off: still not one after another.)
if (!GVAR(grenadeLimit)) exitWith {[0, 2] select (_now - _last > 10)};
if (count _entry > 0) exitWith {[0, 2] select (_last < (_entry getOrDefault ["began", _now]))};
private _p = getPosASL _unit;
private _side = side _group;
private _near = GVAR(sideNades) select {(_x select 0) == _side && {((_x select 1) distance _p) < 30}};
if (_now - _last < 20 || {_near findIf {_now - (_x select 2) < 10} != -1}) exitWith {0};
if (_now - _lastFrag < 45 || {_near findIf {_x select 3 && {_now - (_x select 2) < 20}} != -1}) exitWith {1};
2
