#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Returns a group to the normal game AI.
 *
 * Arguments:
 * 0: Group <GROUP>
 */
params ["_group"];
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Back to normal AI: %2", CBA_missionTime toFixed 1, groupId _group]};

{[_x] call FUNC(restoreUnit)} forEach units _group;
if (!isNull _group) then {
    private _state = _group getVariable QGVAR(state);
    if (!isNil "_state") then {
        _state set ["planId", (_state getOrDefault ["planId", 0]) + 1];
        _state set ["task", "NONE"];
    };
    _group setVariable [QGVAR(state), nil];
    _group setVariable [QGVAR(smart), nil, true];
    _group setVariable [QGVAR(status), nil, true];
    _group setVariable [QGVAR(leash), nil, true];
    _group setVariable [QGVAR(breachSquad), nil, true];
    _group setVariable [QGVAR(guideGoal), nil];
    _group setVariable ["lambs_danger_disableGroupAI", nil, true];
};
GVAR(groups) = GVAR(groups) - [_group];
