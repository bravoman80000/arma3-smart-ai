#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A man on his way asks friendly men standing in it to step aside: men of teams that hold
 * or cover, and of his own group. An assault team also asks other teams that come toward it.
 * They go to a spot off his line close by, wait until his group is past, then go back to
 * where they stood (asideTick).
 * Not asked: players, men stacking up at a door, climbing, or fighting someone close.
 *
 * Arguments:
 * 0: Man on the move <OBJECT>
 * 1: His way: points ASL, starting where he is <ARRAY>
 * 2: How far ahead he looks (m) <NUMBER> (default: 3.5)
 *
 * Return Value:
 * Men in his way who are stepping aside <NUMBER>
 */
params ["_unit", "_line", ["_reach", 3.5]];

if (count _line < 2) exitWith {0};
private _now = CBA_missionTime;
private _group = group _unit;
private _side = side _group;
private _assault = ((_group getVariable [QGVAR(team), createHashMap]) getOrDefault ["job", ""]) == "ASSAULT";
private _me = getPosASL _unit;

// Distance of a point from the way, how far along the way that is, and the way's direction there.
private _fnc_off = {
    params ["_p"];
    private _best = [1e9, 0, [0, 1, 0]];
    private _before = 0;
    for "_k" from 0 to (count _line - 2) do {
        private _a = _line select _k;
        private _d = ((_line select (_k + 1)) vectorDiff _a) vectorMultiply [1, 1, 0];
        private _len = vectorMagnitude _d;
        if (_len > 0.05) then {
            private _dir = _d vectorMultiply (1 / _len);
            private _along = (((_p vectorDiff _a) vectorDotProduct _dir) max 0) min _len;
            private _dist = _p distance2D (_a vectorAdd (_dir vectorMultiply _along));
            if (_dist < (_best select 0)) then {_best = [_dist, _before + _along, _dir]};
        };
        _before = _before + _len;
    };
    _best
};

private _asked = 0;
private _taken = [];
{
    private _m = _x;
    if (_m == _unit || {!alive _m} || {[_m] call FUNC(handsOff)} || {!local _m} || {(_side getFriend side group _m) < 0.6}) then {continue};
    private _u = _m getVariable QGVAR(state);
    if (isNil "_u") then {continue};
    private _g = group _m;
    private _own = _g == _group;
    if (_own && {_m == leader _group}) then {continue};
    private _p = getPosASL _m;
    if (abs ((_p select 2) - (_me select 2)) > 2) then {continue};
    ([_p] call _fnc_off) params ["_dist", "_along", "_dir"];
    if (_dist > 0.75 || {_along > _reach} || {_along < 0.1}) then {continue};
    private _aside = _u getOrDefault ["aside", []];
    if (_aside isNotEqualTo [] && {(_aside select 0) != "BACK"}) then {_asked = _asked + 1; continue};
    private _st = _g getVariable [QGVAR(state), createHashMap];
    if ("entry" in _st || {(_u getOrDefault ["act", []]) isNotEqualTo []} || {_now < (_u getOrDefault ["throwUntil", -1])}) then {continue};
    private _mode = _u getOrDefault ["mode", "STAND"];
    if !(_mode in ["STAND", "MOVE"]) then {continue};
    if (_mode == "MOVE" && {_aside isEqualTo []}) then {
        // On the move himself: only for an assault team, and not when he's going the same way.
        if (_own || {!_assault} || {((_g getVariable [QGVAR(team), createHashMap]) getOrDefault ["job", ""]) == "ASSAULT"}
            || {((velocity _m) vectorDotProduct _dir) > 0.5}) then {_mode = ""};
    };
    if (_mode == "") then {continue};
    private _t = _u getOrDefault ["target", objNull];
    if (!isNull _t && {alive _t} && {!_assault || {(_m distance _t) < 8}}) then {continue};

    // Where to? A spot off the way close by, well clear of it if there is one.
    private _area = [[_p]] call FUNC(findArea);
    private _cells = _area getOrDefault ["cells", createHashMap];
    private _cands = [];
    private _fnc_cand = {
        params ["_q"];
        private _off = ([_q] call _fnc_off) select 0;
        if (_off >= 0.8 && {abs ((_q select 2) - (_p select 2)) < 1.2} && {_taken findIf {(_x distance2D _q) < 0.9} == -1}) then {
            _cands pushBack [(_q distance2D _p) + ([0, 3] select (_off < 1.1)), _q];
        };
    };
    private _cross = [_dir select 1, -(_dir select 0), 0];
    {
        private _q = _p vectorAdd (_cross vectorMultiply _x);
        private _f = [_q vectorAdd [0, 0, 0.8], _q vectorAdd [0, 0, -0.8], 1] call FUNC(rayHits);
        if (_f isNotEqualTo []) then {[(_f select 0) select 0] call _fnc_cand};
    } forEach [0.9, -0.9, 1.3, -1.3, 1.7, -1.7];
    for "_dx" from -5 to 5 do {
        for "_dy" from -5 to 5 do {
            {[_x select [0, 3]] call _fnc_cand} forEach (_cells getOrDefault [[floor (_p select 0) + _dx, floor (_p select 1) + _dy], []]);
        };
    };
    _cands sort true;
    private _to = [];
    {
        if (_forEachIndex >= 14) exitWith {};
        private _q = _x select 1;
        if (((ASLToAGL _q) nearEntities ["CAManBase", 0.7]) findIf {_x != _m && {alive _x}} == -1 && {[_p, _q] call FUNC(canWalk)}) exitWith {_to = _q};
    } forEach _cands;
    // Nothing beside the way (a narrow hallway): the nearest spot off it he can walk to.
    private _routed = false;
    if (_to isEqualTo [] && {count _area > 0}) then {
        private _spots = [];
        {
            private _d = _x distance _p;
            if (_d < 18 && {(([_x] call _fnc_off) select 0) > 1.2}) then {_spots pushBack [_d, _x]};
        } forEach (_area get "pos");
        _spots sort true;
        if (_spots isNotEqualTo []) then {_to = (_spots select 0) select 1; _routed = true};
    };
    if (_to isEqualTo []) then {
        if (_now >= (_u getOrDefault ["nextNoAside", 0])) then {
            _u set ["nextNoAside", _now + 10];
            ["aside", ["%1 (%2) is in the way of %3 at %4 but has nowhere to step aside to", _m, groupId _g, groupId _group, _p apply {round _x}]] call FUNC(debugLog);
        };
        continue;
    };
    _taken pushBack _to;
    _asked = _asked + 1;
    // Out of a lean first.
    private _pk = _u getOrDefault ["peek", []];
    if (_pk isNotEqualTo []) then {
        _u set ["peek", []];
        _m playMoveNow (_pk select 1);
        _m enableAI "ANIM";
    };
    _u set ["edge", []];
    _u set ["nextPeek", _now + 4];
    private _back = if (_aside isEqualTo []) then {_p} else {_aside select 2};
    // [phase, where to, where he stood, for whom, until when at most, by route]
    _u set ["aside", ["OUT", _to, _back, _group, _now + 8, _routed]];
    if (_routed) then {[_u, _p, _to, _st getOrDefault ["skip", []]] call FUNC(planPath)};
    ["aside", ["%1 (%2) steps %3 m aside%4 for %5", _m, groupId _g, (_p distance _to) toFixed 1, ["", ", by another way,"] select _routed, groupId _group]] call FUNC(debugLog);
} forEach ((ASLToAGL _me) nearEntities ["CAManBase", _reach + 1]);
_asked
