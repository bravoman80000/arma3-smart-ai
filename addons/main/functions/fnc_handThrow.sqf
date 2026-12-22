#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The moment a scripted throw leaves the man's hand (see throwAt): the grenade is taken out
 * of his gear, made in his hand and sent along the path that was checked. Not if he's down
 * by now, or a friendly has come near the spot meanwhile: then he keeps it.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Magazine <STRING>
 * 2: Spot ASL <ARRAY>
 * 3: How far friendlies stay clear (m) <NUMBER>
 * 4: Legs of its way: [from ASL, velocity, seconds] each <ARRAY>
 * 5: Its entry in the list of live grenades (see nadeAhead) <ARRAY>
 */
params ["_unit", "_mag", "_spot", "_radius", "_legs", "_live"];

private _why = "";
if (!alive _unit || {!local _unit} || {lifeState _unit == "INCAPACITATED"} || {[_unit] call FUNC(handsOff)} || {!isNull objectParent _unit}) then {_why = "he can't any more"} else {
    private _friend = [_unit, _spot, _radius] call FUNC(nadeSafe);
    if (!isNull _friend) then {_why = format ["%1 came too close to the spot", [_friend, "he himself"] select (_friend == _unit)]};
};
private _held = +(_unit getVariable [QGVAR(nadesHeld), []]);
private _i = _held find _mag;
if (_why == "" && {_i == -1} && {!(_mag in magazines _unit)}) then {_why = "he has none left"};
if (_why != "") exitWith {
    _live set [3, CBA_missionTime];
    ["nade", ["%1: keeps his grenade after all, %2", _unit, _why]] call FUNC(debugLog);
};
if (_i != -1) then {
    _held deleteAt _i;
    _unit setVariable [QGVAR(nadesHeld), _held];
} else {
    _unit removeMagazine _mag;
};

(GVAR(nadeMags) get toLowerANSI _mag) params ["_flash", "_muzzle", "", "", "_fuse"];
private _ammo = getText (configFile >> "CfgMagazines" >> _mag >> "ammo");
(_legs select 0) params ["_from", "_velocity", "_time"];
private _projectile = createVehicle [_ammo, ASLToAGL _from, [], 0, "CAN_COLLIDE"];
if (isNull _projectile) exitWith {
    _live set [3, CBA_missionTime];
    ["nade", ["%1: couldn't make a %2 (%3)", _unit, _mag, _ammo]] call FUNC(debugLog);
};
_projectile setPosASL _from;
_projectile setVelocity _velocity;
[_projectile, [_unit, _unit]] remoteExecCall ["setShotParents", 2];
if (count _legs > 1) then {
    // At the doorway it turns into the room.
    [{
        params ["_projectile", "_leg"];
        if (isNull _projectile) exitWith {};
        _leg params ["_from", "_velocity"];
        _projectile setPosASL _from;
        _projectile setVelocity _velocity;
    }, [_projectile, _legs select 1], _time] call CBA_fnc_waitAndExecute;
};
// Live until its fuse is up (some mods' flashbangs lie there afterwards).
_live set [3, CBA_missionTime + _fuse + 0.6];
_live set [4, _projectile];
_live set [5, true];
["nade", ["%1: %2 is out, on its way to %3, fuse %4 s", _unit, _mag, _spot apply {round _x}, _fuse toFixed 1]] call FUNC(debugLog);
[_unit, _mag, _projectile] call FUNC(watchNade);
// ACE sets off its flashbangs (and others that use its system) from its own fired event.
if (isClass (configFile >> "CfgPatches" >> "ace_grenades")) then {
    ["ace_firedNonPlayer", [_unit, "Throw", _muzzle, _muzzle, _ammo, _mag, _projectile]] call CBA_fnc_localEvent;
};
