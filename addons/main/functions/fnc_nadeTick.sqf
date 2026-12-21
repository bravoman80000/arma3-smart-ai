#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit (once a second, where AI are local). The game's own AI throws grenades on
 * its own whenever it likes, and in close fights that means every grenade the squad has
 * in the first seconds. Walked men only carry the grenades they may throw right now:
 *  - one throw per team (group) every 45 s, and one per side at the same contact (within
 *    30 m) every 20 s;
 *  - every man keeps his last grenade;
 *  - breaching (stacking up and clearing) is free.
 * Grenades held back are given back when he may throw again, when he dies (for looting),
 * and when TrueNavMesh lets him go. Smoke grenades aren't limited.
 *
 * Arguments:
 * 0: Unit to update now (a throw just happened) <OBJECT> (default: objNull = everyone)
 */
params [["_only", objNull]];

if (isNil QGVAR(nadeMags)) then {
    // Grenade magazines (frags and flashbangs) of the Throw weapon.
    GVAR(nadeMags) = createHashMap;
    {
        private _muzzle = _x;
        {
            private _m = toLowerANSI _x;
            private _ammo = configFile >> "CfgAmmo" >> getText (configFile >> "CfgMagazines" >> _x >> "ammo");
            private _flash = "m84" in _m || {"flash" in _m} || {"stun" in _m};
            if (_flash || {getNumber (_ammo >> "indirectHit") > 4}) then {GVAR(nadeMags) set [_m, true]};
        } forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> _muzzle >> "magazines");
    } forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> "muzzles");
};

private _now = CBA_missionTime;
private _sideT = missionNamespace getVariable [QGVAR(sideNades), []]; // [[side, pos, time], ...]
_sideT = _sideT select {_now - (_x select 2) < 20};
GVAR(sideNades) = _sideT;

private _units = if (isNull _only) then {allUnits select {local _x && {!isNil {_x getVariable QGVAR(state)}}}} else {
    (units group _only) + (allUnits select {local _x && {side group _x == side group _only} && {(_x distance _only) < 60} && {!isNil {_x getVariable QGVAR(state)}}})
};
{
    private _unit = _x;
    if (!alive _unit || {isPlayer _unit}) then {continue};
    private _group = group _unit;
    private _held = _unit getVariable [QGVAR(nadesHeld), []];
    private _st = _group getVariable QGVAR(state);
    private _breaching = !isNil "_st" && {"entry" in _st};
    private _p = getPosASL _unit;
    private _free = !GVAR(grenadeLimit) || {_breaching} || {
        _now - (_group getVariable [QGVAR(nadeT), -1e9]) > 45
        && {_sideT findIf {(_x select 0) == side _group && {((_x select 1) distance _p) < 30}} == -1}
    };
    if (_free) then {
        if (_held isNotEqualTo []) then {
            {_unit addMagazine _x} forEach _held;
            _unit setVariable [QGVAR(nadesHeld), nil];
        };
    } else {
        // Keep one: the rest are held back.
        private _mags = (magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
        if (count _mags > 1) then {
            {
                _unit removeMagazine _x;
                _held pushBack _x;
            } forEach (_mags select [1]);
            _unit setVariable [QGVAR(nadesHeld), _held];
        };
    };
} forEach _units;
