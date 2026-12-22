#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server, five times a second: anyone (players, AI, and vehicles where the lift allows)
 * standing in a lift's beam is carried. The carrying runs on the machine that owns the
 * man or vehicle (the code is sent along, so players don't need the mod).
 */
if (count GVAR(lifts) == 0) exitWith {};
private _now = CBA_missionTime;
private _gone = [];
{
    private _lift = _y;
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
        // Players only when Zeus (or the mission) lets them
        if (!(_lift get "players") && {(crew _e) findIf {isPlayer _x} != -1}) then {continue};
        private _p = getPosASL _e;
        if ((_p distance2D _pad) > _radius || {((_p select 2) - (_pad select 2)) > 2.5} || {((_p select 2) - (_pad select 2)) < -1}) then {continue};
        private _time = _lift get "time";
        _e setVariable [QGVAR(busy), _now + _time + 12];
        [[_e, _pad, _lift get "exit", _lift get "dir", _time], FUNC(carry)] remoteExec ["call", _e];
        [[_e, _time, ((_lift get "exit") select 2) > (_pad select 2)], FUNC(carryFx)] remoteExec ["call", 0];
    } forEach ((ASLToAGL _pad) nearEntities [_types, _radius + 3]);
} forEach GVAR(lifts);
{[_x] call FUNC(remove)} forEach _gone;
