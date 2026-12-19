#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server: takes a grav lift away.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 */
params ["_id"];

private _lift = GVAR(lifts) deleteAt _id;
if (isNil "_lift") exitWith {};
private _owner = _lift get "owner";
if (!isNull _owner && {_owner getVariable [QGVAR(made), false]}) then {deleteVehicle _owner};
[_id] call FUNC(refresh);
