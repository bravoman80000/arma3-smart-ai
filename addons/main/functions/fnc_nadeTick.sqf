#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit (once a second, where AI are local). The game's own AI throws grenades
 * whenever it likes, with friendlies in the way or not. So walked men don't carry any (frags
 * and flashbangs are held back) except for the moment of a throw TrueNavMesh has checked
 * (see throwAt). Held-back grenades are given back when he dies (for looting), when
 * TrueNavMesh lets him go, and when the setting is off. Smoke grenades aren't touched.
 *
 * Also drops grenades from the list of live ones (see nadeAhead) once they've gone off.
 *
 * Arguments:
 * 0: Unit to update now <OBJECT> (default: objNull = everyone)
 */
params [["_only", objNull]];

if (isNil QGVAR(nadeMags)) then {
    // Grenade magazines (frags and flashbangs) of the Throw weapon: [flashbang, muzzle, blast radius,
    // all muzzles that take it].
    GVAR(nadeMags) = createHashMap;
    {
        private _muzzle = _x;
        {
            private _m = toLowerANSI _x;
            private _ammo = configFile >> "CfgAmmo" >> getText (configFile >> "CfgMagazines" >> _x >> "ammo");
            private _flash = "m84" in _m || {"flash" in _m} || {"stun" in _m};
            if (_flash || {getNumber (_ammo >> "indirectHit") > 4}) then {
                private _had = GVAR(nadeMags) getOrDefault [_m, []];
                if (_had isNotEqualTo []) exitWith {(_had select 3) pushBackUnique _muzzle};
                GVAR(nadeMags) set [_m, [_flash, _muzzle, getNumber (_ammo >> "indirectHitRange"), [_muzzle]]];
                ["nade", ["type %1: %2, blast radius %3 m, fuse %4 s", _x, ["frag", "flashbang"] select _flash, getNumber (_ammo >> "indirectHitRange"), getNumber (_ammo >> "explosionTime")]] call FUNC(debugLog);
            };
        } forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> _muzzle >> "magazines");
    } forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> "muzzles");
};

private _now = CBA_missionTime;
GVAR(sideNades) = GVAR(sideNades) select {_now - (_x select 2) < 20}; // [[side, pos, time], ...]

private _units = if (isNull _only) then {allUnits select {local _x && {!isNil {_x getVariable QGVAR(state)}}}} else {[_only]};
{
    private _unit = _x;
    if (!alive _unit || {isPlayer _unit} || {!local _unit}) then {continue};
    private _u = _unit getVariable QGVAR(state);
    if (isNil "_u" || {_now < (_u getOrDefault ["throwUntil", -1])}) then {continue};
    if (!GVAR(grenadeLimit)) then {[_unit] call FUNC(nadesBack); continue};
    private _mags = (magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
    if (_mags isEqualTo []) then {continue};
    {_unit removeMagazine _x} forEach _mags;
    private _held = (_unit getVariable [QGVAR(nadesHeld), []]) + _mags;
    _unit setVariable [QGVAR(nadesHeld), _held];
    ["nade", ["%1 (%2): %3 grenade(s) held back from his own AI", _unit, groupId group _unit, count _held]] call FUNC(debugLog);
} forEach _units;
