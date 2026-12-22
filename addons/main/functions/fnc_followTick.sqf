#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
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

private _spread = _state getOrDefault ["spread", []];
private _fnc_watchOut = {
    // Cover outward from the leader (or to the side of his facing if right next to him).
    params ["_awayFrom"];
    if !(_u getOrDefault ["watching", false]) then {
        _u set ["watching", true];
        if ((_state get "task") == "DEFEND") exitWith {
            _unit doWatch (ASLToAGL ((_state get "threat") vectorAdd [0, 0, 1.2]));
        };
        // At a defensive position: two of three watch the way in, the third the rest.
        private _wp = _state getOrDefault ["watchP", []];
        if (_wp isNotEqualTo [] && {_k % 3 != 0} && {_spread isNotEqualTo []}) exitWith {
            _unit doWatch (ASLToAGL (_wp vectorAdd [0, 0, 1.3]));
        };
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

// New order (or he just joined this group): get onto the new trail.
if ((_u getOrDefault ["trailId", -1]) != (_state get "trailId") || {(_u getOrDefault ["trailOf", grpNull]) != group _unit}) exitWith {
    _u set ["trailId", _state get "trailId"];
    _u set ["trailOf", group _unit];
    // (The others stand spread out already: he goes to his spot next.)
    _u set ["spreadId", [_state getOrDefault ["spreadId", 0], -1] select ((_state getOrDefault ["spread", []]) isNotEqualTo [])];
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

// Parkour (leader's route there): strict single file, one man per few metres.
private _route = _state get "path";
private _parkour = _route isNotEqualTo [] && {(_route select ((_state get "wp") max 0 min (count _route - 1))) param [7, false]};

// My place: k gaps behind the leader, measured along his footsteps.
private _need = _k * ([GVAR(stackGap), GVAR(stackGap) max 2.5] select _parkour);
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

// Formation goal (after "Company of Heroes Squad Formations Explained", AI Game
// Programming Wisdom 4): aim for my slot next to where the leader will be ~2 s from now,
// shaped by how much room there is, shrunk toward the leader wherever walls are in the
// way (so the squad squeezes through chokepoints on its own), plus a little personal
// drift. If I can't walk straight there, I follow his footsteps instead (single file).
if (_parkour) then {_u set ["fan", []]; _u set ["nextFan", _now + 0.5]};
if (_now >= (_u getOrDefault ["nextFan", 0])) then {
    _u set ["nextFan", _now + 0.5];
    private _fan = [];
    private _lpos = getPosASL _leader;
    private _route = _state get "path";
    private _lwp = _state get "wp";
    // 1. Leader's future spot and heading along his route (not past a climb or drop).
    private _ahead = [2.5, 5.5] select (_pace == "RUN");
    private _fut = _lpos;
    private _dir = getDir _leader;
    private _ok = true;
    private _i = _lwp;
    while {_ahead > 0 && {_i < count _route}} do {
        (_route select _i) params ["_tp", "_type"];
        if (_type != EDGE_WALK) then {_ahead = 0; _ok = _i > _lwp} else {
            private _d = _fut distance _tp;
            if (_d > 0.1) then {_dir = _fut getDir _tp};
            if (_d >= _ahead) then {
                _fut = _fut vectorAdd ((_tp vectorDiff _fut) vectorMultiply (_ahead / _d));
                _ahead = 0;
            } else {
                _ahead = _ahead - _d;
                _fut = _tp;
            };
        };
        _i = _i + 1;
    };
    (_trail select _idx) params ["", "_ttype", "", "", "", ["_how", 0]];
    if (_ok && {_ttype == EDGE_WALK}) then {
        // 2. Room around the leader: wide wedge in the open, tight wedge inside,
        //    both sides of the hallway in a corridor (single file only where it's too
        //    narrow for that).
        private _knee = _fut vectorAdd [0, 0, 0.6];
        private _sides = []; // [right, left]
        {
            private _sd = _dir + _x;
            private _h = [_knee, _knee vectorAdd [4 * sin _sd, 4 * cos _sd, 0], 1] call FUNC(rayHits);
            _sides pushBack (if (_h isEqualTo []) then {99} else {((_h select 0) select 0) distance _knee});
        } forEach [90, -90];
        private _room = selectMin _sides;
        private _open = _how > 0;
        private _row = ceil (_k / 2);
        private _side = [1, -1] select (_k % 2 == 0);
        private _wide = [[0, 1.1] select (_room > 1.6), 3] select (_open && {_room > 3.5});
        // Hallway: up to a man's width off the wall on his side, whichever side the leader
        // walks on.
        private _hall = 0;
        if (_wide == 0) then {_hall = (((_sides select ([0, 1] select (_side < 0))) - 0.55) max 0) min 1.6};
        private _back = [GVAR(stackGap), 2.5] select (_wide >= 3);
        // 3. Personal drift, wandering slowly inside half a metre.
        private _drift = _u getOrDefault ["drift", [0, 0]];
        _drift = [((_drift select 0) + random 0.2 - 0.1) max -0.5 min 0.5, ((_drift select 1) + random 0.2 - 0.1) max -0.5 min 0.5];
        _u set ["drift", _drift];
        private _rx = _side * (_wide * _row + _hall) + (_drift select 0) * ([1, 0.3] select (_hall > 0));
        // (In a hallway they also stay staggered: no two men level with each other.)
        private _ry = -_back * ([_row, _k * 0.75] select (_hall > 0)) + (_drift select 1);
        private _ideal = _fut vectorAdd [_rx * cos _dir + _ry * sin _dir, -_rx * sin _dir + _ry * cos _dir, 0];
        // 4. Soften: from the leader's future spot toward the ideal slot, stop short of walls.
        private _goal = _ideal;
        _u set ["fanBack", _back * ([_row, _k * 0.75] select (_hall > 0))];
        private _h = [_knee, _ideal vectorAdd [0, 0, 0.6], 2] call FUNC(rayHits);
        if (_h isNotEqualTo []) then {
            private _hp = (_h select 0) select 0;
            private _len = _knee distance2D _hp;
            _goal = _fut vectorAdd ((_ideal vectorDiff _fut) vectorMultiply (((_len - 0.6) max 0) / ((_fut distance2D _ideal) max 0.01)));
        };
        // Floor there, at about the leader's level?
        private _floor = [_goal vectorAdd [0, 0, 0.8], _goal vectorAdd [0, 0, -1], 3] call FUNC(rayHits);
        if (_floor isNotEqualTo [] && {((_floor select 0) select 1) select 2 > 0.6}) then {
            private _np = (_floor select 0) select 0;
            if (abs ((_np select 2) - (_fut select 2)) < 0.6 && {(_np distance2D _fut) > 0.8}
                && {[_myPos, _np] call FUNC(canWalk)}
            ) then {_fan = _np};
        };
    };
    // The slot was checked walkable in a straight line: the game walks it (smooth).
    _u set ["fanHow", _how min 1];
    _u set ["fan", _fan];
    // 5. Speed: compare with my slot next to where the leader is now, along his heading.
    private _gap = 0;
    if (_fan isNotEqualTo []) then {
        private _hd = getDir _leader;
        private _rel = _myPos vectorDiff _lpos;
        private _along = (_rel select 0) * sin _hd + (_rel select 1) * cos _hd;
        _gap = _along + (_u getOrDefault ["fanBack", GVAR(stackGap)]); // > 0: ahead of my place
    };
    _u set ["fanGap", _gap];
};

private _fan = _u getOrDefault ["fan", []];
if (_fan isNotEqualTo []) exitWith {
    _u set ["wp", (_u get "wp") max _idx];
    private _gap = _u getOrDefault ["fanGap", 0];
    // Ahead of my place: let the leader come up. Well behind: hurry.
    if (_gap > 1.5) exitWith {[_unit, _u] call FUNC(stand)};
    private _p = [_pace, "RUN"] select (_gap < -4);
    if (([_unit, _u, _fan, _p, _dt, _u getOrDefault ["fanHow", 0], 1.5] call FUNC(moveToward)) != 0) then {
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
