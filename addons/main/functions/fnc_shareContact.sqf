#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A unit under fire calls it out: friendly groups nearby learn where the shooter is.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Shooter <OBJECT>
 * 2: How much they learn (knowsAbout) <NUMBER>
 */
params ["_unit", "_enemy", ["_level", 1.5]];

if (GVAR(shareRange) <= 0 || {isNull _enemy} || {!alive _unit}) exitWith {};
private _group = group _unit;
private _now = CBA_missionTime;
if (_now < (_group getVariable [QGVAR(nextShare), 0])) exitWith {};
_group setVariable [QGVAR(nextShare), _now + 2];
private _side = side _group;
{
    if (_x != _group && {side _x == _side} && {(leader _x) distance _unit < GVAR(shareRange)}) then {
        _x reveal [_enemy, _level];
        [_x, _enemy, getPosASL _enemy, false] call FUNC(noteEnemy);
    };
} forEach allGroups;
