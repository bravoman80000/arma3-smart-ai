#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A* over an area's light walk network (room spots). Run it scheduled (it can take a moment on big areas).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Start node <NUMBER>
 * 2: Goal node, or a hashmap of goal nodes (then the nearest by route is found) <NUMBER, HASHMAP>
 * 3: Link types not to use <ARRAY> (default: [])
 * 4: If the goal can't be reached, go as close as possible to this position ASL instead,
 *    preferring a spot with a line of sight to it (goal may then be -1) <ARRAY> (default: [])
 *
 * Return Value:
 * [[spot, link type, extra, via], ...] from start to goal, [] if no route.
 *   via: [from ASL, to ASL] where the link crosses (doorway, ledge...), or [] <ARRAY>
 */
params ["_area", "_start", "_goal", ["_skipTypes", []], ["_closestTo", []]];

private _multi = _goal isEqualType createHashMap;
if (!_multi && {_start == _goal}) exitWith {[[_start, EDGE_WALK, [], []]]};

private _pos = _area get "pos";
private _edges = _area get "edges";
private _blocked = _area get "blocked";
// Cut by vehicles and props placed during the mission (blockTick)
private _objBlock = _area getOrDefault ["objBlock", createHashMap];
private _goalPos = switch (true) do {
    case (_closestTo isNotEqualTo []): {_closestTo};
    case (_multi): {[0, 0, 0]};
    default {_pos select _goal};
};
private _hw = [1.2, 0] select _multi; // several goals: plain Dijkstra

private _g = createHashMapFromArray [[_start, 0]];
private _came = createHashMap;
private _closed = createHashMap;
private _hf = [0];       // binary heap: scores
private _hn = [_start];  // binary heap: nodes
private _found = false;
private _iter = 0;

while {_hf isNotEqualTo [] && {!_found} && {_iter < 30000}} do {
    _iter = _iter + 1;

    // Pop the best node
    private _cur = _hn select 0;
    private _lastF = _hf deleteAt (count _hf - 1);
    private _lastN = _hn deleteAt (count _hn - 1);
    private _count = count _hf;
    if (_count > 0) then {
        _hf set [0, _lastF];
        _hn set [0, _lastN];
        private _k = 0;
        while {true} do {
            private _l = 2 * _k + 1;
            private _r = _l + 1;
            private _m = _k;
            if (_l < _count && {(_hf select _l) < (_hf select _m)}) then {_m = _l};
            if (_r < _count && {(_hf select _r) < (_hf select _m)}) then {_m = _r};
            if (_m == _k) exitWith {};
            private _tf = _hf select _m; _hf set [_m, _hf select _k]; _hf set [_k, _tf];
            private _tn = _hn select _m; _hn set [_m, _hn select _k]; _hn set [_k, _tn];
            _k = _m;
        };
    };

    if !(_cur in _closed) then {
        _closed set [_cur, true];
        if (if (_multi) then {_cur in _goal} else {_cur == _goal}) then {
            _found = true;
            _goal = _cur;
        } else {
            private _gCur = _g get _cur;
            {
                _x params ["_n", "_cost", "_type"];
                // Locked doors (Zeus or mission locked) are walls.
                if (_type == EDGE_DOOR) then {
                    (_x select 3) params [["_bld", objNull], ["_dn", 1]];
                    if (!isNull _bld && {(_bld getVariable [format ["bis_disabled_Door_%1", _dn], 0]) == 1}) then {_type = -1};
                };
                // A lift taken away since.
                if (_type == EDGE_LIFT && {isNull ((_x select 3) param [2, objNull])}) then {_type = -1};
                if (_type >= 0 && {!(_n in _closed)} && {!(_type in _skipTypes)} && {!([_cur, _n] in _blocked)} && {!([_cur, _n] in _objBlock)}) then {
                    private _ng = _gCur + _cost;
                    if (_ng < (_g getOrDefault [_n, 1e9])) then {
                        _g set [_n, _ng];
                        _came set [_n, [_cur, _forEachIndex]];
                        // Push, slightly greedy heuristic to search less
                        _hf pushBack (_ng + _hw * ((_pos select _n) distance _goalPos));
                        _hn pushBack _n;
                        private _k = count _hf - 1;
                        while {_k > 0} do {
                            private _p = floor ((_k - 1) / 2);
                            if ((_hf select _p) <= (_hf select _k)) exitWith {};
                            private _tf = _hf select _p; _hf set [_p, _hf select _k]; _hf set [_k, _tf];
                            private _tn = _hn select _p; _hn set [_p, _hn select _k]; _hn set [_k, _tn];
                            _k = _p;
                        };
                    };
                };
            } forEach (_edges select _cur);
        };
    };
};

if (!_found && {_closestTo isNotEqualTo []}) then {
    // No way there: the reachable spot nearest to it, with a line of sight if one is close.
    private _cands = [];
    {_cands pushBack [(_pos select _x) distance _closestTo, _x]} forEach (keys _closed);
    _cands sort true;
    private _eye = _closestTo vectorAdd [0, 0, 1.4];
    private _best = -1;
    {
        if (_best < 0 && {_forEachIndex < 40}) then {
            private _p = (_pos select (_x select 1)) vectorAdd [0, 0, 1.5];
            if (([_p, _eye] call FUNC(rayHits)) isEqualTo []) then {_best = _x select 1};
        };
    } forEach _cands;
    if (_best < 0 && {_cands isNotEqualTo []}) then {_best = (_cands select 0) select 1};
    if (_best >= 0) then {_goal = _best; _found = true};
};
if (!_found) exitWith {[]};
if (_goal == _start) exitWith {[[_start, EDGE_WALK, [], []]]};

private _path = [];
private _n = _goal;
while {_n != _start} do {
    (_came get _n) params ["_prev", "_edgeIdx"];
    private _edge = (_edges select _prev) select _edgeIdx;
    _path pushBack [_n, _edge select 2, _edge select 3, _edge param [4, []]];
    _n = _prev;
};
_path pushBack [_start, EDGE_WALK, [], []];
reverse _path;
_path
