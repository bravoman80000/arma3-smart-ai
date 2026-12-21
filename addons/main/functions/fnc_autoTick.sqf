#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A group walked automatically inside a walk network (setting "Walk AI inside walk
 * networks"). TrueNavMesh does the walking; the group's own AI still decides where to:
 *  - its current waypoint (Zeus waypoints), or
 *  - wherever its own AI wants the leader to go (vanilla combat moves, LAMBS, Brutes'
 *    charges...), read from the leader's planned destination while the group stands.
 * The group stands its ground between moves (spread out, fighting what it sees), and
 * goes back to normal AI 8 s after its leader leaves every walk network.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Leader <OBJECT>
 *
 * Return Value:
 * Still walked automatically (false = back to normal AI) <BOOL>
 */
params ["_group", "_state", "_leader"];

private _now = CBA_missionTime;
private _forced = _state getOrDefault ["forced", false];
if (!_forced && {_group getVariable [QGVAR(noGuide), false]}) exitWith {false};
// Only while standing by (not under a Zeus order or reacting to contact), or on a move
// of its own AI's that TrueNavMesh is walking.
private _task = _state get "task";
private _idle = _task == "HOLD" && {!(_state getOrDefault ["stayPut", false])};
private _mine = _task == "MOVE" && {_state getOrDefault ["reacting", false]} && {(_state getOrDefault ["dest", []]) isEqualTo (_state getOrDefault ["autoGoal", []])};
if (!_idle && {!_mine}) exitWith {true};
// Reaching the fight (intentTick) moves it, it's a man split off to do so, or a squad brain team.
if (!isNil {_group getVariable QGVAR(intent)} || {!isNil {_group getVariable QGVAR(intentParent)}} || {!isNil {_group getVariable QGVAR(team)}}) exitWith {
    _state set ["autoIn", _now];
    true
};
if (_now < (_state getOrDefault ["nextAuto", 0])) exitWith {true};
_state set ["nextAuto", _now + 1];
// Webknight's AI showed up on it after it was taken over (it attaches a moment after spawn).
if (!_forced && {GVAR(skipWebknight)} && {[_group] call FUNC(isWebknight)}) exitWith {false};

private _me = getPosASL _leader;
if (count ([[_me]] call FUNC(findArea)) > 0) then {_state set ["autoIn", _now]};
if (!_forced && {_idle} && {_now - (_state getOrDefault ["autoIn", _now]) > 8}) exitWith {false};
if ((units _group) findIf {!isNull objectParent _x} != -1) exitWith {false};

// Destinations sit on the terrain when placed over a raised structure: its own level.
private _fnc_level = {
    params ["_p"];
    if (abs ((_p select 2) - (_me select 2)) > 2 && {count ([[_p vectorAdd [0, 0, (_me select 2) - (_p select 2)]]] call FUNC(findArea)) > 0}
        && {count ([[_p]] call FUNC(findArea)) == 0 || {(getTerrainHeightASL _p) > (_p select 2) - 0.5}}
    ) then {_p set [2, _me select 2]};
    _p
};

private _goal = [];
private _wpi = currentWaypoint _group;
private _wps = waypoints _group;
if (_wpi < count _wps && {(waypointType [_group, _wpi]) in ["MOVE", "SAD", "DESTROY", "GUARD", "SENTRY", "CYCLE", "HOLD", ""]} && {(waypointPosition [_group, _wpi]) isNotEqualTo [0, 0, 0]}) then {
    _goal = [AGLToASL (waypointPosition [_group, _wpi])] call _fnc_level;
    // Arrived: move the waypoint on if the game doesn't (it can wait on a man it doesn't walk).
    if ((_me distance _goal) < 4) then {
        private _since = _state getOrDefault ["wpArrive", [-1, _now]];
        if ((_since select 0) != _wpi) then {_state set ["wpArrive", [_wpi, _now]]} else {
            if (_now - (_since select 1) > 3 && {!((waypointType [_group, _wpi]) in ["HOLD", "GUARD", "SENTRY"])}) then {
                _group setCurrentWaypoint [_group, _wpi + 1];
            };
        };
        _goal = [];
    };
} else {
    if (_idle) then {
        (expectedDestination _leader) params [["_ed", [0, 0, 0]], ["_mode", "DoNotPlan"]];
        if (_ed isNotEqualTo [0, 0, 0] && {_mode in ["LEADER PLANNED", "LEADER DIRECT"]}) then {
            private _p = [AGLToASL _ed] call _fnc_level;
            // Not where it was told to stand by TrueNavMesh itself.
            private _last = _state getOrDefault ["autoGoal", []];
            if ((_me distance _p) > 4 && {_last isEqualTo [] || {(_p distance _last) > 4}}) then {_goal = _p};
        };
    };
};

if (_goal isEqualTo []) exitWith {true};
if (_mine && {((_state getOrDefault ["dest", []]) distance _goal) < 4}) exitWith {true};

// Got as close to its waypoint as it could: try again now and then, not every second.
if (_idle && {_wpi < count _wps} && {_now - (_state getOrDefault ["autoT", -1e9]) < 8}
    && {(_state getOrDefault ["autoGoal", []]) isNotEqualTo []} && {((_state get "autoGoal") distance _goal) < 1}) exitWith {true};
_state set ["autoT", _now];

private _pace = ["WALK", "RUN"] select (behaviour _leader == "COMBAT" || {speedMode _group == "FULL"});
_state set ["autoGoal", _goal];
[_group, "MOVE", [_goal, _pace], true] call FUNC(order);
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] Walking %1 to %2 (%3)", groupId _group, _goal, ["its own AI", "its waypoint"] select (_wpi < count _wps)]};
true
