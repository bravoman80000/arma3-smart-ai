#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Throws a planned grenade for a man the game wouldn't let throw it (see throwAt): it's
 * taken from him and made in his hand, then goes the path that was checked (nadeThrown).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Magazine <STRING>
 */
params ["_unit", "_mag"];

if (!alive _unit || {[_unit] call FUNC(handsOff)} || {lifeState _unit == "INCAPACITATED"} || {!local _unit} || {(magazines _unit) findIf {_x == _mag} == -1}) exitWith {};
_unit removeMagazine _mag;
private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
private _hand = (eyePos _unit) vectorAdd [0.35 * sin getDir _unit, 0.35 * cos getDir _unit, -0.05];
private _projectile = createVehicle [_ammo, ASLToAGL _hand, [], 0, "CAN_COLLIDE"];
if (isNull _projectile) exitWith {};
_projectile setPosASL _hand;
[_projectile, [_unit, _unit]] remoteExecCall ["setShotParents", 2];
_unit playActionNow "ThrowGrenade";
["nade", ["%1: the game didn't throw his %2, thrown for him", _unit, _mag]] call FUNC(debugLog);
[_unit, _mag, _projectile] call FUNC(watchNade);
[_unit, _projectile] call FUNC(nadeThrown);
// ACE sets off its flashbangs from its own fired event.
if (((GVAR(nadeMags) get toLowerANSI _mag) select 0) && {isClass (configFile >> "CfgPatches" >> "ace_grenades")}) then {
    private _muzzle = (GVAR(nadeMags) get toLowerANSI _mag) select 1;
    ["ace_firedNonPlayer", [_unit, "Throw", _muzzle, _muzzle, _ammo, _mag, _projectile]] call CBA_fnc_localEvent;
};
