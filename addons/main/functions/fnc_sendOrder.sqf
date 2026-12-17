#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Sends orders to the server from any machine.
 *
 * Arguments:
 * 0: Groups <ARRAY>
 * 1: Order <STRING>
 * 2: Arguments <ARRAY>
 */
params ["_groups", "_task", ["_args", []]];
{[QGVAR(order), [_x, _task, _args]] call CBA_fnc_serverEvent} forEach _groups;
