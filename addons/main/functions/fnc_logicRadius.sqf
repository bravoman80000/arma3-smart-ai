#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The radius of the circle around a Walk Network logic's baked volume (see logicBox):
 * what the network covers at mission start, for finding and joining networks.
 *
 * Arguments:
 * 0: Walk Network logic (editor entity) <OBJECT>
 *
 * Return Value:
 * Radius (m) <NUMBER>
 */
params ["_logic"];

([_logic] call FUNC(logicBox)) params ["_a", "_b", "", "_rect"];
[_a max _b, sqrt (_a * _a + _b * _b)] select _rect
