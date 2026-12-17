#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Hands a unit's walking over to TrueNavMesh while his group has an order. Everything
 * else stays with his own AI (vanilla or LAMBS): spotting, aiming, firing, cover,
 * suppression and stance.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];

if (!isNil {_unit getVariable QGVAR(state)}) exitWith {};
_unit setVariable [QGVAR(state), createHashMapFromArray [["mode", "STAND"]]];
_unit setVariable [QGVAR(smartUnit), true, true];
// Only pathing: the game (or LAMBS) still decides cover, suppression, stance and fire.
_unit disableAI "PATH";
if (currentWeapon _unit == secondaryWeapon _unit && {primaryWeapon _unit != ""}) then {
    _unit selectWeapon primaryWeapon _unit;
};
