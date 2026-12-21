#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: one second of a team (see brainTick).
 *  IDLE      stands by. Now and then (one team per side at a time) it takes a hold
 *            position covering a doorway close by, then stays there.
 *  ASSAULT   goes to a spot it can reach that can see the enemy (a window, a doorway,
 *            a corner), stacking up at doors on the way (see groupTick), fights from
 *            there, then pushes on to where he is if it can't see him. If no spot on
 *            its side can see him and he's on a floor it can't reach, it holds and
 *            covers instead of standing under him. Searches the rooms around where he
 *            was if he's gone.
 *  OVERWATCH follows its assault team about one room behind (where the assault leader
 *            was a little earlier), holds there covering the angles, and fires at the
 *            enemy's position while the assault team moves. Takes over the assault if
 *            the assault team is wiped out.
 *  HOLD      takes a spot near where it is, in its own side's ground, that can see the
 *            enemy's way in (in cover if there is any), and holds it.
 * When the contact is over the team stands by again (IDLE).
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
// A Zeus order (or a waypoint) takes the team over: it stays together but leaves the brain.
if (!(_st getOrDefault ["reacting", false]) && {_task != "HOLD" || {_st getOrDefault ["stayPut", false]}}) exitWith {
    [_team, "given a Zeus order"] call FUNC(teamDisband);
};
private _me = getPosASL _leader;
private _area = [[_me]] call FUNC(findArea);
if (count _area == 0) exitWith {[_team, "left the walk network"] call FUNC(teamDisband)};
private _job = _t get "job";
private _n = count _units;

// Breadcrumbs of the leader (overwatch follows them).
private _crumbs = _t get "crumbs";
if (_crumbs isEqualTo [] || {((_crumbs select -1) distance _me) > 3}) then {
    _crumbs pushBack _me;
    if (count _crumbs > 30) then {_crumbs deleteAt 0};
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
        // One spot per man, a few metres apart, each facing his way in (not all on the
        // leader's spot).
        private _P = _t getOrDefault ["P", []];
        if (_P isNotEqualTo [] && {_n > 1} && {(_t get "job") != "IDLE"}) then {
            _st set ["teamSlots", [_area, _leader, _n - 1, _P] call FUNC(defendSlots)];
        } else {
            _st set ["teamSlots", []];
        };
        _st set ["spread", []];
    };
    _t set ["sent", []];
};
// A spot that turned out to have no real view of him: not used again for this contact.
private _fnc_bad = {
    params ["_q"];
    private _bad = _t getOrDefault ["bad", []];
    _bad pushBack _q;
    if (count _bad > 8) then {_bad deleteAt 0};
    _t set ["bad", _bad];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 sees nothing from %3, trying another spot", _now toFixed 1, groupId _team, _q apply {round _x}]};
};
private _fnc_idle = {
    params ["_why"];
    _t set ["job", "IDLE"];
    _t set ["enemy", objNull];
    _t set ["buddy", grpNull];
    _t set ["sent", []];
    _t set ["settled", -1];
    _t set ["bad", []];
    _st set ["teamSlots", []];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 standing by (%3)", _now toFixed 1, groupId _team, _why]};
};

// ---------- Standing by ----------
if (_job == "IDLE") exitWith {
    // One team per side at a time goes to a hold position by a doorway close by, then the
    // next; each stays there a while before it may move again.
    private _next = missionNamespace getVariable [QGVAR(nextSettle), createHashMap];
    GVAR(nextSettle) = _next;
    private _settled = _t get "settled";
    if ((_settled < 0 || {_now - _settled > 150 + random 60}) && {_task == "HOLD"} && {_now >= (_next getOrDefault [side _team, 0])}) then {
        _next set [side _team, _now + 6];
        _t set ["settled", _now];
        private _spot = [_team, _area] call FUNC(teamHoldSpot);
        if (_spot isNotEqualTo [] && {(_spot distance _me) > 2}) then {
            _t set ["sentT", -1e9];
            [_spot, "WALK"] call _fnc_go;
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 takes a hold position at %3", _now toFixed 1, groupId _team, _spot apply {round _x}]};
        };
    };
    _team setVariable [QGVAR(intentLabel), format ["Team (%1): %2", _n, ["standing by", "taking a hold position"] select (_task == "MOVE")]];
};

// ---------- The enemy ----------
private _en = _t get "enemy";
if (!alive _en || {(_leader knowsAbout _en) < 0.1}) then {
    // Another enemy close to where he was, that the team knows about.
    private _P0 = _t get "P";
    private _nx = ((_leader targets [true, GVAR(reachRange)]) select {alive _x && {(_x distance _P0) < 30}}) apply {[_x distance _P0, _x]};
    _nx sort true;
    if (_nx isNotEqualTo []) then {
        _en = (_nx select 0) select 1;
        _t set ["enemy", _en];
        _t set ["aSpot", []];
    };
};
private _known = alive _en && {(_leader knowsAbout _en) >= 0.1};
if (_known) then {
    private _k = _leader targetKnowledge _en;
    if (time - (_k param [2, -1e9]) < 120 || {time - (_k param [3, -1e9]) < 120}) then {_t set ["lastKnown", _now]};
};
private _searching = _now < (_t get "searchUntil");
if (!_searching && {!alive _en || {_now - (_t get "lastKnown") > 120}}) exitWith {
    // Over. An assault team that lost (not killed) him searches the rooms around first.
    if (_job == "ASSAULT" && {alive _en} && {(_t get "searchUntil") < 0} && {GVAR(searchAfter)}) exitWith {
        _t set ["searchUntil", _now + 60];
        [_team, "CLEAR", [_t get "P", 12], true] call FUNC(order);
        _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): searching where he was", _n]];
    };
    [["enemy dead", "enemy lost"] select (alive _en)] call _fnc_idle;
    call _fnc_stop;
};
if (_searching) exitWith {
    if (_task == "HOLD" || {_now >= (_t get "searchUntil") - 1}) then {
        _t set ["searchUntil", -1];
        ["searched"] call _fnc_idle;
        call _fnc_stop;
    };
};
private _P = _t get "P";
if (_known) then {_P = getPosASL _en; _t set ["P", _P]};

// Can anyone in the team see him?
private _see = false;
{
    if (_forEachIndex < 4 && {([_x, "VIEW", _en] checkVisibility [eyePos _x, aimPos _en]) > 0.3}) exitWith {_see = true};
} forEach _units;
if (_see) then {_t set ["lastSee", _now]};

// ---------- Picking up lone men on the way ----------
if (_job in ["ASSAULT", "OVERWATCH"] && {_n < GVAR(teamSize)} && {_now >= (_t getOrDefault ["nextPick", 0])}) then {
    _t set ["nextPick", _now + 3];
    {
        private _g = group _x;
        private _gt = _g getVariable QGVAR(team);
        if (_n < GVAR(teamSize) && {_g != _team} && {alive _x} && {!isPlayer _x} && {isNull objectParent _x} && {side _g == side _team}
            && {!isNil "_gt"} && {(_gt get "job") == "IDLE"} && {({alive _x} count units _g) == 1}
            && {abs (((getPosASL _x) select 2) - (_me select 2)) < 2}
            && {([eyePos _leader, eyePos _x] call FUNC(rayHits)) isEqualTo []}
        ) then {
            [_x] joinSilent _team;
            [_g, "picked up by another team"] call FUNC(teamDisband);
            _units pushBack _x;
            _n = _n + 1;
            if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 picked up %3", _now toFixed 1, groupId _team, _x]};
        };
    } forEach (_leader nearEntities ["CAManBase", 8]);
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
        if (_see && {(_leader distance _en) < 15}) exitWith {
            // Close and in sight: fight from here.
            call _fnc_stop;
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): fighting%2", _n, _where]];
        };
        // A spot on his floor (within 2 m of his height) that it can reach and that can see
        // him, however long the way there; picked again when he moves.
        private _aSpot = _t getOrDefault ["aSpot", []];
        if (_aSpot isEqualTo [] || {((_t getOrDefault ["aP", [0, 0, -1e6]]) distance _P) > 6}) then {
            _t set ["aP", _P];
            private _spots = [_area, _me, _P, _en, 6, false, true, _t getOrDefault ["bad", []]] call FUNC(intentSpots);
            private _first = _spots param [0, []];
            // (None sees him: the closest spot on his floor. None on his floor reachable:
            // no way to him from here.)
            _aSpot = _first param [0, []];
            _t set ["aSpot", _aSpot];
            _t set ["aLos", _first param [1, false]];
            _t set ["noWay", _aSpot isEqualTo []];
            _t set ["atT", -1];
        };
        if (_t getOrDefault ["noWay", false]) exitWith {
            // He's on a floor we can't reach and no spot here sees him: hold and cover.
            call _fnc_stop;
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): no way to him, covering%2", _n, _where]];
        };
        if ((_me distance _aSpot) >= 3) exitWith {
            [_aSpot] call _fnc_go;
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): %2%3", _n, ["moving in", "moving in, fighting"] select _see, _where]];
        };
        // At the spot. Can't see him for a while: a spot that should have seen him is
        // dropped (another one next); else push on to where he is, or search around if he
        // isn't there.
        if (_task == "HOLD" && {(_t getOrDefault ["atT", -1]) < 0}) then {_t set ["atT", _now]};
        if (!_see && {_t getOrDefault ["aLos", false]} && {_task == "HOLD"} && {_now - (_t get "atT") > 5} && {_now - (_t get "lastSee") > 5}) exitWith {
            [_aSpot] call _fnc_bad;
            _t set ["aSpot", []];
        };
        if (!_see && {_now - (_t get "lastSee") > 6} && {_task == "HOLD"}) then {
            if (abs ((_P select 2) - (_me select 2)) < 2.5) then {
                if ((_me distance _P) < 6) then {
                    _t set ["searchUntil", _now + 60];
                    [_team, "CLEAR", [_P, 12], true] call FUNC(order);
                } else {
                    _t set ["aSpot", _P];
                    _t set ["aLos", false];
                    _t set ["atT", -1];
                    [_P] call _fnc_go;
                };
            };
        } else {
            call _fnc_stop;
        };
        _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): %2%3", _n, ["in position", "fighting"] select _see, _where]];
    };
    case "OVERWATCH": {
        private _buddy = _t get "buddy";
        if (isNull _buddy || {(units _buddy) findIf {alive _x} == -1} || {((_buddy getVariable [QGVAR(team), createHashMap]) getOrDefault ["job", ""]) != "ASSAULT"}) exitWith {
            // Assault team gone: we take over the assault.
            _t set ["job", "ASSAULT"];
            _t set ["sent", []];
            _t set ["aSpot", []];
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
        if (_spot isEqualTo [] || {(_me distance _spot) <= 5}) then {call _fnc_stop} else {[_spot] call _fnc_go};
        // Covering fire while the assault team moves and nobody sees him.
        private _bs = _buddy getVariable QGVAR(state);
        if (GVAR(overwatch) && {!_see} && {!isNil "_bs"} && {(_bs get "task") == "MOVE"} && {_now >= (_t getOrDefault ["nextCover", 0])}) then {
            _t set ["nextCover", _now + 3 + random 2];
            private _done = false;
            {
                private _uu = _x getVariable QGVAR(state);
                if (!_done && {!isNil "_uu"} && {(_uu getOrDefault ["mode", ""]) == "STAND"}
                    && {([_x, "VIEW", _en] checkVisibility [eyePos _x, _P vectorAdd [0, 0, 1]]) > 0.15}
                    && {([eyePos _x, eyePos _bl] call FUNC(rayHits)) isNotEqualTo [] || {(_x distance _bl) > 6}}
                ) then {
                    _x doSuppressiveFire (ASLToAGL (_P vectorAdd [0, 0, 1]));
                    _done = true;
                };
            } forEach _units;
        };
        _team setVariable [QGVAR(intentLabel), format ["Overwatch (%1): %2 %3%4", _n, ["moving up behind", "covering"] select (_task == "HOLD"), groupId _buddy, _where]];
    };
    case "HOLD": {
        // A spot near here that can see his way in, not in enemy ground. Picked again if
        // he moved a lot.
        if ((_t getOrDefault ["holdP", []]) isEqualTo [] || {((_t get "holdP") distance _P) > 15}) then {
            _t set ["holdP", _P];
            _t set ["holdAt", -1];
            private _spots = [_area, _me, _P, _en, 8, false, false, _t getOrDefault ["bad", []]] call FUNC(intentSpots);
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
        // Held a spot a while and never saw him from it: another one.
        if (_spot isNotEqualTo [] && {_task == "HOLD"} && {(_me distance _spot) <= 2.5}) then {
            if ((_t getOrDefault ["holdAt", -1]) < 0) then {_t set ["holdAt", _now]};
            if (!_see && {_now - (_t get "holdAt") > 5} && {_now - (_t get "lastSee") > 5} && {((_t get "holdP") distance _P) < 3}) then {
                [_spot] call _fnc_bad;
                _t set ["holdP", []];
            };
        };
        _team setVariable [QGVAR(intentLabel), format ["Hold team (%1): %2%3", _n, ["taking position", "holding"] select (_task == "HOLD"), _where]];
    };
};
