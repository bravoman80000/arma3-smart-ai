#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * There's no way through to where the group must go: if something breachable is in
 * the way, someone plants a charge on it (a real ACE charge on a timer when ACE is
 * loaded, so players can disarm it) and the group takes cover until it blows.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Leader <OBJECT>
 * 3: Where the group wants to go, ASL <ARRAY>
 *
 * Return Value:
 * Breach started <BOOL>
 */
params ["_group", "_state", "_leader", "_goal"];

if (!GVAR(breach) || {(_state getOrDefault ["breaches", 0]) >= 3}) exitWith {false};
// Only for a goal on the group's own level: a wall in the way, not a floor or ceiling.
private _lp = getPosASL _leader;
if (abs ((_goal select 2) - (_lp select 2)) > 2 || {(_goal distance2D _lp) < 2}) exitWith {false};

// The obstacle: the first thing between the leader and the goal, close by.
private _eye = eyePos _leader;
private _hits = [_eye, _goal vectorAdd [0, 0, 1], 6] call FUNC(rayHits);
private _hit = [];
private _obj = objNull;
{
    if (isNull _obj && {count _hit == 0}) then {
        private _o = _x select 3;
        if (isNull _o) then {_o = _x select 2};
        if (!isNull _o) then {_hit = _x select 0; _obj = _o};
    };
} forEach _hits;
// Only walls and barriers in front, not floors or ceilings.
if (isNull _obj || {_hit distance _eye > 6} || {abs ((_hit select 2) - (_eye select 2)) > 1.5}) exitWith {false};
private _marked = _obj getVariable [QGVAR(breachable), false];
if (GVAR(breachMarkedOnly) && {!_marked}) exitWith {false};
// Unmarked, only small props (sandbags, barricades, fences, crates), never structure
// pieces like hallways or walls with floors on them.
if (!_marked && {((boundingBoxReal _obj) select 2) > 7}) exitWith {false};
if (_obj getVariable [QGVAR(noBreach), false]) exitWith {false};

// Who carries a charge? Otherwise anyone, if allowed.
private _mags = ["DemoCharge_Remote_Mag", "SatchelCharge_Remote_Mag"];
private _units = (units _group) select {alive _x && {!isPlayer _x} && {!isNil {_x getVariable QGVAR(state)}}};
private _breacher = objNull;
private _mag = "";
{
    private _unit = _x;
    if (isNull _breacher) then {
        private _m = _mags findIf {_x in magazines _unit};
        if (_m >= 0) then {_breacher = _unit; _mag = _mags select _m};
    };
} forEach _units;
if (isNull _breacher && {GVAR(breachAnyone)}) then {_breacher = _leader; _mag = ""};
if (isNull _breacher) exitWith {false};

// Cover: the leader's own footsteps far enough back.
private _safe = [];
private _trail = +(_state get "trail");
reverse _trail;
{
    if (_safe isEqualTo [] && {((_x select 0) distance _hit) >= 25}) then {_safe = _x select 0};
} forEach _trail;
if (_safe isEqualTo []) then {_safe = ((_state get "trail") select 0) select 0};

// Plant from the leader's spot, a little back from the surface.
private _plantAt = _hit vectorAdd ((vectorNormalized (_eye vectorDiff _hit)) vectorMultiply 0.15);

_state set ["breaches", (_state getOrDefault ["breaches", 0]) + 1];
_state set ["breach", createHashMapFromArray [
    ["obj", _obj],
    ["hit", _hit],
    ["plantAt", _plantAt],
    ["spot", getPosASL _leader],
    ["breacher", _breacher],
    ["mag", _mag],
    ["safe", _safe],
    ["phase", "GO"],
    ["t", CBA_missionTime],
    ["resume", [_state get "task", _state getOrDefault ["reacting", false]]]
]];
_state set ["task", "BREACH"];
_state set ["path", []];
_state set ["wp", 0];
private _bu = _breacher getVariable QGVAR(state);
_bu set ["path", []];
_bu set ["wp", 0];
if (_breacher != _leader) then {[_bu, getPosASL _breacher, getPosASL _leader, _state getOrDefault ["skip", []]] call FUNC(planPath)};
[format ["%1: no way through, breaching %2", groupId _group, getText (configOf _obj >> "displayName")]] call FUNC(feedback);
true
