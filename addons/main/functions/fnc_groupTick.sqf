#include "..\script_component.hpp"
/*
 * Author: Smart AI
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
    if (alive _x && {!isPlayer _x} && {local _x}) then {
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
        _skip = [EDGE_CLIMB, EDGE_DROP, EDGE_VAULT];
    };
    _state set ["skip", _skip];
    if ((_state get "task") in ["MOVE", "HUNT"]) then {_state set ["needPlan", true]};
    if ((_state get "task") == "CLEAR") then {_state set ["path", []]};
};

// A Zeus waypoint becomes a smart move (waypoint 0 is the group's start point).
if (GVAR(followWaypoints) && {!(_state getOrDefault ["auto", false])} && {count waypoints _group > 1}) exitWith {
    // Zeus waypoints sit on the terrain; aim for the leader's own level (a floor in a composition).
    private _pos = AGLToASL waypointPosition [_group, 1];
    if (abs ((_pos select 2) - ((getPosASL _leader) select 2)) > 2) then {_pos set [2, (getPosASL _leader) select 2]};
    private _run = waypointSpeed [_group, 1] == "FULL";
    for "_i" from (count waypoints _group - 1) to 1 step -1 do {deleteWaypoint [_group, _i]};
    [_group, "MOVE", [_pos, ["WALK", "RUN"] select _run]] call FUNC(order);
    true
};

// Out in the open with nothing special to do, the group is normal Arma AI.
if (_now >= (_state getOrDefault ["nextOut", 0])) then {
    _state set ["nextOut", _now + 1];
    _state set ["leaderOut", [getPosASL _leader] call FUNC(outdoors)];
};
private _wantEngine = GVAR(normalOutside) && {_state getOrDefault ["leaderOut", false]} && {!(_state get "planning")} && {
    ((_state get "task") == "HOLD" && {!(_state getOrDefault ["stayPut", false])})
    || {(_state get "task") == "HUNT" && {_state getOrDefault ["huntOut", false]}}
};
[_group, _state, _wantEngine] call FUNC(engineMode);

if (_wantEngine) exitWith {
    if ((_state get "task") == "HUNT") then {
        if (_now >= (_state get "nextHunt")) then {
            _state set ["nextHunt", _now + 2];
            private _reacting = _state getOrDefault ["reacting", false];
            ([_group, _leader, !_reacting] call FUNC(huntTarget)) params ["_target", "_tp"];
            if (isNull _target || {!([_tp] call FUNC(outdoors))}) then {
                // Gone, or gone inside: Smart AI takes the hunt back.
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
                [format ["%1: enemy inside a structure, moving in", groupId _group]] call FUNC(feedback);
            };
        };
        [_group, "Holding (normal AI outside)"] call FUNC(setStatus);
    };
    // An automatic group with nothing left to do outside is normal AI again.
    if ((_state get "task") == "HOLD" && {_state getOrDefault ["auto", false]}) exitWith {
        _group setVariable [QGVAR(autoCooldown), CBA_missionTime + 30];
        false
    };
    true
};

// Who is fighting right now
private _fighting = [];
{
    private _u = _x getVariable QGVAR(state);
    if ([_x, _u] call FUNC(engageTick)) then {_fighting pushBack _x};
} forEach _units;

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
    private _res = [_leader, _lu, _state, _pace, _dt] call FUNC(walkPath);
    // Only when AI may scan for themselves: otherwise a stuck group never throws away a
    // network a Zeus scanned or baked, it just tries another way.
    if (GVAR(autoScan) && {_res in ["STUCK", "BLOCKED"]} && {_now > (_state getOrDefault ["lastRefresh", -1e9]) + 30}) then {
        // Stuck: something new may be in the way (sandbags, a trench). Scan afresh,
        // which also finds what can be vaulted or climbed now.
        _state set ["lastRefresh", _now];
        if ([getPosASL _leader] call FUNC(forgetAt) > 0) then {
            [format ["%1: stuck, rescanning around", groupId _group]] call FUNC(feedback);
            _res = "RESCAN";
            _state set ["path", []];
            _state set ["needPlan", true];
            if ((_state get "task") in ["CLEAR", "PATROL"]) then {_state set ["needSetup", true]};
            if ((_state get "task") == "HUNT") then {_state set ["huntPos", []]; _state set ["nextHunt", 0]};
        };
    };
    if (_res in ["STUCK", "BLOCKED"]) then {
        private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
        private _path = _state get "path";
        private _wp = _state get "wp";
        if (count _area > 0 && {_wp < count _path}) then {
            (_path select _wp) params ["", "", "", "_node", "_prev"];
            if (_node >= 0 && {_prev >= 0} && {_node != _prev}) then {
                (_area get "blocked") set [[_prev, _node], true];
                (_area get "blocked") set [[_node, _prev], true];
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

// Alert groups (not under a Zeus Hold, not already busy with an order) go after contacts.
if (GVAR(reactToContact) && {!_stayPut} && {_task in ["HOLD", "PATROL"]} && {_fighting isEqualTo []}
    && {!(_state get "planning")} && {_now >= (_state getOrDefault ["nextReact", 0])}) then {
    _state set ["nextReact", _now + 1];
    ([_group, _leader] call FUNC(huntTarget)) params ["_enemy", "_epos"];
    if (!isNull _enemy) then {
        // Don't search the same spot again and again for someone who isn't there.
        (_state getOrDefault ["searched", [[0, 0, -1e6], -1e9]]) params ["_spos", "_stime"];
        if (_epos distance _spos > 6 || {_now > _stime + 60}) then {
            // Friends dying nearby, or only a rough idea where he is (gunfire heard,
            // someone else's callout): dig in facing the threat instead of charging off.
            private _losses = [side _group, getPosASL _leader] call FUNC(recentLosses);
            private _know = _leader knowsAbout _enemy;
            private _hitBy = _group getVariable [QGVAR(hitBy), [[], -1e9]];
            private _shot = _now - (_hitBy select 1) < 10;
            if (GVAR(defendReact) && {(_losses select 0) >= 2 || {_know < 2.5} || {_shot}}) then {
                if (_shot) then {_epos = _hitBy select 0};
                private _threat = [_epos, _losses select 1] select ((_losses select 1) isNotEqualTo [] && {_know < 2.5});
                private _heardOnly = (_losses select 0) < 2 && {!_shot};
                if (_heardOnly && {count _units < 3 || {!isNull (_group getVariable [QGVAR(parent), grpNull])}}) exitWith {
                    // Too few to split (or already the investigators): go and look, carefully.
                    [_group, "CLEAR", [_threat, 12], true] call FUNC(order);
                    [format ["%1: heard contact, investigating", groupId _group]] call FUNC(feedback);
                    _task = "CLEAR";
                };
                [_group, "DEFEND", [_threat, !_heardOnly], true] call FUNC(order);
                _task = "DEFEND";
                if (_heardOnly) then {
                    // Send one or two men to look while the rest cover the way it came from.
                    private _n = [1, 2] select (count _units >= 4);
                    private _team = (_units - [_leader]) select [count _units - 1 - _n, _n];
                    [_group, _team, _threat] call FUNC(sendInvestigators);
                    [format ["%1: heard contact, %2 going to look, the rest covering", groupId _group, count _team]] call FUNC(feedback);
                } else {
                    [format ["%1: %2, defending", groupId _group, ["under fire", "men down nearby"] select ((_losses select 0) >= 2)]] call FUNC(feedback);
                };
            } else {
                [_group, "HUNT", [], true] call FUNC(order);
                [format ["%1: contact, moving to engage", groupId _group]] call FUNC(feedback);
                _task = "HUNT";
            };
            _reacting = true;
        };
    };
};

// A reacting group (hunting, searching) shot at by someone it can't see: into cover.
if (GVAR(defendReact) && {_reacting} && {_task in ["HUNT", "CLEAR"]} && {_fighting isEqualTo []}) then {
    (_group getVariable [QGVAR(hitBy), [[], -1e9]]) params ["_hp", "_ht"];
    if (_now - _ht < 3 && {_ht > (_state getOrDefault ["defendedHit", -1])}) then {
        _state set ["defendedHit", _ht];
        [_group, "DEFEND", [_hp, false], true] call FUNC(order);
        [format ["%1: under fire, taking cover", groupId _group]] call FUNC(feedback);
        _task = "DEFEND";
    };
};

switch (true) do {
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

    case (_task == "MOVE"): {
        if (_state get "needPlan") exitWith {
            _state set ["needPlan", false];
            [_state, getPosASL _leader, _state get "dest", _state get "skip", false, GVAR(breach)] call FUNC(planPath);
            _status = "Planning route";
        };
        if (([] call _fnc_walk) == "DONE") exitWith {
            // A long trip ends some way short: plan the last stretch from here.
            private _hops = _state getOrDefault ["hops", 0];
            if (_leader distance2D (_state get "dest") > 5 && {_state getOrDefault ["partial", false]}
                && {[_group, _state, _leader, _state get "dest"] call FUNC(startBreach)}) exitWith {
                _status = "Breaching";
            };
            if (_leader distance2D (_state get "dest") > 5 && {!(_state getOrDefault ["partial", false])} && {_hops < 8}) exitWith {
                _state set ["hops", _hops + 1];
                _state set ["needPlan", true];
                _status = "Planning route";
            };
            if (_reacting) then {
                [_group] call FUNC(returnToBase);
            } else {
                _state set ["task", "HOLD"];
            };
            _status = "Arrived";
        };
        _status = ["Moving", "Running"] select (_pace == "RUN");
    };

    case (_task == "DEFEND"): {
        if (_state get "needPlan") exitWith {
            _state set ["needPlan", false];
            [_state, getPosASL _leader, _state get "dest", _state get "skip", false, false] call FUNC(planPath);
            _status = "Taking positions";
        };
        private _threat = _state get "threat";
        // More losses nearby keep the group dug in longer.
        if (_now >= (_state getOrDefault ["nextLossCheck", 0])) then {
            _state set ["nextLossCheck", _now + 2];
            private _l = [side _group, getPosASL _leader] call FUNC(recentLosses);
            if ((_l select 0) > (_state getOrDefault ["losses", 0])) then {
                _state set ["losses", _l select 0];
                _state set ["defendUntil", _now + GVAR(defendTime)];
            };
        };
        if (([] call _fnc_walk) == "DONE") then {
            if ((_lu get "mode") != "STAND") then {[_leader, _lu] call FUNC(stand)};
            if !(_lu getOrDefault ["watching", false]) then {
                _lu set ["watching", true];
                _leader doWatch (ASLToAGL (_threat vectorAdd [0, 0, 1.2]));
            };
        };
        _status = "Defending";
        if (_now > (_state get "defendUntil")) then {
            // Quiet for a while: a careful search where the threat was (if it was only
            // heard), or back to what they were doing (if men died: don't walk into it).
            if (!(_state getOrDefault ["defendLosses", false]) && {(_leader distance _threat) < GVAR(huntRange)}) then {
                [_group, "CLEAR", [_threat, 12], true] call FUNC(order);
            } else {
                [_group] call FUNC(returnToBase);
            };
        };
    };

    case (_task == "CLEAR"): {
        private _total = (_state get "total") max 1;
        private _searching = (_state getOrDefault ["searchPos", []]) isNotEqualTo [];
        _status = format ["%1 %2%3", ["Clearing", "Searching"] select _searching, round (100 * (1 - count (_state get "pending") / _total)), "%"];
        if ([] call _fnc_sweep) then {
            if (_searching) then {
                _state set ["searched", [_state get "searchPos", _now]];
                [format ["%1: search done, nothing found", groupId _group]] call FUNC(feedback);
            } else {
                [format ["%1: area clear", groupId _group]] call FUNC(feedback);
            };
            if (_reacting) then {
                [_group] call FUNC(returnToBase);
            } else {
                _state set ["task", "HOLD"];
            };
            _status = "Area clear";
        };
    };

    case (_task == "PATROL"): {
        _status = "Patrolling";
        if ([] call _fnc_sweep) then {
            // Round done: a fresh random set of spots.
            (_state get "patrol") params ["_center", "_radius"];
            [_state, _leader, _center, _radius, 0.35] call FUNC(setupClear);
        };
    };

    case (_task == "HUNT"): {
        if (_now >= (_state get "nextHunt")) then {
            _state set ["nextHunt", _now + 2];
            ([_group, _leader, !_reacting] call FUNC(huntTarget)) params ["_target", "_tp"];
            private _last = _state get "huntPos";
            private _arrived = (_state get "wp") >= count (_state get "path") && {_last isNotEqualTo []} && {_leader distance _last < 4};
            switch (true) do {
                // Got to where we thought he was and he's not in sight: search around there.
                case (_arrived && {_reacting}): {
                    [_group, "CLEAR", [_last, 12], true] call FUNC(order);
                };
                case (isNull _target): {
                    _state set ["path", []];
                    _state set ["huntPos", []];
                    if (_reacting && {_now > (_state get "lastTarget") + 20}) then {[_group] call FUNC(returnToBase)};
                };
                // Both out in the open: let the game run the chase.
                case (GVAR(normalOutside) && {_state getOrDefault ["leaderOut", false]} && {[_tp] call FUNC(outdoors)}): {
                    _state set ["lastTarget", _now];
                    _state set ["huntOut", true];
                    _state set ["engineDest", []];
                    _state set ["path", []];
                };
                default {
                    _state set ["lastTarget", _now];
                    if (_last isEqualTo [] || {_tp distance _last > 3} || {(_state get "wp") >= count (_state get "path")}) then {
                        _state set ["huntPos", _tp];
                        [_state, getPosASL _leader, _tp, _state get "skip", true, true] call FUNC(planPath);
                    };
                };
            };
        };
        if ((_state get "task") == "HUNT") then {
            if ((_state get "huntPos") isEqualTo []) then {
                [_leader, _lu] call FUNC(stand);
                _status = "Hunting: no enemies";
            } else {
                if (([] call _fnc_walk) == "DONE" && {_state getOrDefault ["partial", false]} && {!(_state get "planning")}
                    && {_fighting isEqualTo []} && {_now > (_state getOrDefault ["nextBreachTry", 0])}) then {
                    _state set ["nextBreachTry", _now + 10];
                    [_group, _state, _leader, _state get "huntPos"] call FUNC(startBreach);
                };
                _status = ["Hunting", "Reacting to contact"] select _reacting;
            };
        };
    };

    default {
        if !(_leader in _fighting) then {[_leader, _lu] call FUNC(stand)};
        _status = ["Holding (alert)", "Holding"] select _stayPut;
    };
};

// Handed back to normal AI during this frame (an automatic group finished its job)
if (isNil {_group getVariable QGVAR(state)}) exitWith {true};

// Leader's footsteps for the stack
if ((_lu get "mode") == "MOVE") then {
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
if ((_lu get "mode") == "STAND" && {count _units > 1}) then {
    if ((_state getOrDefault ["standSince", -1]) < 0) then {_state set ["standSince", _now]};
    if (_now - (_state get "standSince") > 1.2 && {(_state getOrDefault ["spread", []]) isEqualTo []}) then {
        private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
        if (count _area == 0) then {_area = [[getPosASL _leader]] call FUNC(findArea)};
        private _slots = if ((_state get "task") == "DEFEND") then {
            (_state getOrDefault ["defSlots", []]) select [0, count _units - 1]
        } else {
            [_area, _leader, count _units - 1] call FUNC(spreadSlots)
        };
        // An empty result is remembered as [[]] so it isn't recomputed every frame.
        _state set ["spread", [[[]], _slots] select (_slots isNotEqualTo [])];
        _state set ["spreadId", (_state getOrDefault ["spreadId", 0]) + 1];
    };
} else {
    _state set ["standSince", -1];
    _state set ["spread", []];
};

// Followers
private _k = 0;
{
    if (_x != _leader && {_x != ((_state getOrDefault ["breach", createHashMap]) getOrDefault ["breacher", objNull])}) then {
        _k = _k + 1;
        if !(_x in _fighting) then {
            [_x, _x getVariable QGVAR(state), _state, _k, _leader, _dt] call FUNC(followTick);
        };
    };
} forEach _units;

if (_status != "") then {[_group, _status] call FUNC(setStatus)};
true
