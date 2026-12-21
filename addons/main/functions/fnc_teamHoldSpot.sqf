#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: where a team standing by holds. A few metres back from a doorway close by
 * (by walking distance), covering it from inside, one team per doorway.
 *
 * Arguments:
 * 0: Team <GROUP>
 * 1: Area <HASHMAP>
 *
 * Return Value:
 * Position ASL, [] if none <ARRAY>
 */
params ["_team", "_area"];

private _me = getPosASL leader _team;
private _reach = [_area, [_area, _me] call FUNC(spotAt), 25] call FUNC(meshReach);
if (count _reach == 0) exitWith {[]};
private _pos = _area get "pos";
private _edges = _area get "edges";
private _claims = missionNamespace getVariable [QGVAR(holdClaims), createHashMap];
GVAR(holdClaims) = _claims;
private _best = [];
private _bestS = 1e9;
private _bestKey = [];
{
    private _s = _x;
    private _d = _y;
    private _ps = _pos select _s;
    {
        _x params ["_m", "", "_type", "", ["_via", []]];
        if (_type == EDGE_DOOR) then {
            private _door = [_via select 0, _pos select _m] select (_via isEqualTo []);
            private _back = _ps vectorDiff _door;
            _back set [2, 0];
            private _len = vectorMagnitude _back;
            private _p = if (_len < 0.5) then {_ps} else {_door vectorAdd ((vectorNormalized _back) vectorMultiply (3 min _len))};
            _p set [2, _ps select 2];
            private _key = [round (_door select 0), round (_door select 1), round (_door select 2)];
            private _who = _claims getOrDefault [_key, grpNull];
            if (isNull _who || {_who == _team} || {(units _who) findIf {alive _x} == -1} || {isNil {_who getVariable QGVAR(team)}}) then {
                private _sc = _d + random 6;
                if (_sc < _bestS) then {_bestS = _sc; _best = _p; _bestKey = _key};
            };
        };
    } forEach (_edges select _s);
} forEach _reach;
if (_best isNotEqualTo []) then {
    // (Its old doorway is free for others.)
    {if (_y isEqualTo _team) then {_claims deleteAt _x}} forEach +_claims;
    _claims set [_bestKey, _team];
};
_best
