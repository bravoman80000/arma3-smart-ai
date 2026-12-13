#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * A follower moving with his leader, without conga-lining:
 *  - On the move he keeps his place behind the leader on the leader's own footsteps
 *    (climbs included), but where there's room he walks off to the side of them, so
 *    the group moves in a loose wedge in the open and single file only in tight spots.
 *  - When the leader stops, each man spreads to his own spot in the room (corners,
 *    away from the others) and covers outward.
 *  - Away from the trail (new order, stuck) he finds his own way back onto it.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Group state <HASHMAP>
 * 3: Place in the group (1 = right behind the leader) <NUMBER>
 * 4: Leader <OBJECT>
 * 5: Frame time <NUMBER>
 */
params ["_unit", "_u", "_state", "_k", "_leader", "_dt"];

if (_u getOrDefault ["planning", false]) exitWith {[_unit, _u] call FUNC(stand)};

private _trail = _state get "trail";
private _pace = _state get "pace";
private _skip = _state getOrDefault ["skip", []];
private _myPos = getPosASL _unit;
private _now = CBA_missionTime;
private _last = count _trail - 1;

private _fnc_watchOut = {
    // Cover outward from the leader (or to the side of his facing if right next to him).
    params ["_awayFrom"];
    if !(_u getOrDefault ["watching", false]) then {
        _u set ["watching", true];
        private _dir = if (_myPos distance2D _awayFrom > 1) then {_awayFrom getDir _myPos} else {
            getDir _leader + ([-1, 1] select (_k % 2 == 0)) * (35 + 10 * (_k min 4))
        };
        _unit doWatch ((ASLToAGL _myPos) vectorAdd [20 * sin _dir, 20 * cos _dir, 1.5]);
    };
};

private _fnc_rejoin = {
    // Find a way back onto the trail, near its newest point.
    params ["_index"];
    _u set ["rejoin", _index];
    _u set ["fmode", "CATCHUP"];
    _u set ["watching", false];
    [_u, _myPos, (_trail select _index) select 0, _skip] call FUNC(planPath);
};

// New order: get onto the new trail.
if ((_u getOrDefault ["trailId", -1]) != (_state get "trailId")) exitWith {
    _u set ["trailId", _state get "trailId"];
    _u set ["spreadId", _state getOrDefault ["spreadId", 0]];
    private _start = (_trail select 0) select 0;
    if (_myPos distance _start < 5 && {([_myPos vectorAdd [0, 0, 1], _start vectorAdd [0, 0, 1]] call FUNC(rayHits)) isEqualTo []}) then {
        _u set ["fmode", "TRAIL"];
        _u set ["path", _trail];
        _u set ["wp", 0];
    } else {
        [0] call _fnc_rejoin;
    };
};

// Leader stopped: spread out to my own spot.
private _spread = _state getOrDefault ["spread", []];
if (_spread isNotEqualTo [] && {_k <= count _spread} && {((_spread select (_k - 1)) isNotEqualTo [])}) exitWith {
    private _slot = _spread select (_k - 1);
    if ((_u getOrDefault ["spreadId", -1]) != (_state get "spreadId")) exitWith {
        _u set ["spreadId", _state get "spreadId"];
        _u set ["fmode", "SPREAD"];
        _u set ["watching", false];
        [_u, _myPos, _slot, _skip] call FUNC(planPath);
    };
    private _res = if ((_u get "path") isEqualTo []) then {"DONE"} else {[_unit, _u, _u, "WALK", _dt] call FUNC(walkPath)};
    if (_res != "MOVING" && {_res != "WAIT"}) then {
        [_unit, _u] call FUNC(stand);
        [getPosASL _leader] call _fnc_watchOut;
    };
};

// Leader moving again after a spread: back into the group.
if ((_u getOrDefault ["fmode", ""]) == "SPREAD") exitWith {[_last] call _fnc_rejoin};

if ((_u get "fmode") == "CATCHUP") exitWith {
    private _res = "DONE";
    if ((_u get "path") isNotEqualTo []) then {_res = [_unit, _u, _u, _pace, _dt] call FUNC(walkPath)};
    if (_res in ["DONE", "STUCK", "BLOCKED"]) then {
        _u set ["fmode", "TRAIL"];
        _u set ["path", _trail];
        _u set ["wp", _u getOrDefault ["rejoin", 0]];
    };
};

// My place: k gaps behind the leader, measured along his footsteps.
private _need = _k * GVAR(stackGap);
private _dist = (getPosASL _leader) distance ((_trail select _last) select 0);
private _idx = _last;
while {_idx > 0 && {_dist < _need}} do {
    _dist = _dist + (((_trail select _idx) select 0) distance ((_trail select (_idx - 1)) select 0));
    _idx = _idx - 1;
};
// Not enough trail yet (leader just set off, or stopped close by): hold my ground
// rather than walking onto the leader.
if (_dist < _need) exitWith {
    [_unit, _u] call FUNC(stand);
    [getPosASL _leader] call _fnc_watchOut;
};
// Never closer than half a gap to anyone in the group (no bunching on one spot).
private _members = units group _unit;
private _me = _members find _unit;
private _crowd = _members findIf {
    _x != _unit && {alive _x} && {(_x distance _unit) < ((GVAR(stackGap) * 0.5) max 0.9)}
    && {(_x == _leader) || {(_members find _x) < _me}}
};
if (_crowd != -1 && {((_trail select _idx) select 1) == EDGE_WALK}) exitWith {
    [_unit, _u] call FUNC(stand);
};

// Room to the side of the footsteps? Then walk there instead (loose wedge).
if (_now >= (_u getOrDefault ["nextFan", 0])) then {
    _u set ["nextFan", _now + 0.5];
    private _fan = [];
    (_trail select _idx) params ["_p", "_type", "", "", "", ["_how", 0]];
    _u set ["fanHow", _how min 1];
    if (_type == EDGE_WALK) then {
        private _ahead = if (_idx < _last) then {(_trail select (_idx + 1)) select 0} else {getPosASL _leader};
        private _dir = if (_p distance2D _ahead > 0.2) then {_p getDir _ahead} else {getDir _leader};
        private _side = [1, -1] select (_k % 2 == 0);
        private _off = 1.5 * ceil (_k / 2) * _side;
        private _cand = _p vectorAdd [_off * cos _dir, -_off * sin _dir, 0];
        // Floor right there?
        private _floor = [_cand vectorAdd [0, 0, 0.7], _cand vectorAdd [0, 0, -0.9], 3] call FUNC(rayHits);
        if (_floor isNotEqualTo [] && {((_floor select 0) select 1) select 2 > 0.6}) then {
            private _np = (_floor select 0) select 0;
            if (abs ((_np select 2) - (_p select 2)) < 0.5
                && {([_p vectorAdd [0, 0, 0.5], _np vectorAdd [0, 0, 0.5]] call FUNC(rayHits)) isEqualTo []}
                && {([_p vectorAdd [0, 0, 1.4], _np vectorAdd [0, 0, 1.4]] call FUNC(rayHits)) isEqualTo []}
                && {([_myPos vectorAdd [0, 0, 0.5], _np vectorAdd [0, 0, 0.5]] call FUNC(rayHits)) isEqualTo []}
            ) then {_fan = _np};
        };
    };
    _u set ["fan", _fan];
};

private _fan = _u getOrDefault ["fan", []];
if (_fan isNotEqualTo []) exitWith {
    _u set ["wp", (_u get "wp") max _idx];
    if (([_unit, _u, _fan, _pace, _dt, _u getOrDefault ["fanHow", 0], 1.5] call FUNC(moveToward)) != 0) then {
        [_unit, _u] call FUNC(stand);
        [getPosASL _leader] call _fnc_watchOut;
    } else {
        _u set ["watching", false];
    };
};

_u set ["path", _trail];
private _res = [_unit, _u, _u, _pace, _dt, _idx] call FUNC(walkPath);

if (_res == "DONE") then {
    [getPosASL _leader] call _fnc_watchOut;
} else {
    _u set ["watching", false];
    if (_res in ["STUCK", "BLOCKED"]) then {[(_u get "wp") min _last] call _fnc_rejoin};
};
