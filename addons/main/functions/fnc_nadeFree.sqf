#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit: may this man throw one now? One throw per team (group) every 45 s, and
 * one per side at the same contact (within 30 m) every 20 s. Breaching (stacking up and
 * clearing) is free.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * [may throw, breaching or no limit: his last one too] <ARRAY>
 */
params ["_unit"];

private _group = group _unit;
if (!GVAR(grenadeLimit) || {"entry" in (_group getVariable [QGVAR(state), createHashMap])}) exitWith {[true, true]};
private _now = CBA_missionTime;
private _p = getPosASL _unit;
private _side = side _group;
[
    _now - (_group getVariable [QGVAR(nadeT), -1e9]) > 45
    && {GVAR(sideNades) findIf {(_x select 0) == _side && {_now - (_x select 2) < 20} && {((_x select 1) distance _p) < 30}} == -1},
    false
]
