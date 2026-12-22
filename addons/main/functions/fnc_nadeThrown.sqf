#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A walked man's grenade left his hand. One of ours is put on the exact path that was
 * checked (the game's own throw goes wherever he happens to face).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: The grenade <OBJECT>
 */
params ["_unit", "_projectile"];

private _u = _unit getVariable [QGVAR(state), createHashMap];
private _plan = _u getOrDefault ["throwPlan", []];
if (_plan isNotEqualTo [] && {CBA_missionTime < (_u getOrDefault ["throwUntil", -1])}) then {
    _plan params ["_spot", "_time", "_live"];
    private _v = ((_spot vectorDiff (getPosASL _projectile)) vectorMultiply (1 / _time)) vectorAdd [0, 0, 4.9 * _time];
    _projectile setVelocity _v;
    _live set [4, _projectile];
    _live set [5, true];
    _live set [3, CBA_missionTime + 10];
    ["nade", ["%1: planned grenade is out, on its way to %2", _unit, _spot apply {round _x}]] call FUNC(debugLog);
} else {
    ["nade", ["%1 (%2): thrown by the game's own AI, not planned", _unit, groupId group _unit]] call FUNC(debugLog);
};
_u set ["throwPlan", []];
_u set ["throwUntil", -1];
