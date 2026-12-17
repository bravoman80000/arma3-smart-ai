#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden "Door" module: every prop synced to it (and every prop of the same class) is a
 * door to smart AI, for doors the scan can't recognise by itself.
 *
 * Arguments:
 * 0: Logic <OBJECT>
 * 1: Synced objects <ARRAY>
 * 2: Activated <BOOL>
 */
params ["_logic", "_objects", "_activated"];
if (!isServer || {!_activated}) exitWith {};
{GVAR(doorClasses) set [typeOf _x, true]} forEach (synchronizedObjects _logic);
