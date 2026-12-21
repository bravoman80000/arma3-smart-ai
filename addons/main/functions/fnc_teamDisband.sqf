#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: a team's job is over. Its men go back to their own groups (if those are
 * gone, they stay together as a normal walked group).
 *
 * Arguments:
 * 0: Team <GROUP>
 * 1: Why (debug log) <STRING>
 */
params ["_team", ["_why", ""]];

GVAR(teams) = GVAR(teams) - [_team, grpNull];
if (isNull _team) exitWith {};
private _t = _team getVariable QGVAR(team);
if (isNil "_t") exitWith {};
_team setVariable [QGVAR(team), nil];
_team setVariable [QGVAR(intentLabel), nil];
private _men = (units _team) select {alive _x};
private _back = 0;
{
    private _h = _x getVariable [QGVAR(home), []];
    _x setVariable [QGVAR(home), nil];
    if (_h isNotEqualTo []) then {
        _h params ["_home", "_del"];
        if (!isNull _home && {side _home == side _team}) then {
            [_x] joinSilent _home;
            _back = _back + 1;
            if ((units _home) findIf {alive _x} != -1) then {_home deleteGroupWhenEmpty _del};
        };
    };
} forEach _men;
// Whoever is left: a normal walked group again.
private _st = _team getVariable QGVAR(state);
if (!isNil "_st" && {(units _team) findIf {alive _x} != -1}) then {
    [_team, "HOLD", [], true] call FUNC(order);
    _st set ["stayPut", false];
    _st set ["auto", true];
};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 (%3) over: %4; %5 of %6 men back to their groups", CBA_missionTime toFixed 1, groupId _team, _t get "job", _why, _back, count _men]};
