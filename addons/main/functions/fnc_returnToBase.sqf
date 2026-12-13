#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * After a contact reaction or search: back inside the leash if outside it, then back
 * to patrolling (if that was the standing order) or holding alert.
 *
 * Arguments:
 * 0: Group <GROUP>
 */
params ["_group"];

private _state = _group getVariable QGVAR(state);
private _leash = _state getOrDefault ["leash", []];
private _base = _state getOrDefault ["base", []];

// Made smart automatically: back to normal AI once the job is done.
if (_state getOrDefault ["auto", false]) exitWith {
    [_group] call FUNC(unmake);
    _group setVariable [QGVAR(autoCooldown), CBA_missionTime + 30];
};
if (_leash isNotEqualTo [] && {(leader _group distance2D (_leash select 0)) > (_leash select 1)}) exitWith {
    [_group, "MOVE", [_leash select 0, "WALK"], true] call FUNC(order);
};
if (_base isNotEqualTo []) exitWith {
    _base params ["_task", "_args"];
    [_group, _task, _args] call FUNC(order);
};
[_group, "HOLD", [], true] call FUNC(order);
_state set ["stayPut", false];
