#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: a defensive position close by for a team to hold (by walking distance).
 *  - Standing by: a few metres back from a doorway, covering it from inside, one team per
 *    doorway. No doorway free close by (ships, hallways): the spot with the longest view
 *    down a way in, beside a wall or corner, away from where other teams hold.
 *  - With a threat: a spot that looks its way, beside a wall or corner.
 * Remembers what to watch from there (the team's "holdLook").
 *
 * Arguments:
 * 0: Team <GROUP>
 * 1: Area <HASHMAP>
 * 2: Threat position ASL <ARRAY> (default: [] = standing by)
 *
 * Return Value:
 * Position ASL, [] if none <ARRAY>
 */
params ["_team", "_area", ["_threat", []]];

private _me = getPosASL leader _team;
private _t = _team getVariable [QGVAR(team), createHashMap];
private _reach = [_area, [_area, _me] call FUNC(spotAt), 25] call FUNC(meshReach);
if (count _reach == 0) exitWith {[]};
private _pos = _area get "pos";
private _edges = _area get "edges";
private _claims = missionNamespace getVariable [QGVAR(holdClaims), createHashMap];
GVAR(holdClaims) = _claims;
// Places other teams hold: a claim ends with its team.
private _others = [];
{
    if (isNull _y || {(units _y) findIf {alive _x} == -1} || {isNil {_y getVariable QGVAR(team)}}) then {_claims deleteAt _x} else {
        if (_y != _team) then {_others pushBack _x};
    };
} forEach +_claims;

private _best = [];
private _bestS = 1e9;
private _bestKey = [];
private _look = [];
if (_threat isEqualTo []) then {
    {
        private _s = _x;
        private _d = _y;
        private _ps = _pos select _s;
        {
            _x params ["_m", "", "_type", "", ["_via", []]];
            if (_type == EDGE_DOOR) then {
                private _door = [_via param [0, []], _pos select _m] select (_via isEqualTo []);
                private _back = _ps vectorDiff _door;
                _back set [2, 0];
                private _len = vectorMagnitude _back;
                private _p = if (_len < 0.5) then {+_ps} else {_door vectorAdd ((vectorNormalized _back) vectorMultiply (3 min _len))};
                _p set [2, _ps select 2];
                private _key = [round (_door select 0), round (_door select 1), round (_door select 2)];
                if !(_key in _others) then {
                    private _sc = _d + random 6;
                    if (_sc < _bestS) then {
                        _bestS = _sc;
                        _best = _p;
                        _bestKey = _key;
                        _look = if (_len < 0.5) then {_pos select _m} else {_door vectorAdd ((vectorNormalized _back) vectorMultiply -4)};
                    };
                };
            };
        } forEach (_edges select _s);
    } forEach _reach;
};

private _how = "a doorway";
if (_best isEqualTo []) then {
    _how = ["a long view", "the enemy's way in"] select (_threat isNotEqualTo []);
    // A couple of dozen spots, and the one he's on.
    private _near = (keys _reach) select {(_threat isEqualTo [] || {((_pos select _x) distance2D _threat) > 6}) && {(_reach get _x) <= ([25, 18] select (_threat isNotEqualTo []))}};
    if (count _near > 24) then {_near = (_near call BIS_fnc_arrayShuffle) select [0, 24]};
    private _here = [_area, _me] call FUNC(spotAt);
    if (_here >= 0 && {_here in _reach}) then {_near pushBackUnique _here};
    _bestS = -1e9;
    {
        private _p = _pos select _x;
        private _d = _reach get _x;
        if (_others findIf {(_x distance _p) < 6} == -1) then {
            private _eye = _p vectorAdd [0, 0, 1.2];
            private _dir0 = if (_threat isEqualTo []) then {0} else {_p getDir _threat};
            private _view = 0;
            private _cover = 0;
            private _dirBest = _dir0;
            // Toward the threat (and a little to each side), or all round.
            {
                private _dd = _dir0 + _x;
                private _h = [_eye, _eye vectorAdd [25 * sin _dd, 25 * cos _dd, 0], 1] call FUNC(rayHits);
                private _len = if (_h isEqualTo []) then {25} else {((_h select 0) select 0) distance _eye};
                if (_threat isEqualTo []) then {
                    if (_len > _view) then {_view = _len; _dirBest = _dd};
                    if (_len < 1.4) then {_cover = _cover + 1};
                } else {
                    _view = _view + _len / 3;
                };
            } forEach ([[0, 45, 90, 135, 180, 225, 270, 315], [-20, 0, 20]] select (_threat isNotEqualTo []));
            if (_threat isNotEqualTo []) then {
                {
                    private _dd = _dir0 + _x;
                    if (([_eye, _eye vectorAdd [1.4 * sin _dd, 1.4 * cos _dd, 0], 1] call FUNC(rayHits)) isNotEqualTo []) then {_cover = _cover + 1};
                } forEach [-90, 90, -45, 45];
            };
            private _sc = _view + 6 * (_cover min 2) - 0.4 * _d;
            if (_sc > _bestS) then {
                _bestS = _sc;
                _best = +_p;
                _look = _p vectorAdd [_view * sin _dirBest, _view * cos _dirBest, 0];
            };
        };
    } forEach _near;
    if (_threat isNotEqualTo []) then {_look = +_threat};
    _bestKey = _best apply {round _x};
};

if (_best isNotEqualTo []) then {
    // (Its old place is free for others.)
    {if (_y isEqualTo _team) then {_claims deleteAt _x}} forEach +_claims;
    _claims set [_bestKey, _team];
    _t set ["holdLook", _look];
    _t set ["holdPos", _best];
    _t set ["holdWatch", false];
    ["hold", ["team %1: defensive position at %2, %3 m away, covering %4 (watching %5)", groupId _team, _best apply {round _x}, round (_best distance _me), _how, _look apply {round _x}]] call FUNC(debugLog);
} else {
    ["hold", ["team %1: no defensive position found within reach of %2 (%3 spots, %4 held by others)", groupId _team, _me apply {round _x}, count _reach, count _others]] call FUNC(debugLog);
};
_best
