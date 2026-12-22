#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain: one second of a team (see brainTick).
 *  IDLE      stands by. One team per side after the other takes a defensive position close
 *            by (a doorway, or a long view from beside a wall), then stays there watching it.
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
private _area = [_leader] call FUNC(areaOf);
if (count _area == 0) exitWith {[_team, "left the walk network"] call FUNC(teamDisband)};
private _job = _t get "job";
// Under or beside the structure, with nothing to walk on, for 8 s: back to its own AI.
if ([_me] call FUNC(onMesh)) then {_t set ["onT", _now]};
if (_task == "HOLD" && {_now - (_t getOrDefault ["onT", _t get "made"]) > 8}) exitWith {
    ["offmesh", ["team %1 at %2 is off the network's floor: let go", groupId _team, _me apply {round _x}]] call FUNC(debugLog);
    [_team, "off the walk network's floor"] call FUNC(teamDisband);
};
private _n = count _units;

// Breadcrumbs of the leader (overwatch follows them).
private _crumbs = _t get "crumbs";
if (_crumbs isEqualTo [] || {((_crumbs select -1) distance _me) > 3}) then {
    _crumbs pushBack _me;
    if (count _crumbs > 30) then {_crumbs deleteAt 0};
};

// Going through a door: no new orders until the room is clear (or it drags on: every
// phase but the last look around ends by itself within 20 s).
private _entry = _st getOrDefault ["entry", createHashMap];
if (count _entry > 0 && {_now - (_entry get "t") < 30}) exitWith {
    if !(_entry getOrDefault ["brainWaits", false]) then {
        _entry set ["brainWaits", true];
        ["breach", ["%1: squad brain (%2) waits until it's through the door", groupId _team, _job]] call FUNC(debugLog);
    };
    _t set ["lastKnown", _now];
};

// Falling back from where another team wants to throw a grenade (nadeClear).
if (_now < (_t getOrDefault ["backUntil", -1])) exitWith {
    _t set ["lastKnown", _now];
    _team setVariable [QGVAR(intentLabel), format ["Team (%1): clear of a friendly grenade", _n]];
};

// Its leader is stepping aside for another team: a moment.
if ("aside" in (_leader getVariable [QGVAR(state), createHashMap])) exitWith {};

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
    _t set ["sent", []];
};
// A spot that turned out to have no real view of him, or no way there: not used again for
// this contact (nor the network spot it belongs to).
private _fnc_bad = {
    params ["_q", ["_base", []], ["_why", "sees nothing from"]];
    private _bad = _t getOrDefault ["bad", []];
    _bad pushBack _q;
    if (_base isNotEqualTo []) then {_bad pushBack _base};
    while {count _bad > 16} do {_bad deleteAt 0};
    _t set ["bad", _bad];
    ["reach", ["team %1 %2 %3: trying another spot (%4 ruled out)", groupId _team, _why, _q apply {round _x}, count _bad]] call FUNC(debugLog);
};
// Sent there, stopped short of it: there's no way (or it keeps getting stuck).
private _fnc_noWay = {
    params ["_q"];
    private _sent = _t get "sent";
    _task == "HOLD" && {_sent isNotEqualTo []} && {(_sent distance _q) < 4} && {
        private _dt = _now - (_t getOrDefault ["sentT", _now]);
        _dt > 8 || {_dt > 2 && {_st getOrDefault ["partial", false]}}
    }
};
private _fnc_idle = {
    params ["_why"];
    _t set ["job", "IDLE"];
    _t set ["enemy", objNull];
    _t set ["buddy", grpNull];
    _t set ["sent", []];
    _t set ["settled", -1];
    _t set ["bad", []];
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: team %2 standing by (%3)", _now toFixed 1, groupId _team, _why]};
};

// ---------- Standing by ----------
if (_job == "IDLE") exitWith {
    // One team per side at a time goes to a hold position by a doorway close by, then the
    // next; each stays there a while before it may move again.
    private _next = missionNamespace getVariable [QGVAR(nextSettle), createHashMap];
    GVAR(nextSettle) = _next;
    private _settled = _t get "settled";
    private _holdPos = _t getOrDefault ["holdPos", []];
    private _at = _holdPos isNotEqualTo [] && {(_holdPos distance _me) < 3};
    // (At its position it stays; elsewhere it looks for one again after a while.)
    if ((_settled < 0 || {!_at && {_now - _settled > 60 + random 60}}) && {_task == "HOLD"} && {_now >= (_next getOrDefault [side _team, 0])}) then {
        _next set [side _team, _now + 3];
        _t set ["settled", _now];
        private _spot = [_team, _area] call FUNC(teamHoldSpot);
        if (_spot isNotEqualTo [] && {(_spot distance _me) > 2}) then {
            _t set ["sentT", -1e9];
            [_spot, "WALK"] call _fnc_go;
        } else {
            // Already there: the others take their spots around it.
            if (_spot isNotEqualTo []) then {_st set ["spread", []]};
        };
    };
    // In position: the leader watches the way in.
    if (_at && {_task == "HOLD"} && {!(_t getOrDefault ["holdWatch", false])}) then {
        _t set ["holdWatch", true];
        _leader doWatch (ASLToAGL ((_t getOrDefault ["holdLook", _me]) vectorAdd [0, 0, 1.3]));
    };
    _team setVariable [QGVAR(intentLabel), format ["Team (%1): %2", _n, [["standing by", "holding a position"] select _at, "taking a hold position"] select (_task == "MOVE")]];
};

// ---------- The enemy ----------
private _en = _t get "enemy";
if (!alive _en || {(_leader knowsAbout _en) < 0.1}) then {
    // Another enemy close to where he was, that the team knows about.
    private _P0 = _t get "P";
    private _nx = ((_leader targets [true, GVAR(reachRange)]) select {alive _x}) apply {
        private _kp = [_leader, _x] call FUNC(knownPos);
        [if (_kp isEqualTo []) then {1e9} else {_kp distance _P0}, _x]
    };
    _nx = _nx select {(_x select 0) < 30};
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
// Can anyone in the team see him?
private _see = false;
{
    if (_forEachIndex < 4 && {([_x, "VIEW", _en] checkVisibility [eyePos _x, aimPos _en]) > 0.3}) exitWith {_see = true};
} forEach _units;
if (_see) then {_t set ["lastSee", _now]};
// Where he is: only while someone sees him. Else where he was last seen or heard (what the
// game's own AI knows, when that's news), not where he really is.
if (_known) then {
    if (_see) then {
        _P = getPosASL _en;
        [_team, _en, _P] call FUNC(noteEnemy);
    } else {
        private _kp = [_leader, _en] call FUNC(knownPos);
        if (_kp isNotEqualTo [] && {(_t getOrDefault ["heardP", []]) isEqualTo [] || {((_t get "heardP") distance _kp) > 1}}) then {
            _t set ["heardP", _kp];
            _P = _kp;
        };
    };
    _t set ["P", _P];
    if (GVAR(debug) && {_see isNotEqualTo (_t getOrDefault ["sawHim", false]) || {!_see && {((_t getOrDefault ["logP", [0, 0, -1e6]]) distance _P) > 5}}}) then {
        _t set ["sawHim", _see];
        _t set ["logP", _P];
        ["lastknown", [["team %1 lost sight of %2: works from where he was last seen or heard, %3 (%4 m from where he really is)", "team %1 sees %2 at %3"] select _see, groupId _team, _en, _P apply {round _x}, round (_P distance (getPosASL _en))]] call FUNC(debugLog);
    };
};

// ---------- Picking up lone men on the way ----------
if (_job in ["ASSAULT", "OVERWATCH"] && {_n < GVAR(teamSize)} && {_now >= (_t getOrDefault ["nextPick", 0])}) then {
    _t set ["nextPick", _now + 3];
    {
        private _g = group _x;
        private _gt = _g getVariable QGVAR(team);
        if (_n < GVAR(teamSize) && {_g != _team} && {alive _x} && {!([_x] call FUNC(handsOff))} && {isNull objectParent _x} && {side _g == side _team}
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
        if ((_see || {_now - (_t get "lastSee") < 8}) && {[_team, _P, _see] call FUNC(teamNade)}) exitWith {
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): grenade%2", _n, _where]];
        };
        if (_see && {(_leader distance _en) < 15}) exitWith {
            // Close and in sight: fight from here.
            call _fnc_stop;
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): fighting%2", _n, _where]];
        };
        // A spot on his floor (within 2 m of his height) that it can reach and that can see
        // him, however long the way there; picked again when he moves.
        private _aSpot = _t getOrDefault ["aSpot", []];
        if ((_aSpot isEqualTo [] && {!(_t getOrDefault ["noWay", false])}) || {((_t getOrDefault ["aP", [0, 0, -1e6]]) distance _P) > 6} || {_t getOrDefault ["noWay", false] && {_now - (_t getOrDefault ["aT", _now]) > 30}}) then {
            // (No way to him last time: links open again, so another look every 30 s.)
            if (_t getOrDefault ["noWay", false]) then {_t set ["bad", []]};
            _t set ["aT", _now];
            _t set ["aP", _P];
            private _spots = [_area, _me, _P, _en, 6, false, true, _t getOrDefault ["bad", []], _st getOrDefault ["skip", []]] call FUNC(intentSpots);
            private _first = _spots param [0, []];
            // (None sees him: the closest spot on his floor. None on his floor reachable:
            // no way to him from here.)
            _aSpot = _first param [0, []];
            _t set ["aSpot", _aSpot];
            _t set ["aBase", _first param [3, []]];
            _t set ["aLos", _first param [1, false]];
            _t set ["noWay", _aSpot isEqualTo []];
            if (_aSpot isEqualTo []) then {["reach", ["team %1: nowhere on his floor it can walk to, covering", groupId _team]] call FUNC(debugLog)};
            _t set ["atT", -1];
        };
        if (_t getOrDefault ["noWay", false]) exitWith {
            // He's on a floor we can't reach and no spot here sees him: hold and cover.
            call _fnc_stop;
            _team setVariable [QGVAR(intentLabel), format ["Assault team (%1): no way to him, covering%2", _n, _where]];
        };
        if ((_me distance _aSpot) >= 3 && {[_aSpot] call _fnc_noWay}) exitWith {
            [_aSpot, _t getOrDefault ["aBase", []], "can't get to"] call _fnc_bad;
            _t set ["aSpot", []];
            _t set ["sent", []];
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
            [_aSpot, _t getOrDefault ["aBase", []]] call _fnc_bad;
            _t set ["aSpot", []];
        };
        if (!_see && {_now - (_t get "lastSee") > 6} && {_task == "HOLD"}) then {
            if (abs ((_P select 2) - (_me select 2)) < 2.5) then {
                if ((_me distance _P) < 6) then {
                    _t set ["searchUntil", _now + 60];
                    [_team, "CLEAR", [_P, 12], true] call FUNC(order);
                } else {
                    _t set ["aSpot", _P];
                    _t set ["aBase", []];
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
                    // (Covering fire spreads: nobody friendly anywhere near the line.)
                    && {!GVAR(checkFire) || {isNull ([_x, _P vectorAdd [0, 0, 1], 1.2] call FUNC(friendsOnLine))}}
                ) then {
                    _uu set ["coverP", _P vectorAdd [0, 0, 1]];
                    _uu set ["coverUntil", _now + 6];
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
            private _spots = [_area, _me, _P, _en, 8, false, false, _t getOrDefault ["bad", []], _st getOrDefault ["skip", []]] call FUNC(intentSpots);
            private _terr = _area getOrDefault ["terr", createHashMap];
            private _cells = _area get "cells";
            private _best = [];
            private _bestS = -1e9;
            private _base = [];
            private _bestLos = false;
            {
                _x params ["_q", "_los", "_cover", ["_spotAt", []]];
                private _d = _q distance _me;
                if (_d > 20) then {continue};
                // Enemy ground (they were seen there lately): not there.
                private _bad = false;
                {
                    if (((_terr getOrDefault [[side _team, _x select 3], [0, 0]]) select 0) < 0) then {_bad = true};
                } forEach (_cells getOrDefault [[floor (_q select 0), floor (_q select 1)], []]);
                if (_bad) then {continue};
                private _s = ([0, 30] select _los) + ([0, 15] select _cover) - _d;
                if (_s > _bestS) then {_bestS = _s; _best = _q; _base = _spotAt; _bestLos = _los};
            } forEach _spots;
            // None of them will do: any defensive spot close by that looks his way.
            if (_best isEqualTo []) then {
                _best = [_team, _area, _P] call FUNC(teamHoldSpot);
                _bestLos = false;
            };
            _t set ["holdSpot", _best];
            _t set ["holdBase", _base];
            _t set ["holdLos", _bestLos];
            // Caught in the open: the first seconds go to getting there, not to standing and
            // shooting (see engageTick).
            if (_best isNotEqualTo [] && {(_me distance _best) > 2.5}) then {_st set ["dashUntil", _now + 6]};
        };
        private _spot = _t getOrDefault ["holdSpot", []];
        if (_spot isNotEqualTo [] && {(_me distance _spot) > 2.5} && {[_spot] call _fnc_noWay}) exitWith {
            [_spot, _t getOrDefault ["holdBase", []], "can't get to"] call _fnc_bad;
            _t set ["holdP", []];
            _t set ["sent", []];
        };
        // (Seeing him on the way doesn't cancel it: men who see him stop to shoot, then go on.
        // Only with him right on top of them do they fight where they are.)
        if (_spot isNotEqualTo [] && {(_me distance _spot) > 2.5} && {!_see || {(_leader distance _en) > 10}}) then {[_spot] call _fnc_go} else {call _fnc_stop};
        // Held a spot that should see him a while and never did: another one. (A spot that
        // only covers his way in is kept.)
        if (_spot isNotEqualTo [] && {_task == "HOLD"} && {(_me distance _spot) <= 2.5}) then {
            if ((_t getOrDefault ["holdAt", -1]) < 0) then {_t set ["holdAt", _now]};
            if (!_see && {_t getOrDefault ["holdLos", false]} && {_now - (_t get "holdAt") > 5} && {_now - (_t get "lastSee") > 5} && {((_t get "holdP") distance _P) < 3}) then {
                [_spot, _t getOrDefault ["holdBase", []]] call _fnc_bad;
                _t set ["holdP", []];
            };
        };
        _team setVariable [QGVAR(intentLabel), format ["Hold team (%1): %2%3", _n, ["taking position", "holding"] select (_task == "HOLD"), _where]];
    };
};
