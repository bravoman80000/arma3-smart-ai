#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Reach the fight: places in a walk network to go to for an enemy. Places that can see
 * where he is (a window, a ledge, a doorway), cheapest first: close to the group and on
 * its own level, so a window over a courtyard wins over walking down and around. Only
 * places the group can actually walk to count.
 *
 * Each place is then moved to cover close by if there is any: a low wall or railing in
 * front (crouch behind it), or the edge of a corner or outcrop (only the head and gun
 * show, the rest is behind the wall). If none can see him, the spot closest to him that
 * the group can reach.
 *
 * Sight checks use both the view shape (what the game's AI see through) and the solid
 * shape, and are cached for 15 s per network keyed by the place and the enemy's position to
 * 2 m (doors and props move, so older ones don't count).
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: Group position ASL <ARRAY>
 * 2: Enemy position ASL <ARRAY>
 * 3: Enemy <OBJECT>
 * 4: Most places wanted <NUMBER>
 * 5: Only the closest place to him (melee) <BOOL> (default: false)
 * 6: Only places on his floor (within 2 m of his height) <BOOL> (default: false)
 * 7: Places not to use (no real view from there after all) <ARRAY> (default: [])
 * 8: Link types the group can't use <ARRAY> (default: [])
 *
 * Above him looking down is preferred; below him looking up is avoided (only taken when
 * nothing else sees him), and steep angles (over 50 degrees up or down) don't count.
 *
 * Return Value:
 * [[position ASL, can see him, in cover, the network spot it belongs to ASL], ...] <ARRAY>
 */
params ["_area", "_from", "_P", "_en", "_n", ["_melee", false], ["_floorOnly", false], ["_bad", []], ["_skip", []]];

private _pos = _area get "pos";
private _edges = _area get "edges";
private _cells = _area get "cells";

// Spots the group can walk to from where it is.
private _start = [_area, _from] call FUNC(nearestNode);
// (Same rules as findPath: not through closed links, vehicles and props in the way, locked
// doors or climbs it can't do.)
// Everyone on the same connected floor can reach the same spots, so the answer is kept for
// all of it: [spots of that floor, spots within reach, link types skipped, when]. Dropped
// when a link closes or opens. (Worked out once instead of for every start: on a ship with
// thousands of spots it takes a while.)
private _now = CBA_missionTime;
private _reach = createHashMap;
if (_start >= 0) then {
    private _reachCache = (_area getOrDefault ["reachCache", []]) select {_now - (_x select 3) < 60};
    private _hit = _reachCache findIf {(_x select 2) isEqualTo _skip && {_start in (_x select 0)}};
    if (_hit != -1) exitWith {_reach = (_reachCache select _hit) select 1};
    private _shut = _area getOrDefault ["blocked", createHashMap];
    private _objBlock = _area getOrDefault ["objBlock", createHashMap];
    private _cuts = count _shut > 0 || {count _objBlock > 0};
    private _floor = createHashMapFromArray [[_start, true]];
    _reach set [_start, true];
    private _queue = [_start];
    private _others = []; // reached by a climb, drop, ladder... only (often one way)
    private _onFloor = true;
    private _k = 0;
    while {_k < count _queue || {_onFloor && {_others isNotEqualTo []}}} do {
        if (_k >= count _queue) then {
            // The floor itself is done: now what lies beyond it.
            _onFloor = false;
            {if !(_x in _reach) then {_reach set [_x, true]; _queue pushBack _x}} forEach _others;
            continue;
        };
        private _at = _queue select _k;
        {
            _x params ["_to", "", "_type", ["_extra", []]];
            if (_to in _reach || {_type in _skip}) then {continue};
            if (_cuts && {[_at, _to] in _shut || {[_at, _to] in _objBlock}}) then {continue};
            if (_type == EDGE_DOOR) then {
                _extra params [["_bld", objNull], ["_dn", 1]];
                if (!isNull _bld && {(_bld getVariable [format ["bis_disabled_Door_%1", _dn], 0]) == 1}) then {continue};
            };
            if (_onFloor && {!(_type in [EDGE_WALK, EDGE_DOOR])}) then {_others pushBackUnique _to; continue};
            _reach set [_to, true];
            if (_onFloor) then {_floor set [_to, true]};
            _queue pushBack _to;
        } forEach (_edges select _at);
        _k = _k + 1;
    };
    _reachCache pushBack [_floor, _reach, +_skip, _now];
    _area set ["reachCache", _reachCache];
};
private _ok = {(_start < 0) || {_this in _reach}};

private _cache = _area getOrDefault ["losCache", createHashMap];
if (count _cache > 30000) then {_cache = createHashMap};
_area set ["losCache", _cache];
private _key0 = _P apply {round (_x / 2)};
private _target = _P vectorAdd [0, 0, 1.2];
// Can a man standing (eye height) at this floor point see him?
private _fnc_sees = {
    params ["_q", ["_h", 1.5]];
    private _key = [_q apply {round (_x * 2)}, _h, _key0];
    (_cache getOrDefault [_key, [false, -1e9]]) params ["_los", "_t"];
    if (_now - _t > 15) then {
        private _eye = _q vectorAdd [0, 0, _h];
        _los = (([objNull, "VIEW", _en] checkVisibility [_eye, _target]) > 0.5)
            && {(lineIntersectsSurfaces [_eye, _target, _en, objNull, true, 1, "GEOM", "NONE"]) isEqualTo []};
        _cache set [_key, [_los, _now]];
    };
    _los
};

// A place that sees him, moved to cover close by if there is any: [pos, true, in cover].
private _fnc_cover = {
    params ["_i", "_p"];
    // Cover close by: floor points of this spot within 3 m, nearest first.
    private _best = [];
    private _pts = [];
    _p params ["_px", "_py"];
    for "_dx" from -3 to 3 do {
        for "_dy" from -3 to 3 do {
            {
                if ((_x select 3) == _i) then {
                    private _q = _x select [0, 3];
                    private _dq = _q distance2D _p;
                    if (_dq <= 3) then {_pts pushBack [_dq, _q]};
                };
            } forEach (_cells getOrDefault [[floor _px + _dx, floor _py + _dy], []]);
        };
    };
    _pts sort true;
    private _toward = vectorNormalized ((_P vectorDiff _p) vectorMultiply [1, 1, 0]);
    private _side = [-(_toward select 1), _toward select 0, 0];
    {
        if (_forEachIndex >= 14) exitWith {};
        private _q = _x select 1;
        if (_bad findIf {(_x distance _q) < 1.5} == -1 && {[_q] call _fnc_sees}) then {
            private _t = vectorNormalized ((_P vectorDiff _q) vectorMultiply [1, 1, 0]);
            // Low cover: something in front at waist height.
            private _low = (lineIntersectsSurfaces [_q vectorAdd [0, 0, 0.8], (_q vectorAdd [0, 0, 0.8]) vectorAdd (_t vectorMultiply 1.5), _en, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo [];
            // Corner: half a metre to one side the enemy can't be seen.
            private _corner = !_low && {
                !([_q vectorAdd (_side vectorMultiply 0.6)] call _fnc_sees) || {!([_q vectorAdd (_side vectorMultiply -0.6)] call _fnc_sees)}
            };
            if (_low || {_corner}) exitWith {_best = _q};
        };
    } forEach _pts;
    if (_best isNotEqualTo []) then {[_best, true, true, _p]} else {[_p, true, false, _p]}
};

private _out = [];
if (!_melee) then {
    private _cands = [];
    {
        private _d = _x distance _P;
        private _el = (_x select 2) - (_P select 2);
        private _d2 = (_x distance2D _P) max 0.5;
        if (_d < 70 && {_d > 2.5} && {!_floorOnly || {abs _el < 2}} && {(atan (abs _el / _d2)) < 50}
            && {_bad findIf {(_x distance (_pos select _forEachIndex)) < 2.5} == -1} && {_forEachIndex call _ok}
        ) then {
            private _c = (_x distance _from) + 3 * abs ((_x select 2) - (_from select 2)) + 0.3 * _d;
            // Above him looking down: better. Below him looking up: only if nothing else.
            if (_el > 2) then {_c = _c - 8};
            if (_el < -2) then {_c = _c + 60};
            _cands pushBack [_c, _forEachIndex];
        };
    } forEach _pos;
    _cands sort true;
    private _tested = 0;
    {
        if (_tested >= 40 || {count _out >= _n}) exitWith {};
        private _i = _x select 1;
        private _p = _pos select _i;
        if (_out findIf {((_x select 0) distance _p) < 2} == -1) then {
            _tested = _tested + 1;
            if ([_p] call _fnc_sees) then {
                _out pushBack ([_i, _p] call _fnc_cover);
            };
        };
    } forEach _cands;
    // Places in cover first, keeping the cheapest order otherwise.
    private _covered = _out select {_x select 2};
    _out = _covered + (_out - _covered);
    // Also a few on his own floor, closest to him first (for men who'd rather go down
    // and fight him up close: shotguns, SMGs, sometimes ARs and riflemen).
    private _level = [];
    {
        private _d = _x distance2D _P;
        if (abs ((_x select 2) - (_P select 2)) < 1.5 && {_d > 2.5} && {_d < 40} && {_forEachIndex call _ok}
            && {_bad findIf {(_x distance (_pos select _forEachIndex)) < 2.5} == -1}
        ) then {_level pushBack [_d, _forEachIndex]};
    } forEach _pos;
    _level sort true;
    private _added = 0;
    {
        if (_forEachIndex >= 12 || {_added >= 3}) exitWith {};
        _x params ["", "_i"];
        private _p = _pos select _i;
        if (_out findIf {((_x select 0) distance _p) < 2} == -1 && {[_p] call _fnc_sees}) then {
            _out pushBack ([_i, _p] call _fnc_cover);
            _added = _added + 1;
        };
    } forEach _level;
};
if (_out isEqualTo []) then {
    private _best = -1;
    private _bd = 1e9;
    {
        private _d = _x distance _P;
        if (_d < _bd && {!_floorOnly || {abs ((_x select 2) - (_P select 2)) < 2}} && {_forEachIndex call _ok}
            && {_bad findIf {(_x distance (_pos select _forEachIndex)) < 2.5} == -1}
        ) then {_bd = _d; _best = _forEachIndex};
    } forEach _pos;
    if (_best >= 0) then {_out pushBack [_pos select _best, false, false, _pos select _best]};
};
_out
