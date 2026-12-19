#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Splits a few men off a group to go and check out a contact. They search around it
 * and rejoin their group when done (see returnToBase).
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Men to send <ARRAY>
 * 2: Where the contact was ASL <ARRAY>
 */
params ["_group", "_team", "_pos"];

if (_team isEqualTo []) exitWith {};
private _new = createGroup [side _group, true];
_team joinSilent _new;
_new setGroupIdGlobal [format ["%1 (investigating)", groupId _group]];
_new setVariable [QGVAR(parent), _group];
// Back to the group's state after the search: copy its leash so they don't wander off.
[_new, "CLEAR", [_pos, 12], true] call FUNC(order);
private _state = _new getVariable QGVAR(state);
private _pstate = _group getVariable QGVAR(state);
if (!isNil "_state" && {!isNil "_pstate"}) then {
    _state set ["leash", _pstate getOrDefault ["leash", []]];
    _state set ["base", []];
    // The group doesn't search itself afterwards: the investigators did.
    _pstate set ["defendLosses", true];
};
