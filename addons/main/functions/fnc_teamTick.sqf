#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: one second of a team (see brainTick).
 *  ASSAULT   runs at the enemy by the shortest way (stacking up at doors on the way, see
 *            groupTick), fights when it sees him, searches around where he was if he's
 *            not there.
 *  OVERWATCH follows its assault team about one room behind (where the assault leader
 *            was a little earlier), holds there covering the angles, and fires at the
 *            enemy's position while the assault team moves. Takes over the assault if
 *            the assault team is wiped out.
 *  HOLD      takes a spot near where it is, in its own side's ground, that can see the
 *            enemy's way in (in cover if there is any), and holds it.
 * Teams short of men pick up idle men close by on the way.
 *
 * Arguments:
 * 0: Team <GROUP>
 */
params ["_team"];

private _t = _team getVariable QGVAR(team);
if (isNil "_t") exitWith {GVAR(teams) = GVAR(teams) - [_team]};
private _now = CBA_missionTime;
private _units = (units _team) select {alive _x};
if (_units isEqualTo [] || {!local _team}) exitWith {[_team, "no men left"] call FUNC(teamDisband)};
private _st = _team getVariable QGVAR(state);
if (isNil "_st") exitWith {[_team, "not walked any more"] call FUNC(teamDisband)};
private _leader = leader _team;
private _task = _st get "task";
// A Zeus order (or a waypoint) takes the team over: it stays together, brain hands it on.
if (!(_st getOrDefault ["reacting", false]) && {_task != "HOLD" || {_st getOrDefault ["stayPut", false]}}) exitWith {
    _team setVariable [QGVAR(team), nil];
    _team setVariable [QGVAR(intentLabel), nil];
    GVAR(teams) = GVAR(teams) - [_team];
    {_x setVariable [QGVAR(home), nil]} forEach units _team;
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 given a Zeus order, no longer a team", _now toFixed 1, groupId _team]};
};
private _me = getPosASL _leader;
private _area = [[_me]] call FUNC(findArea);
if (count _area == 0) exitWith {[_team, "left the walk network"] call FUNC(teamDisband)};

// ---------- The enemy ----------
private _en = _t get "enemy";
if (!alive _en || {(_leader knowsAbout _en) < 0.1}) then {
    // Another enemy close to where he was, that the team knows about.
    private _P0 = _t get "P";
    private _next = ((_leader targets [true, GVAR(reachRange)]) select {alive _x && {(_x distance _P0) < 25}}) apply {[_x distance _P0, _x]};
    _next sort true;
    if (_next isNotEqualTo []) then {
        _en = (_next select 0) select 1;
        _t set ["enemy", _en];
    };
};
private _known = alive _en && {(_leader knowsAbout _en) >= 0.1};
if (_known) then {
    private _k = _leader targetKnowledge _en;
    if (time - (_k param [2, -1e9]) < 120 || {time - (_k param [3, -1e9]) < 120}) then {_t set ["lastKnown", _now]};
};
private _job = _t get "job";
private _searching = _now < (_t get "searchUntil");
if (!_searching && {!alive _en || {_now - (_t get "lastKnown") > 120}}) exitWith {
    // Over. An assault team that lost (not killed) him searches the rooms around first.
    if (_job == "ASSAULT" && {alive _en} && {(_t get "searchUntil") < 0} && {GVAR(searchAfter)}) exitWith {
        _t set ["searchUntil", _now + 60];
        [_team, "CLEAR", [_t get "P", 12], true] call FUNC(order);
        _team setVariable [QGVAR(intentLabel), "Assault team: searching where he was"];
    };
    [_team, ["enemy dead", "enemy lost"] select (alive _en)] call FUNC(teamDisband);
};
if (_searching) exitWith {
    if (_task == "HOLD" || {_now >= (_t get "searchUntil") - 1}) then {[_team, "searched"] call FUNC(teamDisband)};
};
private _P = _t get "P";
if (_known) then {_P = getPosASL _en; _t set ["P", _P]};

// Can anyone in the team see him?
private _see = false;
{
    if (_forEachIndex < 4 && {([_x, "VIEW", _en] checkVisibility [eyePos _x, aimPos _en]) > 0.3}) exitWith {_see = true};
} forEach _units;
if (_see) then {_t set ["lastSee", _now]};

// Breadcrumbs of the leader (overwatch follows them).
private _crumbs = _t get "crumbs";
if (((_crumbs select -1) distance _me) > 3) then {
    _crumbs pushBack _me;
    if (count _crumbs > 30) then {_crumbs deleteAt 0};
};

// ---------- Picking up idle men on the way ----------
if (_job != "HOLD" && {count _units < GVAR(teamSize)} && {_now >= (_t getOrDefault ["nextPick", 0])}) then {
    _t set ["nextPick", _now + 3];
    {
        private _g = group _x;
        private _gs = _g getVariable QGVAR(state);
        if (count _units < GVAR(teamSize) && {alive _x} && {!isPlayer _x} && {isNull objectParent _x} && {side _g == side _team}
            && {isNil {_g getVariable QGVAR(team)}} && {!isNil "_gs"} && {_gs getOrDefault ["auto", false]}
            && {(_gs get "task") == "HOLD"} && {!(_gs getOrDefault ["stayPut", false])} && {!(_g getVariable [QGVAR(breachSquad), false])}
            && {abs (((getPosASL _x) select 2) - (_me select 2)) < 2}
            && {([eyePos _leader, eyePos _x] call FUNC(rayHits)) isEqualTo []}
        ) then {
            if (isNil {_x getVariable QGVAR(home)}) then {
                _x setVariable [QGVAR(home), [_g, isGroupDeletedWhenEmpty _g]];
                _g deleteGroupWhenEmpty false;
            };
            [_x] joinSilent _team;
            _units pushBack _x;
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 picked up %3", _now toFixed 1, groupId _team, _x]};
        };
    } forEach (_leader nearEntities ["CAManBase", 8]);
};

private _fnc_go = {
    params ["_to", ["_pace", "RUN"]];
    private _sent = _t get "sent";
    // (Same place: not again while on the way, nor for 8 s after getting as close as it could.)
    if (_sent isNotEqualTo [] && {(_sent distance _to) < 4} && {_task in ["MOVE", "DEFEND"] || {(_me distance _to) < 3} || {_now - (_t getOrDefault ["sentT", -1e9]) < 8}}) exitWith {};
    _t set ["sent", _to];
    _t set ["sentT", _now];
    [_team, "MOVE", [_to, _pace], true] call FUNC(order);
};
private _fnc_stop = {
    if (_task != "HOLD") then {
        [_team, "HOLD", [], true] call FUNC(order);
        _st set ["stayPut", false];
    };
};

// What the label says (Zeus).
private _dz = round ((_P select 2) - (_me select 2));
private _where = switch (true) do {
    case (_dz > 2): {format [", enemy %1 m above", _dz]};
    case (_dz < -2): {format [", enemy %1 m below", -_dz]};
    default {""};
};

switch (_job) do {
    case "ASSAULT": {
        if (_see && {(_leader distance _en) < 15}) then {
            // Close and in sight: fight from here.
            call _fnc_stop;
            _t set ["sent", []];
        } else {
            if (!_see && {_task == "HOLD"} && {(_me distance _P) < 6} && {_now - (_t get "lastSee") > 6}) exitWith {
                // Got there, he isn't: search around.
                _t set ["searchUntil", _now + 60];
                [_team, "CLEAR", [_P, 12], true] call FUNC(order);
            };
            [_P] call _fnc_go;
        };
        _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): %2%3", count _units, ["moving in", "fighting"] select _see, _where]];
    };
    case "OVERWATCH": {
        private _buddy = _t get "buddy";
        if (isNull _buddy || {(units _buddy) findIf {alive _x} == -1} || {isNil {_buddy getVariable QGVAR(team)}}) exitWith {
            // Assault team gone: we take over the assault.
            _t set ["job", "ASSAULT"];
            _t set ["sent", []];
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: %2 takes over the assault", _now toFixed 1, groupId _team]};
        };
        private _bt = _buddy getVariable QGVAR(team);
        private _bl = leader _buddy;
        private _bp = getPosASL _bl;
        // Where the assault leader was, about 12 m (a room) back.
        private _bc = _bt get "crumbs";
        private _spot = [];
        for "_k" from (count _bc - 1) to 0 step -1 do {
            if (_spot isEqualTo [] && {((_bc select _k) distance _bp) >= 12}) then {_spot = _bc select _k};
        };
        if (_spot isEqualTo []) then {
            call _fnc_stop;
        } else {
            if ((_me distance _spot) > 5) then {[_spot] call _fnc_go} else {call _fnc_stop};
        };
        // Covering fire while the assault team moves and nobody sees him.
        private _bs = _buddy getVariable QGVAR(state);
        if (GVAR(overwatch) && {!_see} && {!isNil "_bs"} && {(_bs get "task") == "MOVE"} && {_now >= (_t getOrDefault ["nextCover", 0])}) then {
            _t set ["nextCover", _now + 3 + random 2];
            private _n = 0;
            {
                private _uu = _x getVariable QGVAR(state);
                if (_n < 1 && {!isNil "_uu"} && {(_uu getOrDefault ["mode", ""]) == "STAND"}
                    && {([_x, "VIEW", _en] checkVisibility [eyePos _x, _P vectorAdd [0, 0, 1]]) > 0.15}
                    && {([eyePos _x, eyePos _bl] call FUNC(rayHits)) isNotEqualTo [] || {(_x distance _bl) > 6}}
                ) then {
                    _x doSuppressiveFire (ASLToAGL (_P vectorAdd [0, 0, 1]));
                    _n = _n + 1;
                };
            } forEach _units;
        };
        _team setVariable [QGVAR(intentLabel), format ["Overwatch (%1): %2 %3%4", count _units, ["moving up behind", "covering"] select (_task == "HOLD"), groupId _buddy, _where]];
    };
    case "HOLD": {
        // A spot near here that can see his way in, not in enemy ground. Picked again if
        // he moved a lot.
        if ((_t getOrDefault ["holdP", []]) isEqualTo [] || {((_t get "holdP") distance _P) > 15}) then {
            _t set ["holdP", _P];
            private _spots = [_area, _me, _P, _en, 8, false] call FUNC(intentSpots);
            private _terr = _area getOrDefault ["terr", createHashMap];
            private _cells = _area get "cells";
            private _best = [];
            private _bestS = -1e9;
            {
                _x params ["_q", "_los", "_cover"];
                private _d = _q distance _me;
                if (_d > 20) then {continue};
                // Enemy ground (they were seen there lately): not there.
                private _bad = false;
                {
                    if (((_terr getOrDefault [[side _team, _x select 3], [0, 0]]) select 0) < 0) then {_bad = true};
                } forEach (_cells getOrDefault [[floor (_q select 0), floor (_q select 1)], []]);
                if (_bad) then {continue};
                private _s = ([0, 30] select _los) + ([0, 15] select _cover) - _d;
                if (_s > _bestS) then {_bestS = _s; _best = _q};
            } forEach _spots;
            _t set ["holdSpot", _best];
        };
        private _spot = _t getOrDefault ["holdSpot", []];
        if (_spot isNotEqualTo [] && {(_me distance _spot) > 2.5} && {!_see}) then {[_spot] call _fnc_go} else {call _fnc_stop};
        _team setVariable [QGVAR(intentLabel), format ["Hold team (%1): %2%3", count _units, ["taking position", "holding"] select (_task == "HOLD"), _where]];
    };
};
