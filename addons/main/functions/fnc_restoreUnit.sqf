#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Gives a unit back to the normal game AI.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 */
params ["_unit"];

private _state = _unit getVariable QGVAR(state);
if (isNil "_state") exitWith {};
private _act = _state getOrDefault ["act", []];
if (_act isNotEqualTo []) then {_unit setPosASL (_act select 1)};
_unit setVariable [QGVAR(acting), nil];
_unit setVariable [QGVAR(lastGood), nil];
if (alive _unit && {(_state get "mode") in ["MOVE", "ACT"]}) then {
    private _stop = [_unit, "STOP"] call FUNC(moveAnim);
    if (_stop != "") then {_unit playMoveNow _stop};
};
[_unit, false] call FUNC(holdFire);
_unit setVariable [QGVAR(state), nil];
_unit setVariable [QGVAR(crouch), nil];
_unit setVariable [QGVAR(coverAnchor), nil];
_unit setVariable [QGVAR(coverCool), nil];
_unit setVariable ["lambs_danger_disableAI", nil, true];
(_unit getVariable [QGVAR(ehs), [-1, -1, -1]]) params ["_firedNear", "_fired", "_hit"];
_unit removeEventHandler ["FiredNear", _firedNear];
_unit removeEventHandler ["Fired", _fired];
_unit removeEventHandler ["Hit", _hit];
// (In a player's squad he's run by the player's machine, which doesn't need the mod.)
private _held = _unit getVariable [QGVAR(nadesHeld), []];
if (!local _unit && {_held isNotEqualTo []}) then {
    _unit setVariable [QGVAR(nadesHeld), nil];
    {[_unit, _x] remoteExecCall ["addMagazine", _unit]} forEach _held;
} else {
    [_unit] call FUNC(nadesBack);
};
_unit setVariable [QGVAR(ehs), nil];
_unit setVariable [QGVAR(smartUnit), nil, true];
{_unit enableAI _x} forEach ["PATH", "COVER", "AUTOCOMBAT", "SUPPRESSION", "ANIM"];
if (!local _unit) exitWith {
    // (AI features are kept per machine: on where he is now unless switched off there.)
    [_unit, "AUTO"] remoteExecCall ["setUnitPos", _unit];
    [_unit, -1] remoteExecCall ["forceSpeed", _unit];
    [_unit, objNull] remoteExecCall ["doWatch", _unit];
};
_unit setUnitPos "AUTO";
_unit doWatch objNull;
_unit forceSpeed -1;
if (alive _unit) then {_unit doFollow leader _unit};
