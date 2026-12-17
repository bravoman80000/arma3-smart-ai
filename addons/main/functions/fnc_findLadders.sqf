#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Every climbable ladder in a circle: built into buildings, or standalone ladder props
 * placed in Eden or by Zeus (anything whose config lists ladders).
 *
 * Arguments:
 * 0: Centre ASL <ARRAY>
 * 1: Radius (m) <NUMBER>
 *
 * Return Value:
 * [[object, ladder index, bottom ASL, top ASL], ...] <ARRAY>
 */
params ["_center", "_radius"];

private _out = [];
{
    private _cls = typeOf _x;
    private _n = GVAR(ladderClasses) getOrDefault [_cls, -1];
    if (_n < 0) then {
        _n = count getArray (configOf _x >> "ladders");
        GVAR(ladderClasses) set [_cls, _n];
    };
    for "_i" from 0 to (_n - 1) do {
        private _ends = [_x, _i] call FUNC(ladderEnds);
        if (_ends isNotEqualTo [] && {((_ends select 1) select 2) - ((_ends select 0) select 2) > 1.2}) then {
            _out pushBack ([_x, _i] + _ends);
        };
    };
} forEach (nearestObjects [ASLToAGL _center, [], _radius + 10, true]);
_out
