#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A breaching squad reaching a door on its route: works out where each man stacks,
 * who goes in (in order), and each entrant's point of domination in the room beyond.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Leader <OBJECT>
 * 3: Men <ARRAY>
 * 4: Index of the door's route point <NUMBER>
 *
 * Return Value:
 * Started <BOOL>
 */
params ["_group", "_state", "_leader", "_units", "_j"];

private _path = _state get "path";
private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
if (count _area == 0) exitWith {false};
(_path select _j) params ["_p1", "_type", "_extra", ["_node", -1]];
private _p0 = if (_j > 0) then {(_path select (_j - 1)) select 0} else {getPosASL _leader};
_extra params [["_bld", objNull], ["_n", 0]];
if (_node < 0) exitWith {false};

// Where the door is: its trigger point, or between the two route points around it.
private _door = [];
if (!isNull _bld) then {
    {
        private _sel = _bld selectionPosition [format [_x, _n], "Memory"];
        if (_sel isNotEqualTo [0, 0, 0]) exitWith {_door = _bld modelToWorldWorld _sel};
    } forEach ["Door_%1_trigger", "door_%1_trigger", "Door_%1"];
    if (_door isEqualTo [] && {[_bld] call FUNC(isDoorObject)}) then {_door = getPosASL _bld};
};
if (_door isEqualTo [] || {(_door distance2D _p0) > 6}) then {_door = (_p0 vectorAdd _p1) vectorMultiply 0.5};
_door set [2, _p0 select 2];
private _dir = _p0 getDir _p1;
private _fwd = [sin _dir, cos _dir, 0];
private _right = [cos _dir, -sin _dir, 0];

// The room: spots on the far side reachable without another door, within 12 m.
private _pos = _area get "pos";
private _edges = _area get "edges";
private _room = [_node];
private _seen = createHashMapFromArray [[_node, true]];
private _q = 0;
while {_q < count _room && {count _room < 40}} do {
    {
        _x params ["_to", "", "_t"];
        if (_t == EDGE_WALK && {!(_to in _seen)} && {((_pos select _to) distance2D _door) < 12}
            && {(((_pos select _to) vectorDiff _door) vectorDotProduct _fwd) > 0.3}) then {
            _seen set [_to, true];
            _room pushBack _to;
        };
    } forEach (_edges select (_room select _q));
    _q = _q + 1;
};
// Room floor points (finer than spots) to pick corners from
private _cand = [];
{
    private _sp = _pos select _x;
    _cand pushBack _sp;
} forEach _room;
private _cells = _area get "cells";
for "_dx" from -10 to 10 step 1 do {
    for "_dy" from -10 to 10 step 1 do {
        {
            private _pt = [_x select 0, _x select 1, _x select 2];
            if ((_x select 3) in _seen && {abs ((_pt select 2) - (_door select 2)) < 1}) then {_cand pushBack _pt};
        } forEach (_cells getOrDefault [[floor ((_door select 0) + _dx), floor ((_door select 1) + _dy)], []]);
    };
};
if (count _cand < 3) exitWith {false};

// Who goes in: up to four men, never the leader (he goes last, with the rest).
private _men = (_units - [_leader]) select {alive _x};
if (_men isEqualTo []) exitWith {false};
private _entrants = _men select [0, 4 min count _men];
private _holders = _men - _entrants;

// Points of domination: 1st the far corner along the entry wall on one side, 2nd the
// other side, 3rd deeper in the middle, 4th just inside the door.
private _inside = _door vectorAdd (_fwd vectorMultiply 0.8);
private _fnc_pick = {
    params ["_score", "_taken"];
    private _best = [];
    private _bs = -1e9;
    {
        private _p = _x;
        if (_taken findIf {(_x distance2D _p) < 1.4} == -1) then {
            private _s = _p call _score;
            if (_s > _bs && {[_inside, _p] call FUNC(canWalk)}) then {_bs = _s; _best = _p};
        };
    } forEach _cand;
    _best
};
private _side = selectRandom [1, -1];
private _pods = [];
private _taken = [];
{
    private _k = _forEachIndex;
    private _score = switch (_k) do {
        case 0: {{private _r = _this vectorDiff _door; (_r vectorDotProduct _right) * _side - 0.5 * abs ((_r vectorDotProduct _fwd) - 1.2)}};
        case 1: {{private _r = _this vectorDiff _door; (_r vectorDotProduct _right) * -_side - 0.5 * abs ((_r vectorDotProduct _fwd) - 1.2)}};
        case 2: {{private _r = _this vectorDiff _door; -abs ((_r vectorDotProduct _fwd) - 3.5) - 0.7 * abs (_r vectorDotProduct _right)}};
        default {{private _r = _this vectorDiff _door; -abs ((_r vectorDotProduct _fwd) - 1) - abs ((_r vectorDotProduct _right) - 0.9 * _side)}};
    };
    private _p = [_score, _taken] call _fnc_pick;
    if (_p isEqualTo []) then {_p = _inside};
    _pods pushBack _p;
    _taken pushBack _p;
} forEach _entrants;

// Stack slots: along the wall beside the door on the near side, point man closest.
// Split left/right when both sides have floor, else one line.
private _fnc_slotOk = {
    params ["_p"];
    private _f = [_p vectorAdd [0, 0, 0.8], _p vectorAdd [0, 0, -1], 1] call FUNC(rayHits);
    if (_f isEqualTo []) exitWith {[]};
    private _fp = (_f select 0) select 0;
    if (abs ((_fp select 2) - (_door select 2)) > 0.6) exitWith {[]};
    if !([_door vectorAdd (_fwd vectorMultiply -0.6), _fp] call FUNC(canWalk)) exitWith {[]};
    _fp
};
private _order = _entrants + [_leader] + _holders;
private _slots = [];
private _sideCount = [0, 0];
{
    private _k = _forEachIndex;
    private _s = [1, -1] select (_k % 2);
    private _slot = [];
    {
        private _sd = _x;
        private _row = _sideCount select ([0, 1] select (_sd < 0));
        private _p = _door vectorAdd (_fwd vectorMultiply -0.55) vectorAdd (_right vectorMultiply (_sd * (0.9 + 0.8 * _row)));
        private _ok = [_p] call _fnc_slotOk;
        if (_ok isNotEqualTo []) exitWith {
            _slot = _ok;
            _sideCount set [[0, 1] select (_sd < 0), _row + 1];
        };
    } forEach [_s, -_s];
    if (_slot isEqualTo []) then {
        // No wall to stack on: a line straight back from the door
        _slot = _door vectorAdd (_fwd vectorMultiply -(1.2 + 0.8 * _k));
    };
    _slots pushBack _slot;
} forEach _order;

private _entry = createHashMapFromArray [
    ["phase", "GATHER"],
    ["t", CBA_missionTime],
    ["began", CBA_missionTime],
    ["door", _door],
    ["dir", _dir],
    ["doorKey", [_bld, _n]],
    ["order", _order],
    ["slots", _slots],
    ["entrants", _entrants],
    ["pods", _pods],
    ["holders", _holders],
    ["sent", 0],
    ["room", _seen]
];
_state set ["entry", _entry];
// Breaching is free of the grenade limit: the held back ones come out now.
[_leader] call FUNC(nadeTick);
{
    private _u = _x getVariable QGVAR(state);
    if (!isNil "_u") then {
        _u set ["entryGo", false];
        _u set ["watching", false];
        [_u, getPosASL _x, _slots select _forEachIndex, _state get "skip"] call FUNC(planPath);
    };
} forEach _order;
[format ["%1: stacking up on a door", groupId _group], 2] call FUNC(feedback);
true
