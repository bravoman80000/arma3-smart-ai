#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: a group stops being a team (left the walk networks, joined another team,
 * squad brain switched off). Switched off, its men go back to the groups they came from
 * (if those are gone, they stay together as a normal walked group).
 *
 * Arguments:
 * 0: Team <GROUP>
 * 1: Why (debug log) <STRING>
 * 2: Men go back to their own groups <BOOL> (default: false)
 */
params ["_team", ["_why", ""], ["_home", false]];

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
    if (_home) then {_x setVariable [QGVAR(home), nil]};
    if (_home && {_h isNotEqualTo []}) then {
        _h params ["_g", "_del"];
        if (!isNull _g && {_g != _team} && {side _g == side _team}) then {
            [_x] joinSilent _g;
            _back = _back + 1;
            _g deleteGroupWhenEmpty _del;
        };
    };
} forEach _men;
// Whoever is left: a normal walked group.
private _st = _team getVariable QGVAR(state);
if (!isNil "_st" && {(units _team) findIf {alive _x} != -1} && {_st getOrDefault ["reacting", false]}) then {
    [_team, "HOLD", [], true] call FUNC(order);
    _st set ["stayPut", false];
    _st set ["auto", true];
};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: %2 no longer a team (%3): %4%5", CBA_missionTime toFixed 1, groupId _team, _t get "job", _why, ["", format ["; %1 of %2 men back to their groups", _back, count _men]] select _home]};
