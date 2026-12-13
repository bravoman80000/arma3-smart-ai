#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * A follower stacks up behind his leader in single file: he walks the leader's own
 * footsteps (the trail, climbs included) and stops a few paces behind the man ahead.
 * If he is away from the trail he finds his own way to it first.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Group state <HASHMAP>
 * 3: Place in the stack (1 = right behind the leader) <NUMBER>
 * 4: Leader <OBJECT>
 * 5: Frame time <NUMBER>
 */
params ["_unit", "_u", "_state", "_k", "_leader", "_dt"];

if (_u getOrDefault ["planning", false]) exitWith {[_unit, _u] call FUNC(stand)};

private _trail = _state get "trail";
private _pace = _state get "pace";
private _myPos = getPosASL _unit;

// New order: get onto the new trail.
if ((_u getOrDefault ["trailId", -1]) != (_state get "trailId")) then {
    _u set ["trailId", _state get "trailId"];
    _u set ["rejoin", 0];
    _u set ["watching", false];
    private _start = (_trail select 0) select 0;
    if (_myPos distance _start < 5 && {([_myPos vectorAdd [0, 0, 1], _start vectorAdd [0, 0, 1]] call FUNC(rayHits)) isEqualTo []}) then {
        _u set ["fmode", "TRAIL"];
        _u set ["path", _trail];
        _u set ["wp", 0];
    } else {
        _u set ["fmode", "CATCHUP"];
        [_u, _myPos, _start, _state getOrDefault ["skip", []]] call FUNC(planPath);
    };
};

if ((_u get "fmode") == "CATCHUP") exitWith {
    if (_u getOrDefault ["planning", false]) then {
        [_unit, _u] call FUNC(stand);
    } else {
        private _res = "DONE";
        if ((_u get "path") isNotEqualTo []) then {_res = [_unit, _u, _u, _pace, _dt] call FUNC(walkPath)};
        if (_res in ["DONE", "STUCK", "BLOCKED"]) then {
            _u set ["fmode", "TRAIL"];
            _u set ["path", _trail];
            _u set ["wp", _u getOrDefault ["rejoin", 0]];
        };
    };
};

// My spot: k stack gaps behind the leader, measured along the trail.
private _need = _k * GVAR(stackGap);
private _last = count _trail - 1;
private _dist = (getPosASL _leader) distance ((_trail select _last) select 0);
private _idx = _last;
while {_idx > 0 && {_dist < _need}} do {
    _dist = _dist + (((_trail select _idx) select 0) distance ((_trail select (_idx - 1)) select 0));
    _idx = _idx - 1;
};
if (_dist < _need) then {_idx = -1};

_u set ["path", _trail];
private _res = [_unit, _u, _u, _pace, _dt, _idx] call FUNC(walkPath);

if (_res == "DONE") then {
    // In place: cover a sector off the leader's facing.
    if !(_u getOrDefault ["watching", false]) then {
        _u set ["watching", true];
        private _side = [-1, 1] select (_k % 2 == 0);
        private _dir = getDir _leader + _side * (35 + 10 * (_k min 4));
        _unit doWatch ((ASLToAGL getPosASL _unit) vectorAdd [20 * sin _dir, 20 * cos _dir, 1.5]);
    };
} else {
    _u set ["watching", false];
    if (_res in ["STUCK", "BLOCKED"]) then {
        // Lost the trail: find a way back onto it at the next point.
        private _wp = (_u get "wp") min _last;
        _u set ["rejoin", _wp];
        _u set ["fmode", "CATCHUP"];
        [_u, getPosASL _unit, (_trail select _wp) select 0, _state getOrDefault ["skip", []]] call FUNC(planPath);
    };
};
