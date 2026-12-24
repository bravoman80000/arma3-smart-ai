#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server, five times a second: anyone (players, AI, and vehicles where the lift allows)
 * standing in a lift's beam is carried. The carrying runs on the machine that owns the
 * man or vehicle (the code is sent along, so players don't need the mod). Players are
 * taken after 3 s in the beam (time to move around first); AI right away.
 */
#define PLAYER_DELAY 3
if (count GVAR(lifts) == 0) exitWith {};
private _now = CBA_missionTime;
private _gone = [];
{
    private _lift = _y;
    private _id = _x;
    // The module (or the lift's own logic) was deleted: the lift goes too.
    if (isNull (_lift get "owner")) then {_gone pushBack _x; continue};
    if !(_lift get "on") then {continue};
    private _pad = _lift get "pad";
    private _radius = _lift get "radius";
    private _types = ["CAManBase"];
    if (_lift get "vehicles") then {_types pushBack "LandVehicle"};
    {
        private _e = _x;
        if (!alive _e || {(_e getVariable [QGVAR(busy), -1e9]) > _now}) then {continue};
        if ((_e getVariable [QEGVAR(main,teleportUntil), -1e9]) > _now) then {continue};
        if (_e isKindOf "CAManBase" && {!isNull objectParent _e}) then {continue};
        private _p = getPosASL _e;
        // Just brought here by this lift (reinforcements): not until he's stepped off the pad
        if ((_e getVariable [QGVAR(skipLift), -1]) isEqualTo _id) then {
            if ((_p distance2D _pad) > _radius || {_now > (_e getVariable [QGVAR(skipUntil), 0])}) then {_e setVariable [QGVAR(skipLift), nil]} else {continue};
        };
        // Players only when Zeus (or the mission) lets them, AI only when allowed too
        private _hasPlayer = (crew _e) findIf {isPlayer _x} != -1;
        if (_hasPlayer && {!(_lift get "players")}) then {continue};
        if (!_hasPlayer && {!(_lift get "ai")}) then {continue};
        if ((_p distance2D _pad) > _radius || {((_p select 2) - (_pad select 2)) > 2.5} || {((_p select 2) - (_pad select 2)) < -1}) then {
            if (((_e getVariable [QGVAR(entered), []]) param [0, -1]) isEqualTo _id) then {_e setVariable [QGVAR(entered), nil]};
            continue
        };
        // Players get a few seconds in the beam to move around before it takes them
        if (_hasPlayer) then {
            private _in = _e getVariable [QGVAR(entered), []];
            if ((_in param [0, -1]) isNotEqualTo _id || {(_in select 1) < _now - 1}) then {
                _in = [_id, _now, _now];
                _e setVariable [QGVAR(entered), _in];
            };
            _in set [1, _now];
            if (_now - (_in select 2) < PLAYER_DELAY) then {continue};
            _e setVariable [QGVAR(entered), nil];
        };
        private _time = _lift get "time";
        _e setVariable [QGVAR(busy), _now + _time + 12];
        [[_e, _pad, _lift get "exit", _lift get "dir", _time, _radius], FUNC(carry)] remoteExec ["call", _e];
        [[_e, _time, ((_lift get "exit") select 2) > (_pad select 2)], FUNC(carryFx)] remoteExec ["call", 0];
    } forEach ((ASLToAGL _pad) nearEntities [_types, _radius + 3]);
} forEach GVAR(lifts);
{[_x] call FUNC(remove)} forEach _gone;
