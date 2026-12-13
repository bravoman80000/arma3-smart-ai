#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Hands a unit's movement over to Smart AI. The engine no longer walks him anywhere;
 * he still aims, turns and shoots by himself when standing.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];

if (!isNil {_unit getVariable QGVAR(state)}) exitWith {};
_unit setVariable [QGVAR(state), createHashMapFromArray [["mode", "STAND"]]];
_unit setVariable [QGVAR(smartUnit), true, true];
{_unit disableAI _x} forEach ["PATH", "COVER", "AUTOCOMBAT", "SUPPRESSION"];
_unit setUnitPos "UP";
if (currentWeapon _unit == secondaryWeapon _unit && {primaryWeapon _unit != ""}) then {
    _unit selectWeapon primaryWeapon _unit;
};
