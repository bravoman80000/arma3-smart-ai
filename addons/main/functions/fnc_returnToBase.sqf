#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * After an order is done: back to patrolling (if that was the standing order), or back
 * to the group's own AI.
 *
 * Arguments:
 * 0: Group <GROUP>
 */
params ["_group"];

private _state = _group getVariable QGVAR(state);
private _base = _state getOrDefault ["base", []];

if (_base isNotEqualTo []) exitWith {
    _base params ["_task", "_args"];
    [_group, _task, _args] call FUNC(order);
};
[_group, "HOLD", [], true] call FUNC(order);
_state set ["stayPut", false];
