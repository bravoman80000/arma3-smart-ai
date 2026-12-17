#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden "Breachable" module: every object synced to it may be blown by smart AI.
 *
 * Arguments:
 * 0: Logic <OBJECT>
 * 1: Synced objects <ARRAY>
 * 2: Activated <BOOL>
 */
params ["_logic", "_objects", "_activated"];
if (!isServer || {!_activated}) exitWith {};
{_x setVariable [QGVAR(breachable), true, true]} forEach (synchronizedObjects _logic);
