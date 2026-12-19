#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Group task "DEFEND": one frame. Called from groupTick and runs in its scope (uses its
 * _group, _state, _leader, _lu, _now, _pace, _reacting, _fighting, _fnc_walk,
 * _fnc_failed, _fnc_sweep, and sets its _status).
 */
if (_state get "needPlan") exitWith {
    _state set ["needPlan", false];
    [_state, getPosASL _leader, _state get "dest", _state get "skip", false, false] call FUNC(planPath);
    _status = "Taking positions";
};
private _threat = _state get "threat";
// More losses nearby keep the group dug in longer.
if (_now >= (_state getOrDefault ["nextLossCheck", 0])) then {
    _state set ["nextLossCheck", _now + 2];
    private _l = [side _group, getPosASL _leader] call FUNC(recentLosses);
    if ((_l select 0) > (_state getOrDefault ["losses", 0])) then {
        _state set ["losses", _l select 0];
        _state set ["defendUntil", _now + GVAR(defendTime)];
    };
};
if (([] call _fnc_walk) == "DONE") then {
    if ((_lu get "mode") != "STAND") then {[_leader, _lu] call FUNC(stand)};
    if !(_lu getOrDefault ["watching", false]) then {
        _lu set ["watching", true];
        _leader doWatch (ASLToAGL (_threat vectorAdd [0, 0, 1.2]));
    };
};
_status = "Defending";
if (_now > (_state get "defendUntil")) then {
    // Quiet for a while: a careful search where the threat was (if it was only
    // heard), or back to what they were doing (if men died: don't walk into it).
    if (!(_state getOrDefault ["defendLosses", false]) && {(_leader distance _threat) < GVAR(huntRange)}) then {
        [_group, "CLEAR", [_threat, 12], true] call FUNC(order);
    } else {
        [_group] call FUNC(returnToBase);
    };
};
