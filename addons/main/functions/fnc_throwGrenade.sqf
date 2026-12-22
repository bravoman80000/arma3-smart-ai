#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * At a door, with an enemy known to be just inside the room beyond: throw a flashbang
 * (ACE M84) or else a frag in first, if he carries one and it's safe (see throwAt). One
 * grenade per door every 15 s.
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

if (!GVAR(grenades) || {!(_unit getVariable [QGVAR(crouch), false])} || {!([_unit] call FUNC(nadeFree))}) exitWith {false};
private _now = CBA_missionTime;
if (_now < (_u getOrDefault ["nextNade", 0])) exitWith {false};
private _key = _door apply {round _x};
if (_now < (GVAR(doorNades) getOrDefault [_key, -1])) exitWith {false};

// The enemy: inside, a few metres past the door.
private _en = _unit findNearestEnemy (ASLToAGL _door);
if (isNull _en || {!alive _en} || {(_unit knowsAbout _en) < 1}) exitWith {false};
// (Where he's thought to be, not where he really is.)
private _P = [_unit, _en] call FUNC(knownPos);
if (_P isEqualTo []) exitWith {false};
if ((_P distance _door) > 12 || {(_P distance _door) > (_P distance _unit) - 0.5} || {abs ((_P select 2) - (_door select 2)) > 2.5}) exitWith {false};

// At him, or else straight through the doorway into the room.
private _in = vectorNormalized [(_door select 0) - ((getPosASL _unit) select 0), (_door select 1) - ((getPosASL _unit) select 1), 0];
if !([_unit, _u, [_P, _door vectorAdd (_in vectorMultiply 4), _door vectorAdd (_in vectorMultiply 2.5)], "through a door"] call FUNC(throwAt)) exitWith {false};
_u set ["nextNade", _now + 20];
GVAR(doorNades) set [_key, _now + 15];
true
