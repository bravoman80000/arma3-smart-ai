#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Group task "PATROL": one frame. Called from groupTick and runs in its scope (uses its
 * _group, _state, _leader, _lu, _now, _pace, _reacting, _fighting, _fnc_walk,
 * _fnc_failed, _fnc_sweep, and sets its _status).
 */
_status = "Patrolling";
if ([] call _fnc_sweep) then {
    // Round done: a fresh random set of spots.
    (_state get "patrol") params ["_center", "_radius"];
    [_state, _leader, _center, _radius, 0.35] call FUNC(setupClear);
};
