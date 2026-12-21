#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * At a door, with an enemy known to be just inside the room beyond: throw a flashbang
 * (ACE M84) or else a frag in first, if he carries one. Not when friendlies are near the
 * enemy, and one grenade per door every 15 s.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: The doorway ASL <ARRAY>
 *
 * Return Value:
 * Threw one <BOOL>
 */
params ["_unit", "_u", "_door"];

if (!GVAR(grenades) || {!(_unit getVariable [QGVAR(crouch), false])}) exitWith {false};
// The grenade limit counts for our own throws too (free while stacking up and clearing).
if !(([_unit] call FUNC(nadeFree)) select 0) exitWith {false};
private _now = CBA_missionTime;
if (_now < (_u getOrDefault ["nextNade", 0])) exitWith {false};
private _key = _door apply {round _x};
if (_now < (GVAR(doorNades) getOrDefault [_key, -1])) exitWith {false};

// The enemy: inside, a few metres past the door.
private _en = _unit findNearestEnemy _door;
if (isNull _en || {!alive _en} || {(_unit knowsAbout _en) < 1}) exitWith {false};
// (Where he's thought to be, not where he really is.)
private _P = [_unit, _en] call FUNC(knownPos);
if (_P isEqualTo []) exitWith {false};
if ((_P distance _door) > 12 || {(_P distance _door) > (_P distance _unit) - 0.5} || {abs ((_P select 2) - (_door select 2)) > 2.5}) exitWith {false};
private _side = side group _unit;
if (((_P nearEntities [["CAManBase"], 7]) findIf {alive _x && {side group _x getFriend _side >= 0.6}}) != -1) exitWith {false};

// Which grenade: a flashbang first, else a frag.
private _mags = magazines _unit;
private _pick = [];
{
    private _muzzle = _x;
    {
        private _m = _x;
        if (_m in _mags) then {
            private _flash = "m84" in toLowerANSI _m || {"flash" in toLowerANSI _m} || {"stun" in toLowerANSI _m};
            private _frag = !_flash && {getNumber (configFile >> "CfgAmmo" >> getText (configFile >> "CfgMagazines" >> _m >> "ammo") >> "indirectHit") > 4};
            if (_flash && {_pick isEqualTo [] || {!(_pick select 2)}}) then {_pick = [_muzzle, _m, true]};
            if (_frag && {_pick isEqualTo []}) then {_pick = [_muzzle, _m, false]};
        };
    } forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> _muzzle >> "magazines");
} forEach getArray (configFile >> "CfgWeapons" >> "Throw" >> "muzzles");
if (_pick isEqualTo []) exitWith {false};
_pick params ["_muzzle", "_mag", "_flash"];

_u set ["nextNade", _now + 20];
GVAR(doorNades) set [_key, _now + 15];
// Out of a lean first: its pose would cut the throw off.
private _pk = _u getOrDefault ["peek", []];
if (_pk isNotEqualTo []) then {
    _u set ["peek", []];
    _unit playMoveNow (_pk select 1);
    ["lean", ["%1 comes out of his lean to throw", _unit]] call FUNC(debugLog);
};
_u set ["nextPeek", _now + 3];
_unit setDir (_unit getDir _P);
_unit doWatch (ASLToAGL (_P vectorAdd [0, 0, 0.5]));
_unit enableAI "ANIM";
// A moment to turn, then throw (the game's own throw: mods' grenade scripts, like ACE's
// flashbang, see it as a normal throw).
[{
    params ["_unit", "_muzzle"];
    if (alive _unit) then {_unit forceWeaponFire [_muzzle, _muzzle]};
}, [_unit, _muzzle], 0.4] call CBA_fnc_waitAndExecute;
_u set ["pauseUntil", (_u getOrDefault ["pauseUntil", 0]) max (_now + 2.2)];
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 %2 throws a %3 (%4) through a door at %5, %6 m", _now toFixed 1, _unit, ["frag", "flashbang"] select _flash, _mag, _en, round (_unit distance _en)]};
true
