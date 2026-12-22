#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Writes down where a group has just seen or heard an enemy (see knownPos).
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Enemy <OBJECT>
 * 2: Position ASL <ARRAY>
 * 3: Seen (not only heard) <BOOL> (default: true)
 */
params ["_group", "_enemy", "_pos", ["_seen", true]];

private _notes = _enemy getVariable [QGVAR(notes), createHashMap];
_enemy setVariable [QGVAR(notes), _notes];
private _key = str _group;
private _old = _notes getOrDefault [_key, []];
// [position, when, when last seen, side]
_notes set [_key, [+_pos, time, if (_seen) then {time} else {_old param [2, -1e9]}, side _group]];
