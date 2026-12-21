#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Gives a man back the grenades the grenade limit held back (death: they're on his body
 * for looting; let go by TrueNavMesh).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];
private _held = _unit getVariable [QGVAR(nadesHeld), []];
if (_held isEqualTo []) exitWith {};
_unit setVariable [QGVAR(nadesHeld), nil];
{_unit addMagazine _x} forEach _held;
