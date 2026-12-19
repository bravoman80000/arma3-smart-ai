#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Wall guard, ten times a second: Webknight units (Covenant...) inside a walk network
 * leap, dodge, strafe and get knocked back with scripted moves that can carry them
 * straight through a thin wall, floor or ceiling. If a unit's last move crossed one,
 * it's put back where it was. Moves that stay on its side of the walls are left alone.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
if (!GVAR(wallGuard)) exitWith {};
{
    private _unit = _x;
    if (isNull _unit || {!alive _unit} || {!local _unit} || {!(_unit getVariable [QGVAR(inNet), false])} || {!isNull objectParent _unit}) then {
        GVAR(wallGuardUnits) set [_forEachIndex, objNull];
        _unit setVariable [QGVAR(lastGood), nil];
        continue;
    };
    private _p = getPosASL _unit;
    private _last = _unit getVariable [QGVAR(lastGood), []];
    if (_last isEqualTo []) then {_unit setVariable [QGVAR(lastGood), _p]; continue};
    if ((_p distance _last) < 0.05) then {continue};
    // Knee and chest height from where he was to where he is now (a drop through a floor
    // also crosses it at the knee).
    private _through = ([_last vectorAdd [0, 0, 0.6], _p vectorAdd [0, 0, 0.6], 1] call FUNC(rayHits)) isNotEqualTo []
        || {([_last vectorAdd [0, 0, 1.2], _p vectorAdd [0, 0, 1.2], 1] call FUNC(rayHits)) isNotEqualTo []}
        || {(_p select 2) < (_last select 2) - 0.3 && {([_last vectorAdd [0, 0, 0.2], _p vectorAdd [0, 0, 0.2], 1] call FUNC(rayHits)) isNotEqualTo []}};
    if (_through) then {
        _unit setVelocity [0, 0, 0];
        _unit setPosASL _last;
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] Wall guard: %1 went through a wall, put back", _unit]};
    } else {
        _unit setVariable [QGVAR(lastGood), _p];
    };
} forEach GVAR(wallGuardUnits);
GVAR(wallGuardUnits) = GVAR(wallGuardUnits) - [objNull];
