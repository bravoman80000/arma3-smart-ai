#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Every frame on the server while any group is smart.
 *
 * Arguments:
 * 0: PFH arguments <ARRAY>
 * 1: PFH handle <NUMBER>
 */
params ["", "_handle"];

private _now = CBA_missionTime;
private _dt = (_now - GVAR(lastTick)) min 0.2;
GVAR(lastTick) = _now;

{
    private _group = _x;
    private _state = _group getVariable QGVAR(state);
    if (isNull _group || {isNil "_state"} || {!local _group}) then {
        GVAR(groups) = GVAR(groups) - [_group];
    } else {
        if !([_group, _state, _dt] call FUNC(groupTick)) then {[_group] call FUNC(unmake)};
    };
} forEach +GVAR(groups);

if (GVAR(groups) isEqualTo []) then {
    [_handle] call CBA_fnc_removePerFrameHandler;
    GVAR(pfh) = -1;
};
