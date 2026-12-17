#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus dialog for a clear order with a chosen radius.
 *
 * Arguments:
 * 0: Groups <ARRAY>
 * 1: Centre ASL <ARRAY>
 */
params ["_groups", "_position"];
["Clear area", "The group searches every spot it can reach inside this radius, room by room.", 15, _groups, _position, "CLEAR"] call FUNC(radiusDialog);
