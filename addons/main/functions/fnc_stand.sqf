#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Stops a smart unit where he is. He aims and turns by himself again.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 */
params ["_unit", "_u"];

if ((_u get "mode") == "MOVE") then {
    if (_u getOrDefault ["direct", false]) then {
        _unit disableAI "PATH";
        doStop _unit;
    } else {
        _unit playMoveNow ([_unit, "STOP"] call FUNC(moveAnim));
        _unit enableAI "ANIM";
    };
};
_u set ["mode", "STAND"];
_u set ["anim", ""];
