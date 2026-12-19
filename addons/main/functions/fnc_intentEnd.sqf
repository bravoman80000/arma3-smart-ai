#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Reach the fight is over for a group (enemy gone, out of the walk network, a Zeus order):
 * everyone back to the group's own AI.
 *
 * Arguments:
 * 0: Group <GROUP>
 */
params ["_group"];
private _it = _group getVariable QGVAR(intent);
GVAR(intentGroups) = GVAR(intentGroups) - [_group, grpNull];
if (isNil "_it") exitWith {};
_group setVariable [QGVAR(intent), nil];
_group setVariable [QGVAR(intentLabel), nil];
private _leader = leader _group;
{
    if (!isNil {_x getVariable QGVAR(intentGoal)} || {!isNil {_x getVariable QGVAR(intentHold)}}) then {
        _x setVariable [QGVAR(intentGoal), nil];
        _x setVariable [QGVAR(intentHold), nil];
        // (The leader following himself hands him back to his waypoints.)
        if (alive _x) then {
            if (local _x) then {_x doFollow _leader} else {[_x, _leader] remoteExec ["doFollow", _x]};
        };
    };
} forEach units _group;
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight ended: %2 (%3)", CBA_missionTime toFixed 1, groupId _group, _it getOrDefault ["why", "?"]]};
