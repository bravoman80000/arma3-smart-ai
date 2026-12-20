#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden "Door" module: every prop synced to it (and every prop of the same class) is a
 * door, not a door, or never walked on (its "Synced props are" setting), for props the
 * scan gets wrong.
 *
 * Arguments:
 * 0: Logic <OBJECT>
 * 1: Synced objects <ARRAY>
 * 2: Activated <BOOL>
 */
params ["_logic", "_objects", "_activated"];
if (!isServer || {!_activated}) exitWith {};
private _kind = if (typeOf _logic == QGVAR(avoidModule)) then {2} else {_logic getVariable [QGVAR(doorKind), 0]};
{
    if (_kind == 2) then {
        GVAR(noWalk) set [toLowerANSI typeOf _x, true];
    } else {
        GVAR(doorClasses) set [typeOf _x, _kind == 0];
    };
} forEach (synchronizedObjects _logic);
