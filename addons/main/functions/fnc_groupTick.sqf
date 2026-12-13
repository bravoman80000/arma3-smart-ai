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
if (GVAR(followWaypoints) && {count waypoints _group > 1}) exitWith {
    // Zeus waypoints sit on the terrain; aim for the leader's own level (a floor in a composition).
    private _pos = AGLToASL waypointPosition [_group, 1];
    if (abs ((_pos select 2) - ((getPosASL _leader) select 2)) > 2) then {_pos set [2, (getPosASL _leader) select 2]};
    private _run = waypointSpeed [_group, 1] == "FULL";
    for "_i" from (count waypoints _group - 1) to 1 step -1 do {deleteWaypoint [_group, _i]};
    [_group, "MOVE", [_pos, ["WALK", "RUN"] select _run]] call FUNC(order);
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
    _state set ["task", "HOLD"];
    _state set ["planFail", ""];
    [_leader, _lu] call FUNC(stand);
};

private _fnc_walk = {
    // Leader walks the group route. Returns the walkPath result.
    private _res = [_leader, _lu, _state, _pace, _dt] call FUNC(walkPath);
    if (_res in ["STUCK", "BLOCKED"]) then {
        private _area = GVAR(areas) getOrDefault [_state getOrDefault ["areaId", -1], createHashMap];
        private _path = _state get "path";
        private _wp = _state get "wp";
        if (count _area > 0 && {_wp < count _path}) then {
            (_path select _wp) params ["", "", "", "_node", "_prev"];
            (_area get "blocked") set [[_prev, _node], true];
            (_area get "blocked") set [[_node, _prev], true];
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

// During a clear order a failed spot is skipped instead of ending the order.
if (_state getOrDefault ["softFail", false] && {!(_state get "planning")}) then {
    _state set ["softFail", false];
    if ((_state get "planFail") != "" && {(_state get "task") == "CLEAR"}) then {_state set ["planFail", ""]};
};

switch (true) do {
    // Hunters keep running their old route while a fresh one is worked out.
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
            [_state, getPosASL _leader, _state get "dest", _state get "skip"] call FUNC(planPath);
            _status = "Planning route";
        };
        if (([] call _fnc_walk) == "DONE") then {
            _state set ["task", "HOLD"];
            _status = "Arrived, holding";
        } else {
            _status = ["Moving", "Running"] select (_pace == "RUN");
        };
    };

    case (_task == "CLEAR"): {
        private _pending = _state get "pending";
        private _total = (_state get "total") max 1;
        // Tick off what the leader can see; a big look when stopped, a quick one on the move.
        if (_now >= (_state getOrDefault ["nextSeen", 0])) then {
            _state set ["nextSeen", _now + 0.5];
            [_leader, _state, [40, 200] select ((_lu get "mode") == "STAND")] call FUNC(markSeen);
        };
        _status = format ["Clearing %1%2", round (100 * (1 - count _pending / _total)), "%"];

        private _path = _state get "path";
        if ((_state get "wp") >= count _path) then {
            [_leader, _lu] call FUNC(stand);
            // Arrived at a spot: take a moment to look around.
            if (_path isNotEqualTo []) exitWith {
                _state set ["path", []];
                _state set ["lookUntil", _now + 1];
            };
            if (_now < (_state getOrDefault ["lookUntil", 0])) exitWith {};
            if (count _pending == 0) exitWith {
                _state set ["task", "HOLD"];
                [format ["%1: area clear", groupId _group]] call FUNC(feedback);
                _status = "Area clear, holding";
            };
            // Next: the nearest spot not seen yet.
            private _area = GVAR(areas) getOrDefault [_state get "clearArea", createHashMap];
            if (count _area == 0) exitWith {["area was removed"] call _fnc_failed};
            private _pos = _area get "pos";
            private _here = getPosASL _leader;
            private _best = -1;
            private _bestD = 1e9;
            {
                private _p = _pos select _x;
                private _d = (_p distance2D _here) + 2 * abs ((_p select 2) - (_here select 2));
                if (_d < _bestD) then {_best = _x; _bestD = _d};
            } forEach keys _pending;
            _pending deleteAt _best;
            [_state, _here, _pos select _best, _state get "skip"] call FUNC(planPath);
            // A spot with no route is dropped; planFail would stop the whole order.
            _state set ["softFail", true];
        } else {
            [] call _fnc_walk;
        };
    };

    case (_task == "HUNT"): {
        if (_now >= (_state get "nextHunt")) then {
            _state set ["nextHunt", _now + 2];
            private _target = [_group, _leader] call FUNC(huntTarget);
            if (isNull _target) exitWith {
                _state set ["path", []];
                _state set ["huntPos", []];
                // A contact reaction ends after a while with nobody to chase.
                if (_state getOrDefault ["reacting", false] && {_now > (_state getOrDefault ["lastTarget", _now]) + 20}) then {
                    _state set ["task", "HOLD"];
                    _state set ["reacting", false];
                };
            };
            _state set ["lastTarget", _now];
            private _tp = getPosASL _target;
            private _last = _state get "huntPos";
            if (_last isEqualTo [] || {_tp distance _last > 3} || {(_state get "wp") >= count (_state get "path")}) then {
                _state set ["huntPos", _tp];
                _state set ["needPlan", false];
                [_state, getPosASL _leader, _tp, _state get "skip", true] call FUNC(planPath);
            };
        };
        if ((_state get "huntPos") isEqualTo []) then {
            [_leader, _lu] call FUNC(stand);
            _status = "Hunting: no target";
        } else {
            [] call _fnc_walk;
            _status = "Hunting";
        };
    };

    default {
        if !(_leader in _fighting) then {[_leader, _lu] call FUNC(stand)};
        _status = ["Holding (alert)", "Holding"] select (_state getOrDefault ["stayPut", false]);
        // Not told to hold: go after enemies the group knows about but can't see.
        if (GVAR(reactToContact) && {!(_state getOrDefault ["stayPut", false])} && {_fighting isEqualTo []}
            && {_now >= (_state getOrDefault ["nextReact", 0])}) then {
            _state set ["nextReact", _now + 1];
            private _enemy = _leader findNearestEnemy _leader;
            if (!isNull _enemy && {alive _enemy} && {_leader distance _enemy < GVAR(huntRange)} && {_leader knowsAbout _enemy > 1}) then {
                [_group, "HUNT", [], true] call FUNC(order);
                _state set ["lastTarget", _now];
                [format ["%1: contact, moving to engage", groupId _group]] call FUNC(feedback);
                _status = "Reacting to contact";
            };
        };
    };
};

// Leader's footsteps for the stack
if ((_lu get "mode") == "MOVE") then {
    private _trail = _state get "trail";
    private _lp = getPosASL _leader;
    if (_lp distance ((_trail select -1) select 0) > 0.8) then {_trail pushBack [_lp, EDGE_WALK, [], -1, -1]};
    if (count _trail > 600) then {
        _state set ["trailId", (_state get "trailId") + 1];
        _state set ["trail", [[_lp, EDGE_WALK, [], -1, -1]]];
    };
};

// Followers
private _k = 0;
{
    if (_x != _leader) then {
        _k = _k + 1;
        if !(_x in _fighting) then {
            [_x, _x getVariable QGVAR(state), _state, _k, _leader, _dt] call FUNC(followTick);
        };
    };
} forEach _units;

if (_status != "") then {[_group, _status] call FUNC(setStatus)};
true
