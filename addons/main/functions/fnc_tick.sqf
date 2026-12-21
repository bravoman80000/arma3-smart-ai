#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Every frame on the server (or a headless client) while any group it runs is smart.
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
        // Moved to another machine (headless client, Zeus remote control...): it carries on there.
        // (Not to a player's machine: a player leads it now, so it's let go. And with no Zeus
        // order the other machine takes it over by itself, if it's in a walk network.)
        if (!isNull _group && {!isNil "_state"} && {!("lastOrder" in _state || {_state getOrDefault ["forced", false]}) || {isServer && {!(groupOwner _group in GVAR(hcClients))}}}) exitWith {[_group] call FUNC(unmake)};
        if (!isNull _group && {!isNil "_state"} && {(units _group) findIf {alive _x} != -1}) then {
            _group setVariable [QGVAR(state), nil];
            {[_x] call FUNC(restoreUnit)} forEach units _group;
            (_state getOrDefault ["lastOrder", ["SMART", []]]) params ["_task", "_args"];
            [QGVAR(order), [_group, _task, _args], leader _group] call CBA_fnc_targetEvent;
        };
    } else {
        if !([_group, _state, _dt] call FUNC(groupTick)) then {[_group] call FUNC(unmake)};
    };
} forEach +GVAR(groups);

if (GVAR(groups) isEqualTo []) then {
    [_handle] call CBA_fnc_removePerFrameHandler;
    GVAR(pfh) = -1;
};
