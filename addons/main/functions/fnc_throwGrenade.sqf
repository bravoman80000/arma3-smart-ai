#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * At a door, with an enemy known to be inside the room beyond: throw a flashbang or else a
 * frag in first, if he carries one and it's safe (see throwAt). From beside the door it goes
 * round the frame. One grenade per door every 15 s. The door has to be open.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: The doorway ASL <ARRAY>
 * 3: Which way it leads in <NUMBER> (default: -1 = away from him)
 * 4: Only ask whether he'd want to <BOOL> (default: false)
 *
 * Return Value:
 * Threw one (or would want to) <BOOL>
 */
params ["_unit", "_u", "_door", ["_dir", -1], ["_ask", false]];

if (!GVAR(grenades) || {isNil QGVAR(nadeMags)} || {!(_unit getVariable [QGVAR(crouch), false])}) exitWith {false};
private _may = [_unit] call FUNC(nadeFree);
if (_may == 0) exitWith {false};
private _now = CBA_missionTime;
if (_now < (_u getOrDefault ["nextNade", 0])) exitWith {false};
private _key = _door apply {round _x};
if (_now < (GVAR(doorNades) getOrDefault [_key, -1])) exitWith {false};
private _has = ((_unit getVariable [QGVAR(nadesHeld), []]) + magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
private _flash = _has findIf {(GVAR(nadeMags) get toLowerANSI _x) select 0} != -1;
if (_has isEqualTo [] || {_may == 1 && {!_flash}}) exitWith {false};

// The enemy: inside, a few metres past the door. (A flashbang also for one further in.)
private _en = _unit findNearestEnemy (ASLToAGL _door);
if (isNull _en || {!alive _en} || {(_unit knowsAbout _en) < 1}) exitWith {false};
// (Where he's thought to be, not where he really is.)
private _P = [_unit, _en] call FUNC(knownPos);
if (_P isEqualTo []) exitWith {false};
if (_dir < 0) then {_dir = _unit getDir _door};
private _in = [sin _dir, cos _dir, 0];
if ((_P distance _door) > ([12, 20] select _flash) || {((_P vectorDiff _door) vectorDotProduct _in) < 0.5} || {abs ((_P select 2) - (_door select 2)) > 2.5}) exitWith {false};
if (_ask) exitWith {true};

// At him, or else straight through the doorway into the room.
private _gates = [0.05, 0.35] apply {(_door vectorAdd (_in vectorMultiply _x)) vectorAdd [0, 0, 1.2]};
if !([_unit, _u, [_P, _door vectorAdd (_in vectorMultiply 4.5), _door vectorAdd (_in vectorMultiply 6), _door vectorAdd (_in vectorMultiply 3)], "through a door", _gates, _may == 2] call FUNC(throwAt)) exitWith {false};
_u set ["nextNade", _now + 20];
GVAR(doorNades) set [_key, _now + 15];
true
