#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: a team is where another team wants to throw a grenade. It falls back out of
 * the blast (far enough, or behind a wall from it) for a few seconds, then carries on.
 *
 * Arguments:
 * 0: Team in the way <GROUP>
 * 1: Where the grenade is to go ASL <ARRAY>
 * 2: How far to stay clear (m) <NUMBER>
 * 3: The team that wants to throw <GROUP>
 *
 * Return Value:
 * Falling back <BOOL>
 */
params ["_team", "_spot", "_radius", "_for"];

private _t = _team getVariable QGVAR(team);
private _st = _team getVariable QGVAR(state);
if (isNil "_t" || {isNil "_st"} || {!local _team} || {"entry" in _st} || {_st getOrDefault ["stayPut", false]}) exitWith {false};
private _now = CBA_missionTime;
if (_now < (_t getOrDefault ["backUntil", -1])) exitWith {true};
if (_now < (_t getOrDefault ["nextBack", -1])) exitWith {false};
private _leader = leader _team;
private _me = getPosASL _leader;
private _area = [_leader] call FUNC(areaOf);
if (count _area == 0) exitWith {false};
private _pos = _area get "pos";
private _near = [];
{
    private _p = _pos select _x;
    private _far = _p distance _spot;
    if (_far > 5) then {_near pushBack [_y + ([0, 4] select (_far < _radius + 2)), _x, _far]};
} forEach ([_area, [_area, _me] call FUNC(spotAt), 25] call FUNC(meshReach));
_near sort true;
private _to = [];
{
    if (_forEachIndex > 30) exitWith {};
    _x params ["", "_s", "_far"];
    private _p = _pos select _s;
    if (_far > _radius + 2 || {([_spot vectorAdd [0, 0, 0.4], _p vectorAdd [0, 0, 1.2], 1] call FUNC(rayHits)) isNotEqualTo []}) exitWith {_to = _p};
} forEach _near;
_t set ["nextBack", _now + 25];
if (_to isEqualTo []) exitWith {
    ["nade", ["%1 has nowhere to fall back to for %2's grenade", groupId _team, groupId _for]] call FUNC(debugLog);
    false
};
_t set ["backUntil", _now + 9];
_t set ["sent", []];
_st set ["dashUntil", _now + 6];
[_team, "MOVE", [_to, "RUN"], true] call FUNC(order);
["nade", ["%1 falls back %2 m to %3: %4 wants to throw a grenade", groupId _team, round (_me distance _to), _to apply {round _x}, groupId _for]] call FUNC(debugLog);
true
