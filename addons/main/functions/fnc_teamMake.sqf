#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: puts men together in a temporary team with a job (see brainTick). The
 * men leave their own groups for it and go back when it's over (teamDisband).
 *
 * Arguments:
 * 0: Side <SIDE>
 * 1: Job "ASSAULT", "OVERWATCH" or "HOLD" <STRING>
 * 2: Men: [[unit, area, spot, group], ...] <ARRAY>
 * 3: Enemy <OBJECT>
 * 4: Where he is ASL <ARRAY>
 * 5: Assault team it covers (overwatch) <GROUP>
 * 6: A group that knows about him <GROUP>
 *
 * Return Value:
 * The team <GROUP>
 */
params ["_side", "_job", "_men", "_enemy", "_P", "_buddy", "_knower"];

private _team = createGroup [_side, true];
if (isNull _team) exitWith {grpNull};
GVAR(teamCount) = (missionNamespace getVariable [QGVAR(teamCount), 0]) + 1;
private _units = [];
{
    _x params ["_unit", "", "", "_home"];
    // His own group is kept (even empty) to go back to.
    if (isNil {_unit getVariable QGVAR(home)}) then {
        _unit setVariable [QGVAR(home), [_home, isGroupDeletedWhenEmpty _home]];
        _home deleteGroupWhenEmpty false;
    };
    _units pushBack _unit;
} forEach _men;
// The best soldier leads.
_units = _units apply {[rankId _x, _x]};
_units sort false;
_units = _units apply {_x select 1};
_units joinSilent _team;
_team selectLeader (_units select 0);
_team setGroupIdGlobal [format ["%1 %2", ["Assault", "Overwatch", "Hold"] select (["ASSAULT", "OVERWATCH", "HOLD"] find _job), GVAR(teamCount)]];
// What the men's groups knew, the team knows.
private _ka = (leader _knower) knowsAbout _enemy;
{
    private _h = (_x select 3);
    if (!isNull _h && {alive leader _h}) then {_ka = _ka max ((leader _h) knowsAbout _enemy)};
} forEach _men;
_team reveal [_enemy, _ka max 1];

private _t = createHashMapFromArray [
    ["job", _job], ["enemy", _enemy], ["P", _P], ["buddy", _buddy], ["made", CBA_missionTime],
    ["crumbs", [getPosASL (_units select 0)]], ["sent", []], ["lastSee", -1e9], ["phase", "GO"],
    ["searchUntil", -1], ["lastKnown", CBA_missionTime], ["size", count _units]
];
_team setVariable [QGVAR(team), _t];
[_team, "HOLD", [], true] call FUNC(order);
private _st = _team getVariable QGVAR(state);
if (!isNil "_st") then {_st set ["auto", true]; _st set ["stayPut", false]};
GVAR(teams) pushBackUnique _team;
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain %2: %3 team %4 made (%5 men) for %6 at %7", CBA_missionTime toFixed 1, _side, _job, groupId _team, count _units, _enemy, _P apply {round _x}]};
_team
