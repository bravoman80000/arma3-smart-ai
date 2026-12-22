#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A walked man's own AI threw a grenade (TrueNavMesh's own throws are made by handThrow).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];

["nade", ["%1 (%2): thrown by the game's own AI, not planned", _unit, groupId group _unit]] call FUNC(debugLog);
