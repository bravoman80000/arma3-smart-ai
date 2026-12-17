#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Can this unit climb and vault? Yes on the human skeleton, and on any skeleton
 * Advanced Vault System has animations for (OPTRE Spartans with its Spartans Expansion).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * <BOOL>
 */
params ["_unit"];
(([_unit] call FUNC(skeleton)) getOrDefault ["climb", false]) || {([_unit] call FUNC(avsFunction)) != ""}
