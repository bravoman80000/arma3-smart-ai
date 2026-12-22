#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * One frame of a man stepping aside for a friendly team (see askAside): off its way, wait
 * until it's past (10 s at most), then back to where he stood.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Frame time <NUMBER>
 *
 * Return Value:
 * Walking (nothing else moves him, he doesn't stop to fight) <BOOL>
 */
params ["_unit", "_u", "_dt"];

private _now = CBA_missionTime;
private _aside = _u get "aside";
_aside params ["_phase", "_to", "_back", "_for", "_until", "_routed"];
private _group = group _unit;
private _state = _group getVariable [QGVAR(state), createHashMap];

if (_phase == "WAIT") exitWith {
    if ((_u getOrDefault ["mode", ""]) == "MOVE") then {[_unit, _u] call FUNC(stand)};
    if (_now < _until && {_now < (_aside param [6, 0]) || {([units _for, [leader _for]] select (_for == _group)) findIf {alive _x && {((getPosASL _x) distance _back) < 5}} != -1}}) exitWith {false};
    if (_unit == leader _group && {(_state getOrDefault ["task", ""]) in ["HOLD", "DEFEND"]}) then {
        _u set ["aside", ["BACK", _back, _back, _for, _now + 8, _routed]];
        if (_routed) then {[_u, getPosASL _unit, _back, _state getOrDefault ["skip", []]] call FUNC(planPath)};
    } else {
        // Followers find their place in the group again by themselves; a leader on his way
        // carries on.
        _u deleteAt "aside";
        _u set ["path", []];
        _u set ["trailId", -1];
        _u set ["watching", false];
        if (_unit == leader _group && {(_state getOrDefault ["path", []]) isNotEqualTo []}) then {_state set ["path", []]; _state set ["needPlan", true]};
    };
    ["aside", ["%1 (%2): %3 is past, back to where he was", _unit, groupId _group, groupId _for]] call FUNC(debugLog);
    false
};

// OUT or BACK
private _done = _now > _until;
if (!_done) then {
    if (_routed) then {
        if (_u getOrDefault ["planning", false]) exitWith {[_unit, _u] call FUNC(stand)};
        if ((_u getOrDefault ["path", []]) isEqualTo []) exitWith {_done = true};
        _done = ([_unit, _u, _u, "RUN", _dt] call FUNC(walkPath)) in ["DONE", "STUCK", "BLOCKED"];
    } else {
        _done = ([_unit, _u, _to, ["RUN", "WALK"] select (_phase == "BACK"), _dt] call FUNC(moveToward)) != 0;
    };
};
if (!_done) exitWith {true};
[_unit, _u] call FUNC(stand);
if (_routed) then {_u set ["path", []]};
_u set ["watching", false];
if (_phase == "OUT") then {
    _u set ["aside", ["WAIT", _to, _back, _for, _now + 10, _routed, _now + 1.5]];
} else {
    _u deleteAt "aside";
};
true
