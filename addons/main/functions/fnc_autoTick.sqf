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
if (!GVAR(takeOver) || {_group getVariable [QGVAR(noGuide), false]}) exitWith {false};
// Between moves it stands (TrueNavMesh's own standing and spreading, not the game's
// formation, which doesn't know the walls).
if ((_state get "task") == "HOLD") then {_state set ["stayPut", true]};
if (_now < (_state getOrDefault ["nextAuto", 0])) exitWith {true};
_state set ["nextAuto", _now + 1];

private _me = getPosASL _leader;
if (count ([[_me]] call FUNC(findArea)) > 0) then {_state set ["autoIn", _now]};
if (_now - (_state getOrDefault ["autoIn", _now]) > 8 && {(_state get "task") == "HOLD"}) exitWith {false};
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
    if ((_state get "task") == "HOLD") then {
        (expectedDestination _leader) params [["_ed", [0, 0, 0]], ["_mode", "DoNotPlan"]];
        if (_ed isNotEqualTo [0, 0, 0] && {_mode in ["LEADER PLANNED", "LEADER DIRECT", "DoNotPlan"]}) then {
            private _p = [AGLToASL _ed] call _fnc_level;
            // Not where it was told to stand by TrueNavMesh itself.
            private _last = _state getOrDefault ["autoGoal", []];
            if ((_me distance _p) > 4 && {_last isEqualTo [] || {(_p distance _last) > 4}}) then {_goal = _p};
        };
    };
};

if (_goal isEqualTo []) exitWith {true};
if ((_state get "task") == "MOVE" && {((_state getOrDefault ["dest", []]) distance _goal) < 4}) exitWith {true};
if ((_state get "task") != "HOLD" && {(_state get "task") != "MOVE"}) exitWith {true};

private _pace = ["WALK", "RUN"] select (behaviour _leader == "COMBAT" || {speedMode _group == "FULL"});
[_group, "MOVE", [_goal, _pace]] call FUNC(order);
_state set ["auto", true];
_state set ["autoGoal", _goal];
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] Walking %1 to %2 (%3)", groupId _group, _goal, ["its own AI", "its waypoint"] select (_wpi < count _wps)]};
true
