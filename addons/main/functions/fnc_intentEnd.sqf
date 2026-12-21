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
        if (alive _x && {!(_it getOrDefault ["scripted", false])}) then {
            if (local _x) then {_x doFollow _leader} else {[_x, _leader] remoteExec ["doFollow", _x]};
        };
    };
} forEach units _group;
// Walked by TrueNavMesh: the men who went rejoin the group (it walks them back as
// followers), and the group stands by again.
if (_it getOrDefault ["scripted", false]) then {
    private _alive = !isNull _group && {(units _group) findIf {alive _x} != -1};
    // Lost him (not killed): the men who went search the rooms around where he was last,
    // then rejoin (returnToBase).
    private _search = GVAR(searchAfter) && {(_it getOrDefault ["why", ""]) in ["enemy gone or forgotten", "enemy not seen or heard for 2 min"]}
        && {alive (_it get "enemy")};
    private _P = _it get "P";
    {
        private _cg = _x;
        if (!isNull _cg) then {
            _cg setVariable [QGVAR(intentParent), nil];
            if (_alive && {_search} && {(units _cg) findIf {alive _x} != -1}) then {
                _cg setVariable [QGVAR(parent), _group];
                [_cg, "CLEAR", [_P, 12], true] call FUNC(order);
                continue;
            };
            if (_alive) then {
                private _men = (units _cg) select {alive _x};
                [_cg] call FUNC(unmake);
                _men joinSilent _group;
            };
        };
    } forEach (_it getOrDefault ["children", []]);
    {
        _x setVariable [QGVAR(intentChild), nil];
        _x setVariable [QGVAR(intentSent), nil];
        _x setVariable [QGVAR(intentGoal), nil];
    } forEach ((_it get "goers") apply {_x select 0});
    private _st = _group getVariable QGVAR(state);
    if (_alive && {!isNil "_st"} && {(_st get "task") in ["HOLD", "MOVE"]} && {_st getOrDefault ["reacting", false]}) then {
        if (_search && {_it get "whole"}) then {
            [_group, "CLEAR", [_P, 12], true] call FUNC(order);
        } else {
            [_group, "HOLD", [], true] call FUNC(order);
            _st set ["stayPut", false];
        };
    };
    if (_search && {GVAR(debug)}) then {diag_log format ["[TrueNavMesh] %1 Reach fight %2: lost him, searching around %3", CBA_missionTime toFixed 1, groupId _group, _P apply {round _x}]};
};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Reach fight ended: %2 (%3)", CBA_missionTime toFixed 1, groupId _group, _it getOrDefault ["why", "?"]]};
