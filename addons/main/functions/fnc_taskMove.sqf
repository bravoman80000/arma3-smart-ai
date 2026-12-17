#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Group task "MOVE": one frame. Called from groupTick and runs in its scope (uses its
 * _group, _state, _leader, _lu, _now, _pace, _reacting, _fighting, _fnc_walk,
 * _fnc_failed, _fnc_sweep, and sets its _status).
 */
if (_state get "needPlan") exitWith {
    _state set ["needPlan", false];
    [_state, getPosASL _leader, _state get "dest", _state get "skip", false, GVAR(breach)] call FUNC(planPath);
    _status = "Planning route";
};
if (([] call _fnc_walk) == "DONE") exitWith {
    // A long trip ends some way short: plan the last stretch from here.
    private _hops = _state getOrDefault ["hops", 0];
    if (_leader distance2D (_state get "dest") > 5 && {_state getOrDefault ["partial", false]}
        && {[_group, _state, _leader, _state get "dest"] call FUNC(startBreach)}) exitWith {
        _status = "Breaching";
    };
    if (_leader distance2D (_state get "dest") > 5 && {!(_state getOrDefault ["partial", false])} && {_hops < 8}) exitWith {
        _state set ["hops", _hops + 1];
        _state set ["needPlan", true];
        _status = "Planning route";
    };
    if (_reacting) then {
        [_group] call FUNC(returnToBase);
    } else {
        _state set ["task", "HOLD"];
    };
    _status = "Arrived";
};
_status = ["Moving", "Running"] select (_pace == "RUN");
