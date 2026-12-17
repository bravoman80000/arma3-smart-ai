#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The two ends of one of an object's ladders (config ladders[], memory points).
 *
 * Arguments:
 * 0: Object <OBJECT>
 * 1: Ladder index <NUMBER>
 *
 * Return Value:
 * [bottom ASL, top ASL], or [] if it has no such ladder <ARRAY>
 */
params ["_obj", "_idx"];

if (isNull _obj) exitWith {[]};
private _ladders = getArray (configOf _obj >> "ladders");
if (_idx >= count _ladders) exitWith {[]};
private _l = _ladders select _idx;
if (!(_l isEqualType []) || {count _l < 2}) exitWith {[]};
private _ends = [_l select 0, _l select 1] apply {
    private _rel = _obj selectionPosition [_x, "Memory"];
    if (_rel isEqualTo [0, 0, 0]) then {[]} else {_obj modelToWorldWorld _rel}
};
if ([] in _ends) exitWith {[]};
_ends params ["_a", "_b"];
if ((_a select 2) > (_b select 2)) then {[_b, _a]} else {[_a, _b]}
