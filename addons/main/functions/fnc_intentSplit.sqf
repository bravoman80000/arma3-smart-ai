#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Reach the fight, for groups TrueNavMesh walks itself: one man sets off to his spot in a
 * group of his own (so the rest can hold), walks there and holds it, taking cover and
 * peeking. He rejoins his group when it's over (intentEnd).
 *
 * Arguments:
 * 0: His group <GROUP>
 * 1: The man <OBJECT>
 * 2: Where to ASL <ARRAY>
 * 3: The group's reach-the-fight state <HASHMAP>
 */
params ["_group", "_unit", "_spot", "_it"];

private _new = createGroup [side _group, true];
if (isNull _new) exitWith {};
[_unit] joinSilent _new;
_new setGroupIdGlobal [format ["%1 (reaching fight)", groupId _group]];
_new setVariable [QGVAR(intentParent), _group];
_unit setVariable [QGVAR(intentChild), _new];
_unit setVariable [QGVAR(intentSent), _spot];
[_new, "MOVE", [_spot, "RUN"]] call FUNC(order);
private _st = _new getVariable QGVAR(state);
private _pst = _group getVariable QGVAR(state);
if (!isNil "_st" && {!isNil "_pst"}) then {
    _st set ["forced", _pst getOrDefault ["forced", false]];
    _st set ["leash", _pst getOrDefault ["leash", []]];
};
(_it get "children") pushBackUnique _new;
