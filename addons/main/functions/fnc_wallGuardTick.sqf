#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Wall guard, ten times a second, for men inside a walk network:
 *  - Webknight units (Covenant...) and Brutes (Project Brute) leap, dodge, strafe and get
 *    knocked back with scripted moves that can carry them straight through a thin wall,
 *    floor or ceiling.
 *  - Anyone else (players too) is only guarded while thrown: moving faster than a sprint,
 *    or knocked out (a Brute's hammer or punch launches its target).
 * If such a move crossed a wall, floor or ceiling, the man is put back where he was.
 * Moves that stay on his side of the walls are left alone.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
if (!GVAR(wallGuard) || {count GVAR(areas) == 0}) exitWith {};

// Who's inside a walk network (every half second).
if (diag_tickTime > GVAR(wallGuardNext)) then {
    GVAR(wallGuardNext) = diag_tickTime + 0.5;
    {_x setVariable [QGVAR(lastGood), nil]} forEach GVAR(wallGuardUnits);
    GVAR(wallGuardUnits) = allUnits select {
        alive _x && {isNull objectParent _x} && {local _x || {isServer && {isPlayer _x}}}
        && {count ([[getPosASL _x]] call FUNC(findArea)) > 0}
    };
    {
        _x setVariable [QGVAR(wallGuardAlways), !isNil {_x getVariable "WBK_AI_AttachedHandlers"} || {"brute" in toLowerANSI typeOf _x}];
    } forEach GVAR(wallGuardUnits);
};

{
    private _unit = _x;
    if (!alive _unit || {!isNull objectParent _unit}) then {continue};
    // Carried by a grav lift (or another teleport): not a wall crossing.
    if ((_unit getVariable [QGVAR(teleportUntil), -1e9]) > CBA_missionTime) then {_unit setVariable [QGVAR(lastGood), nil]; continue};
    private _p = getPosASL _unit;
    private _last = _unit getVariable [QGVAR(lastGood), []];
    if (_last isEqualTo [] || {(_p distance _last) > 25}) then {_unit setVariable [QGVAR(lastGood), _p]; continue};
    if ((_p distance _last) < 0.05) then {continue};
    private _guard = (_unit getVariable [QGVAR(wallGuardAlways), false])
        || {vectorMagnitude velocity _unit > 7}
        || {lifeState _unit == "INCAPACITATED"}
        || {"ragdoll" in toLowerANSI animationState _unit || {"unconscious" in toLowerANSI animationState _unit}};
    // Knee and chest height from where he was to where he is now (a drop through a floor
    // also crosses it low down).
    private _through = _guard && {
        ([_last vectorAdd [0, 0, 0.6], _p vectorAdd [0, 0, 0.6], 1] call FUNC(rayHits)) isNotEqualTo []
        || {([_last vectorAdd [0, 0, 1.2], _p vectorAdd [0, 0, 1.2], 1] call FUNC(rayHits)) isNotEqualTo []}
        || {(_p select 2) < (_last select 2) - 0.3 && {([_last vectorAdd [0, 0, 0.2], _p vectorAdd [0, 0, 0.2], 1] call FUNC(rayHits)) isNotEqualTo []}}
    };
    if (_through) then {
        if (local _unit) then {
            _unit setVelocity [0, 0, 0];
            _unit setPosASL _last;
        } else {
            [_unit, [0, 0, 0]] remoteExec ["setVelocity", _unit];
            [_unit, _last] remoteExec ["setPosASL", _unit];
        };
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] Wall guard: %1 went through a wall, put back", _unit]};
    } else {
        _unit setVariable [QGVAR(lastGood), _p];
    };
} forEach GVAR(wallGuardUnits);
