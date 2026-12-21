#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: makes a walked group a team (standing by, no job yet). See brainTick.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: The squad it was split off (linked teams work side by side) <GROUP> (default: grpNull)
 */
params ["_team", ["_squad", grpNull]];

if (isNull _team || {!isNil {_team getVariable QGVAR(team)}}) exitWith {};
private _t = createHashMapFromArray [
    ["job", "IDLE"], ["enemy", objNull], ["P", []], ["buddy", grpNull], ["made", CBA_missionTime],
    ["crumbs", [getPosASL leader _team]], ["sent", []], ["lastSee", -1e9], ["searchUntil", -1],
    ["lastKnown", CBA_missionTime], ["squad", _squad], ["settled", -1]
];
_team setVariable [QGVAR(team), _t];
private _st = _team getVariable QGVAR(state);
if (!isNil "_st") then {_st set ["auto", true]};
GVAR(teams) pushBackUnique _team;
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain %2: team %3 (%4 men)%5", CBA_missionTime toFixed 1, side _team, groupId _team, {alive _x} count units _team, ["", format [", split off %1", groupId _squad]] select !isNull _squad]};
