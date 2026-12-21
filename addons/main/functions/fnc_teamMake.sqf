#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: puts men together in a new team (see brainTick). Each remembers the group
 * he came from, to go back to if the squad brain is switched off.
 *
 * Arguments:
 * 0: Side <SIDE>
 * 1: Men <ARRAY>
 * 2: The squad it was split off (linked teams work side by side) <GROUP> (default: grpNull)
 *
 * Return Value:
 * The team <GROUP>
 */
params ["_side", "_men", ["_squad", grpNull]];

private _team = createGroup [_side, true];
if (isNull _team) exitWith {grpNull};
GVAR(teamCount) = (missionNamespace getVariable [QGVAR(teamCount), 0]) + 1;
{
    private _home = group _x;
    if (isNil {_x getVariable QGVAR(home)}) then {_x setVariable [QGVAR(home), [_home, isGroupDeletedWhenEmpty _home]]};
} forEach _men;
// The best soldier leads.
private _sorted = [];
{_sorted pushBack [rankId _x, _forEachIndex]} forEach _men;
_sorted sort false;
_men = _sorted apply {_men select (_x select 1)};
_men joinSilent _team;
_team selectLeader (_men select 0);
_team setGroupIdGlobal [format ["Team %1", GVAR(teamCount)]];
[_team, "HOLD", [], true] call FUNC(order);
private _st = _team getVariable QGVAR(state);
if (!isNil "_st") then {_st set ["auto", true]; _st set ["stayPut", false]};
[_team, _squad] call FUNC(teamInit);
_team
