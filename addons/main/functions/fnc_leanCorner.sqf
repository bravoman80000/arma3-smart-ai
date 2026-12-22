#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A man on the move leans out at a corner or doorway, if one of the spots he'd like to
 * look at is hidden by an edge right here and leaning shows it (see leanSide).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Spots to look at ASL, best first <ARRAY>
 * 3: For how long (s) <NUMBER>
 *
 * Return Value:
 * Leaning <BOOL>
 */
params ["_unit", "_u", "_looks", "_secs"];

if (!GVAR(peeks) || {CBA_missionTime < (_u getOrDefault ["nextPeek", 0])} || {(_u getOrDefault ["peek", []]) isNotEqualTo []}) exitWith {false};
private _out = false;
{
    if (!_out) then {
        private _lean = [_unit, _x] call FUNC(leanSide);
        if (_lean isNotEqualTo []) then {
            [_unit, _u] call FUNC(stand);
            _out = [_unit, _u, _lean, _x, objNull, _secs] call FUNC(leanOut);
        };
    };
} forEach _looks;
_out
