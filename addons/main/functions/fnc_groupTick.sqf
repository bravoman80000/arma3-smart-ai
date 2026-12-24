#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * One frame of a smart group: Zeus waypoints, the leader's task, followers, fighting.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Frame time <NUMBER>
 *
 * Return Value:
 * Still smart (false = return the group to normal AI) <BOOL>
 */
params ["_group", "_state", "_dt"];

// Members: new AI joining the group become smart too.
private _units = [];
{
    if (alive _x && {local _x} && {!([_x] call FUNC(handsOff))}) then {
        if (isNil {_x getVariable QGVAR(state)}) then {[_x] call FUNC(prepareUnit)};
        _units pushBack _x;
    };
} forEach units _group;
if (_units isEqualTo []) exitWith {false};

private _now = CBA_missionTime;
private _leader = [_units select 0, leader _group] select (leader _group in _units);

// Leader changed (killed): the new one picks the task up from where he is.
if (_state get "leader" != _leader) then {
    _state set ["leader", _leader];
    _state set ["trailId", (_state get "trailId") + 1];
    _state set ["trail", [[getPosASL _leader, EDGE_WALK, [], -1, -1]]];
    private _skip = [];
    if (_units findIf {!([_x] call FUNC(canClimb))} != -1) then {
        _skip = [EDGE_CLIMB, EDGE_DROP, EDGE_VAULT, EDGE_LADDER, EDGE_JUMP];
    };
    _state set ["skip", _skip];
    if ((_state get "task") in ["MOVE", "HUNT"]) then {_state set ["needPlan", true]};
    if ((_state get "task") == "CLEAR") then {_state set ["path", []]};
};

// A new Zeus waypoint takes a squad brain team out of the brain until it gets there (teams
// are only made of groups with no waypoints left, so one that has any got it since).
if (!isNil {_group getVariable QGVAR(team)} && {count waypoints _group > 1} && {(currentWaypoint _group) < count waypoints _group}) then {
    [_group, "given a Zeus waypoint"] call FUNC(teamDisband);
    ["waypoint", ["%1 leaves the squad brain for its Zeus waypoint %2 of %3 at %4", groupId _group, currentWaypoint _group, count waypoints _group - 1, (waypointPosition [_group, currentWaypoint _group]) apply {round _x}]] call FUNC(debugLog);
};

// Walked automatically inside a walk network: its own AI picks where to go.
if (_state getOrDefault ["auto", false] && {!([_group, _state, _leader] call FUNC(autoTick))}) exitWith {false};

// New Zeus waypoints win over the group's current order: it goes back to its own AI,
// which follows them (guided through walk networks). Waypoints are never deleted.
private _wpCount = count waypoints _group;
if (_wpCount > (_state getOrDefault ["wpCount", _wpCount]) && {!(_state getOrDefault ["auto", false]) || {!(_state getOrDefault ["reacting", false])}} && {(_state get "task") != "HOLD" || {_state getOrDefault ["stayPut", false]}}) then {
    _state set ["wpCount", _wpCount];
    [_group, "HOLD", [], false, false] call FUNC(order);
    ["waypoint", ["%1: new Zeus waypoint wins over the order it had", groupId _group]] call FUNC(debugLog);
};
_state set ["wpCount", _wpCount];

// With no order to carry out, the group is normal Arma AI (or LAMBS) everywhere, guided
// through walk networks like any AI. Hunting out in the open it is normal AI too.
if (_now >= (_state getOrDefault ["nextOut", 0])) then {
    _state set ["nextOut", _now + 1];
    _state set ["leaderOut", [getPosASL _leader] call FUNC(outdoors)];
};
// Out in the open with nothing special to do, the group is normal Arma AI. Inside, and
// for orders, TrueNavMesh walks it.
// (A group only given a Zeus order, not walked automatically, is its own AI again, guided,
// once the order is done, inside too.)
private _wantEngine = !(_state get "planning") && {
    ((_state get "task") == "HOLD" && {!(_state getOrDefault ["stayPut", false])}
        && {!(_state getOrDefault ["auto", false]) || {GVAR(normalOutside) && {_state getOrDefault ["leaderOut", false]}}})
    || {GVAR(normalOutside) && {(_state get "task") == "HUNT"} && {_state getOrDefault ["huntOut", false]} && {_state getOrDefault ["leaderOut", false]}}
};
[_group, _state, _wantEngine] call FUNC(engineMode);

// Walked by TrueNavMesh but standing still (holding, dug in): the game's own cover
// behaviour comes back on, so men lean and peek out and take cover where they stand
// (pathing stays off, so it doesn't walk them off). Off again as soon as they move.
private _still = !_wantEngine && {(_state get "task") in ["HOLD", "DEFEND"]};
if ((_state getOrDefault ["coverOn", false]) isNotEqualTo _still) then {
    _state set ["coverOn", _still];
    {
        if (!isNil {_x getVariable QGVAR(coverAnchor)}) then {
            _x setVariable [QGVAR(coverAnchor), nil];
            if (!_wantEngine) then {_x disableAI "PATH"};
        };
        if (alive _x && {!([_x] call FUNC(handsOff))}) then {
            if (_still) then {
                _x enableAI "COVER";
                _x enableAI "SUPPRESSION";
            } else {
                _x disableAI "COVER";
                _x disableAI "SUPPRESSION";
            };
        };
    } forEach units _group;
};

// Once a second: crouched while enemies are about, stance, and small cover moves.
if (!_wantEngine && {_now >= (_state getOrDefault ["nextStance", 0])}) then {
    _state set ["nextStance", _now + 1];
    private _alert = GVAR(crouchInContact) && {
        !isNil {_group getVariable QGVAR(intent)} || {!isNil {_group getVariable QGVAR(intentParent)}} || {!isNil {_group getVariable QGVAR(team)}}
        || {!isNull (_leader findNearestEnemy _leader)}
    };
    private _task = _state get "task";
    private _posMode = switch (true) do {
        case (_task == "DEFEND"): {"MIDDLE"};
        case (_still): {"AUTO"};
        case (_alert): {"MIDDLE"};
        default {"UP"};
    };
    private _setPos = (_state getOrDefault ["posMode", ""]) != _posMode;
    _state set ["posMode", _posMode];
    private _area = createHashMap;
    {
        private _uu = _x getVariable QGVAR(state);
        if (!isNil "_uu") then {
            if ((_x getVariable [QGVAR(crouch), false]) isNotEqualTo _alert) then {_x setVariable [QGVAR(crouch), _alert]};
            // (Not Webknight's Covenant: their own AI sets their stance.)
            if (_setPos && {isNil {_x getVariable "WBK_AI_AttachedHandlers"}}) then {_x setUnitPos _posMode};
            // Cover moves: pathing on while he stands, so the game's cover behaviour can
            // move him a little. Back he comes if he goes too far, up or down, or off the mesh.
            private _anchor = _x getVariable QGVAR(coverAnchor);
            // (Not the leader: a stop order would cut him off from his own AI's moves, see autoTick.
            // Not Webknight's units: with pathing on, their own scripts send them straight at the
            // enemy, into the walls between.)
            if (_still && {GVAR(coverMoves)} && {_x != _leader} && {isNil {_x getVariable "WBK_AI_AttachedHandlers"}} && {isNil {_x getVariable "WBK_CovieAI"}} && {(_uu getOrDefault ["mode", ""]) == "STAND"} && {!(_uu getOrDefault ["planning", false])}
                && {(_uu getOrDefault ["peek", []]) isEqualTo []} && {_now >= (_x getVariable [QGVAR(coverCool), 0])}
            ) then {
                private _p = getPosASL _x;
                // (Taken by a grav lift: where he comes out is his place now.)
                if ((_x getVariable [QGVAR(teleportUntil), -1e9]) > _now) exitWith {_x setVariable [QGVAR(coverAnchor), nil]};
                if (isNil "_anchor") exitWith {
                    _x setVariable [QGVAR(coverAnchor), _p];
                    _x enableAI "PATH";
                    doStop _x;
                };
                if !(_x checkAIFeature "PATH") then {_x enableAI "PATH"};
                if (count _area == 0) then {_area = [[_p]] call FUNC(findArea)};
                private _onMesh = count _area == 0 || {
                    private _cells = _area get "cells";
                    private _ok = false;
                    for "_dx" from -1 to 1 do {
                        for "_dy" from -1 to 1 do {
                            if (!_ok) then {
                                _ok = ((_cells getOrDefault [[floor (_p select 0) + _dx, floor (_p select 1) + _dy], []]) findIf {abs ((_x select 2) - (_p select 2)) < 0.8}) != -1;
                            };
                        };
                    };
                    _ok
                };
                private _far = (_p distance2D _anchor) > 4;
                private _level = abs ((_p select 2) - (_anchor select 2)) > 1.5;
                if (_far || {_level} || {!_onMesh}) then {
                    _x disableAI "PATH";
                    doStop _x;
                    if (_level || {!_onMesh}) then {
                        _x setVelocity [0, 0, 0];
                        _x setPosASL _anchor;
                    };
                    _x setVariable [QGVAR(coverAnchor), nil];
                    _x setVariable [QGVAR(coverCool), _now + 10];
                    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Cover move of %2 undone (%3)", _now toFixed 1, _x, ["too far", "other level", "off the walk network"] select ([_far, _level, true] find true)]};
                };
            } else {
                if (!isNil "_anchor") then {
                    _x setVariable [QGVAR(coverAnchor), nil];
                    if (!((_uu getOrDefault ["mode", ""]) in ["CLOSE", "WBK"]) && {!(_uu getOrDefault ["direct", false]) || {(_uu getOrDefault ["mode", ""]) != "MOVE"}}) then {_x disableAI "PATH"};
                };
            };
        };
    } forEach _units;
};

if (_wantEngine) exitWith {
    if ((_state get "task") == "HUNT") then {
        if (_now >= (_state get "nextHunt")) then {
            _state set ["nextHunt", _now + 2];
            private _reacting = _state getOrDefault ["reacting", false];
            ([_group, _leader, !_reacting] call FUNC(huntTarget)) params ["_target", "_tp"];
            if (isNull _target || {!([_tp] call FUNC(outdoors))}) then {
                // Gone, or gone inside: TrueNavMesh takes the hunt back.
                _state set ["huntOut", false];
                _state set ["huntPos", []];
            } else {
                _state set ["lastTarget", _now];
                private _last = _state getOrDefault ["engineDest", []];
                if (_last isEqualTo [] || {_tp distance _last > 5}) then {
                    _state set ["engineDest", _tp];
                    _leader doMove ASLToAGL _tp;
                };
            };
        };
        [_group, ["Hunting (normal AI outside)", "Reacting to contact (normal AI outside)"] select (_state getOrDefault ["reacting", false])] call FUNC(setStatus);
    } else {
        // Holding outside: the game runs the fight, but an enemy inside a structure is ours.
        if (GVAR(reactToContact) && {_now >= (_state getOrDefault ["nextReact", 0])}) then {
            _state set ["nextReact", _now + 2];
            ([_group, _leader] call FUNC(huntTarget)) params ["_enemy", "_epos"];
            if (!isNull _enemy && {!([_epos] call FUNC(outdoors))}) then {
                [_group, "HUNT", [], true] call FUNC(order);
                [format ["%1: enemy inside a structure, moving in", groupId _group], 2] call FUNC(feedback);
            };
        };
        [_group, "Own AI (out in the open)"] call FUNC(setStatus);
    };
    true
};

// Who is fighting right now
private _t0 = diag_tickTime;
private _fighting = [];
{
    private _u = _x getVariable QGVAR(state);
    // (Stepping aside for another team: nothing else moves him, and he fights again once
    // he's out of the way.)
    private _walking = "aside" in _u && {[_x, _u, _dt] call FUNC(asideTick)};
    if (!_walking) then {_walking = [_x, _u] call FUNC(engageTick)};
    if (_walking || {"aside" in _u}) then {_fighting pushBack _x};
} forEach _units;

// Corner peeks while holding a spot.
{
    private _uu = _x getVariable QGVAR(state);
    if (!("aside" in _uu) && {_still || {(_uu getOrDefault ["peek", []]) isNotEqualTo []} || {(_uu getOrDefault ["edge", []]) isNotEqualTo []}}) then {
        // (Walking up to a corner: nothing else moves him meanwhile.)
        if ([_x, _uu, _still, _dt] call FUNC(peekTick)) then {_fighting pushBackUnique _x};
    };
} forEach _units;

["engage", _t0] call FUNC(perfAdd);

private _lu = _leader getVariable QGVAR(state);
private _task = _state get "task";
private _pace = _state get "pace";
private _status = "";

private _fnc_failed = {
    params ["_why"];
    [format ["%1: %2", groupId _group, _why]] call FUNC(feedback);
    _state set ["planFail", ""];
    [_leader, _lu] call FUNC(stand);
    if (_state getOrDefault ["reacting", false]) then {
        [_group] call FUNC(returnToBase);
    } else {
        _state set ["task", "HOLD"];
    };
};

private _fnc_walk = {
    // Leader walks the group route. Returns the walkPath result.
    // Friendly men standing in the way step aside (also for those following him).
    private _fnc_ask = {
        params ["_reach"];
        private _line = [getPosASL _leader];
        private _path = _state get "path";
        for "_k" from (_state get "wp") to (((_state get "wp") + 4) min (count _path - 1)) do {
            (_path select _k) params ["_p", "_type"];
            if (_type in EDGES_ACT || {_type == EDGE_LIFT}) exitWith {};
            _line pushBack _p;
        };
        [_leader, _line, _reach] call FUNC(askAside)
    };
    if (_now >= (_state getOrDefault ["nextAsk", 0])) then {
        _state set ["nextAsk", _now + 0.4];
        [4] call _fnc_ask;
    };
    private _res = [_leader, _lu, _state, _pace, _dt] call FUNC(walkPath);
    // Stuck on a friendly man, not on the building: the link stays open. He's asked to step
    // aside, and it's tried again (three times at most).
    private _byMen = false;
    if (_res == "STUCK") then {
        private _tp = ((_state get "path") param [_state get "wp", [getPosASL _leader]]) select 0;
        private _dir = (getPosASL _leader) getDir _tp;
        private _man = (_leader nearEntities ["CAManBase", 1.8]) findIf {
            _x != _leader && {alive _x} && {((side _group) getFriend side group _x) >= 0.6}
                && {abs ((((_leader getDir _x) - _dir + 540) % 360) - 180) < 70}
        };
        _byMen = _man != -1;
        (_state getOrDefault ["friendJams", [0, [0, 0, 0]]]) params ["_n", "_at"];
        _n = if ((_at distance (getPosASL _leader)) < 3) then {_n + 1} else {1};
        if (_byMen && {_n <= 3}) then {
            _state set ["friendJams", [_n, getPosASL _leader]];
            private _asked = [6] call _fnc_ask;
            [_leader, _lu] call FUNC(stand);
            _lu set ["pauseUntil", _now + 1.5];
            _res = "WAIT";
            ["jam", ["%1 held up by friendly men at %2 (%3 stepping aside), try %4 of 3: the link stays open", groupId _group, (getPosASL _leader) apply {round _x}, _asked, _n]] call FUNC(debugLog);
        } else {
            _state deleteAt "friendJams";
        };
    };
    if (_res in ["STUCK", "BLOCKED"]) then {
        private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
        private _path = _state get "path";
        private _wp = _state get "wp";
        if (count _area > 0 && {_wp < count _path}) then {
            (_path select _wp) params ["", "", "", "_node", "_prev"];
            if (_node >= 0 && {_prev >= 0} && {_node != _prev}) then {
                // Closed for a minute (each new jam there: twice as long, 8 min at most),
                // then it's tried again (blockTick opens it).
                private _jams = _area getOrDefault ["jams", createHashMap];
                _area set ["jams", _jams];
                private _key = [_prev min _node, _prev max _node];
                // (Friendly men who won't make room: only for 20 s, and it doesn't count.)
                private _times = (_jams getOrDefault [_key, 0]) + ([1, 0] select _byMen);
                _jams set [_key, _times];
                private _secs = if (_byMen) then {20} else {(60 * 2 ^ (_times - 1)) min 480};
                (_area get "blocked") set [[_prev, _node], _now + _secs];
                (_area get "blocked") set [[_node, _prev], _now + _secs];
                _area set ["reachCache", []];
                ["jam", ["%1 %2 on link %3-%4 at %5: closed for %6 s (%7)", groupId _group, toLower _res, _prev, _node, (getPosASL _leader) apply {round _x}, _secs,
                    if (_byMen) then {"friendly men in the way"} else {format ["jam no. %1 there", _times]}]] call FUNC(debugLog);
            };
        };
        private _replans = (_state get "replans") + 1;
        _state set ["replans", _replans];
        if (_replans > 4) then {
            ["stuck, giving up"] call _fnc_failed;
        } else {
            _state set ["path", []];
            _state set ["needPlan", true];
        };
    };
    _res
};

// Sweep the spots of a clear, search or patrol: walk to the nearest unseen spot by
// route, look around, repeat. Returns true when every spot has been seen.
private _fnc_sweep = {
    if (_state getOrDefault ["needSetup", false]) exitWith {
        _state set ["needSetup", false];
        (_state get "sweepSpec") params ["_c", "_r", "_share"];
        [_state, _leader, _c, _r, _share] call FUNC(setupClear);
        false
    };
    private _pending = _state get "pending";
    if (_now >= (_state getOrDefault ["nextSeen", 0])) then {
        _state set ["nextSeen", _now + 0.5];
        [_leader, _state, [40, 200] select ((_lu get "mode") == "STAND")] call FUNC(markSeen);
    };
    private _path = _state get "path";
    if ((_state get "wp") < count _path) exitWith {[] call _fnc_walk; false};
    [_leader, _lu] call FUNC(stand);
    // Arrived at a spot: take a moment to look around.
    if (_path isNotEqualTo []) exitWith {
        _state set ["path", []];
        _state set ["lookUntil", _now + 1];
        false
    };
    if (_now < (_state getOrDefault ["lookUntil", 0])) exitWith {false};
    if (count _pending == 0) exitWith {true};
    [_state, getPosASL _leader] call FUNC(planClearStep);
    false
};

private _stayPut = _state getOrDefault ["stayPut", false];
private _reacting = _state getOrDefault ["reacting", false];

// Reactions to contact (hunt, defend, investigate, take cover)
// (Not halfway through a door.)
if !("entry" in _state) then {call FUNC(groupReact)};

// Breaching squads stack up at doors on their way (clearing, hunting, patrolling), and
// any group of two or more does on its way to a fight (reacting, reaching the fight).
private _toFight = GVAR(autoBreach) && {_task in ["MOVE", "CLEAR", "HUNT"]} && {
    _reacting || {!isNil {_group getVariable QGVAR(intent)}} || {!isNil {_group getVariable QGVAR(intentParent)}}
        || {((_group getVariable [QGVAR(team), createHashMap]) getOrDefault ["job", ""]) == "ASSAULT"}
};
if ((_group getVariable [QGVAR(breachSquad), false] && {GVAR(stackDoors)} && {_task in ["CLEAR", "HUNT", "PATROL"]} || {_toFight})
    && {!("entry" in _state)} && {_fighting isEqualTo []} && {!(_state get "planning")}
    && {count _units >= 2} && {_now >= (_state getOrDefault ["nextEntryCheck", 0])}) then {
    _state set ["nextEntryCheck", _now + 0.3];
    private _path = _state get "path";
    private _wp = _state get "wp";
    private _lp = getPosASL _leader;
    for "_j" from _wp to ((_wp + 3) min (count _path - 1)) do {
        (_path select _j) params ["_p", "_type", "_extra"];
        if (_type == EDGE_DOOR) exitWith {
            private _prev = if (_j > 0) then {(_path select (_j - 1)) select 0} else {_lp};
            private _done = (_state getOrDefault ["doorsDone", createHashMap]) getOrDefault [str _extra, -1e9];
            if ((_lp distance _prev) < 5 && {_now - _done > 120}) then {
                if ([_group, _state, _leader, _units, _j] call FUNC(entryStart)) then {_task = "ENTRY"} else {
                    private _d = _state getOrDefault ["doorsDone", createHashMap];
                    _d set [str _extra, _now];
                    _state set ["doorsDone", _d];
                };
            };
        };
    };
};

switch (true) do {
    case ("entry" in _state): {
        _status = [_group, _state, _leader, _fighting, _dt] call FUNC(entryTick);
    };
    // Hunters keep running their old route while a fresh one is worked out.
    case (_task == "BREACH"): {
        _status = [_group, _state, _leader, _dt] call FUNC(breachTick);
    };

    case ((_state get "planning") && {_task != "HUNT" || {(_state get "wp") >= count (_state get "path")}}): {
        if !(_leader in _fighting) then {[_leader, _lu] call FUNC(stand)};
        _status = ["Planning route", "Scanning area"] select ((values GVAR(areas)) findIf {!(_x get "ready")} != -1);
    };
    case ((_state get "planFail") != ""): {
        [_state get "planFail"] call _fnc_failed;
        _status = "Holding";
    };
    case (_leader in _fighting): {_status = "Engaging"};

    case (_task == "MOVE"): {call FUNC(taskMove)};
    case (_task == "DEFEND"): {call FUNC(taskDefend)};
    case (_task == "CLEAR"): {call FUNC(taskClear)};
    case (_task == "PATROL"): {call FUNC(taskPatrol)};
    case (_task == "HUNT"): {call FUNC(taskHunt)};
    default {
        if !(_leader in _fighting) then {[_leader, _lu] call FUNC(stand)};
        _status = ["Standing by", "Holding (Zeus)"] select _stayPut;
    };
};

// Handed back to normal AI during this frame (investigators rejoined their group)
if (isNil {_group getVariable QGVAR(state)}) exitWith {true};

// Leader's footsteps for the stack
// (Not while he steps aside for someone: nobody follows him there.)
if ((_lu get "mode") == "MOVE" && {!("aside" in _lu)}) then {
    private _trail = _state get "trail";
    private _lp = getPosASL _leader;
    // Followers walk the footsteps the way the leader did: scripted, or by the game on open ground.
    if (_lp distance ((_trail select -1) select 0) > 0.8) then {
        _trail pushBack [_lp, EDGE_WALK, [], -1, -1, [0, 1] select (_lu getOrDefault ["direct", false])];
    };
    if (count _trail > 600) then {
        _state set ["trailId", (_state get "trailId") + 1];
        _state set ["trail", [[_lp, EDGE_WALK, [], -1, -1]]];
    };
};

// Leader stopped for a moment: work out spots for the others to spread to.
if (((_lu get "mode") == "STAND" || {"aside" in _lu}) && {count _units > 1} && {!("entry" in _state)}) then {
    if ((_state getOrDefault ["standSince", -1]) < 0) then {_state set ["standSince", _now]};
    if (_now - (_state get "standSince") > 1.2 && {(_state getOrDefault ["spread", []]) isEqualTo []}) then {
        private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
        if (count _area == 0) then {_area = [[getPosASL _leader]] call FUNC(findArea)};
        private _team = _group getVariable [QGVAR(team), createHashMap];
        // (Standing by at a hold position: facing what it covers.)
        private _teamP = [];
        if ((_state get "task") == "HOLD") then {
            if ((_team getOrDefault ["job", "IDLE"]) != "IDLE") then {_teamP = _team getOrDefault ["P", []]} else {
                if (((_team getOrDefault ["holdPos", [0, 0, -1e6]]) distance (getPosASL _leader)) < 3) then {_teamP = _team getOrDefault ["holdLook", []]};
            };
        };
        _state set ["watchP", _teamP];
        private _slots = switch (true) do {
            case ((_state get "task") == "DEFEND"): {(_state getOrDefault ["defSlots", []]) select [0, count _units - 1]};
            // Squad brain team with a job: a spot each facing the enemy's way in, a few
            // metres apart, worked out from where the leader stopped (not on his spot).
            case (_teamP isNotEqualTo []): {
                (([_area, _leader, count _units, _teamP] call FUNC(defendSlots)) select {(_x distance2D _leader) > 1.2}) select [0, count _units - 1]
            };
            default {[]};
        };
        if (_slots isEqualTo [] && {(_state get "task") != "DEFEND"}) then {_slots = [_area, _leader, count _units - 1] call FUNC(spreadSlots)};
        // An empty result is remembered as [[]] so it isn't recomputed every frame.
        _state set ["spread", [[[]], _slots] select (_slots isNotEqualTo [])];
        _state set ["spreadId", (_state getOrDefault ["spreadId", 0]) + 1];
        if (count _team > 0) then {
            ["spots", ["%1 stopped: %2 spot(s) for %3 follower(s)%4", groupId _group, count _slots, count _units - 1, ["", ", facing the enemy's way in"] select (_teamP isNotEqualTo [])]] call FUNC(debugLog);
        };
    };
    // More men than spots (someone joined while it stood): spots for them too, the others
    // keep theirs.
    private _have = _state getOrDefault ["spread", []];
    private _short = count _units - 1 - count _have;
    if (_short > 0 && {_have isNotEqualTo []} && {_have isNotEqualTo [[]]} && {(_state get "task") != "DEFEND"} && {_now >= (_state getOrDefault ["nextSpots", 0])}) then {
        _state set ["nextSpots", _now + 5];
        private _area = [[getPosASL _leader]] call FUNC(findArea);
        private _more = ([_area, _leader, 3 * count _units] call FUNC(spreadSlots)) select {
            private _p = _x;
            (_p distance2D _leader) > 1.2 && {_have findIf {(_x distance2D _p) < 1.5} == -1}
        };
        _have append (_more select [0, _short]);
        if (_more isNotEqualTo []) then {["spots", ["%1: %2 more spot(s) for %3 man/men without one", groupId _group, count _more min _short, _short]] call FUNC(debugLog)};
    };
} else {
    _state set ["standSince", -1];
    _state set ["spread", []];
};

// Followers
_t0 = diag_tickTime;
private _k = 0;
{
    if (_x != _leader && {_x != ((_state getOrDefault ["breach", createHashMap]) getOrDefault ["breacher", objNull])}) then {
        _k = _k + 1;
        if (!(_x in _fighting) && {!("entry" in _state)}) then {
            [_x, _x getVariable QGVAR(state), _state, _k, _leader, _dt] call FUNC(followTick);
        };
    };
} forEach _units;
["followers", _t0] call FUNC(perfAdd);

// Reaching the fight (intentTick) or a squad brain team: its label says how.
private _il = _group getVariable [QGVAR(intentLabel), ""];
if (_il != "" && {_status in ["Standing by", "Holding (Zeus)", "Arrived", "Moving", "Running", "Engaging", "Planning route"]}) then {_status = _il};
if (_status != "") then {[_group, _status] call FUNC(setStatus)};
true
