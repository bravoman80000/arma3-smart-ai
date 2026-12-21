#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grenade limit (once a second, where AI are local). The game's own AI throws grenades on
 * its own whenever it likes, and in close fights that means every grenade the squad has
 * in the first seconds. Walked men only carry the grenades they may throw right now (none
 * at all while they may not, see nadeFree):
 *  - one throw per team (group) every 45 s, and one per side at the same contact (within
 *    30 m) every 20 s;
 *  - every man keeps his last grenade (held back, for a breach);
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
GVAR(sideNades) = GVAR(sideNades) select {_now - (_x select 2) < 20}; // [[side, pos, time], ...]

private _units = if (isNull _only) then {allUnits select {local _x && {!isNil {_x getVariable QGVAR(state)}}}} else {
    (units group _only) + (allUnits select {local _x && {side group _x == side group _only} && {(_x distance _only) < 60} && {!isNil {_x getVariable QGVAR(state)}}})
};
{
    private _unit = _x;
    if (!alive _unit || {isPlayer _unit} || {!local _unit} || {isNil {_unit getVariable QGVAR(state)}}) then {continue};
    private _held = _unit getVariable [QGVAR(nadesHeld), []];
    ([_unit] call FUNC(nadeFree)) params ["_free", "_all"];
    // How many are held back: none, his last one, or every one of them.
    private _mags = (magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
    private _total = count _mags + count _held;
    private _want = switch (true) do {
        case (_all): {0};
        case (_free): {1 min _total};
        default {_total};
    };
    if (count _held == _want) then {continue};
    _held = +_held;
    while {count _held > _want} do {_unit addMagazine (_held deleteAt 0)};
    while {count _held < _want} do {
        private _m = _mags deleteAt 0;
        _unit removeMagazine _m;
        _held pushBack _m;
    };
    _unit setVariable [QGVAR(nadesHeld), _held];
    ["nade", ["%1 (%2): carries %3, %4 held back (%5)", _unit, groupId group _unit, _total - count _held, count _held, ["may not throw now", "may throw, last one kept", "breaching or no limit"] select (parseNumber _free + parseNumber _all)]] call FUNC(debugLog);
} forEach _units;
