#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Makes a man hold his fire (a friendly is in the way), or lets him fire again. His own
 * combat mode goes to "never fire" meanwhile, so the game's own AI doesn't shoot either.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Hold fire <BOOL>
 * 2: The friendly in the way (debug log) <OBJECT> (default: objNull)
 */
params ["_unit", "_hold", ["_friend", objNull]];

private _held = _unit getVariable [QGVAR(fireHeld), []];
if (_hold isEqualTo (_held isNotEqualTo [])) exitWith {};
if (_hold) then {
    _unit setVariable [QGVAR(fireHeld), [CBA_missionTime, unitCombatMode _unit, combatMode group _unit]];
    _unit setUnitCombatMode "BLUE";
    ["holdfire", ["%1 holds fire: %2 is in the way, %3 m ahead", _unit, _friend, round (_unit distance _friend)]] call FUNC(debugLog);
} else {
    _held params ["_t", "_mode", "_groupMode"];
    _unit setVariable [QGVAR(fireHeld), nil];
    // (Back to what it was, or the group's if that was changed meanwhile.)
    if (combatMode group _unit != _groupMode) then {_mode = combatMode group _unit};
    if (alive _unit) then {
        if (local _unit) then {_unit setUnitCombatMode _mode} else {[_unit, _mode] remoteExecCall ["setUnitCombatMode", _unit]};
    };
    GVAR(stats) set ["holdfire-seconds", (GVAR(stats) getOrDefault ["holdfire-seconds", 0]) + round (CBA_missionTime - _t)];
};
