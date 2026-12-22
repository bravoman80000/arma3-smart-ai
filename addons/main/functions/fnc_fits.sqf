#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * What a man would touch walking straight from one floor point to another: from his knees
 * to his chest at the width of his shoulders, and the top of his head. Several heights,
 * because a wall can stick out at one height only: hull pieces that hang over the floor with
 * a gap under them stick out most at their bottom edge. Says nothing about the floor in
 * between.
 *
 * Arguments:
 * 0: From ASL (on the floor) <ARRAY>
 * 1: To ASL (on the floor) <ARRAY>
 * 2: Stop at the first thing in the way (cheaper, for a yes or no) <BOOL> (default: true)
 * 3: Knees and chest along the middle only (parkour beams and ledges) <BOOL> (default: false)
 * 4: Every 30 cm of height instead of every 45 (walk network scans) <BOOL> (default: not 2)
 *
 * Return Value:
 * Hits as from rayHits, [] = he fits <ARRAY>
 */
params ["_a", "_b", ["_first", true], ["_slim", false], ["_fine", !(param [2, true])]];

private _side = vectorNormalized [(_a select 1) - (_b select 1), (_b select 0) - (_a select 0), 0] vectorMultiply 0.25;
private _lines = if (_slim) then {
    [[[0, 0, 0], 0.5], [[0, 0, 0], 1.4]]
} else {
    private _l = [];
    {
        _l pushBack [_side, _x];
        _l pushBack [_side vectorMultiply -1, _x];
    } forEach ([[0.5, 0.95, 1.4], [0.5, 0.8, 1.1, 1.4]] select _fine);
    _l pushBack [[0, 0, 0], GVAR(headroom) - 0.1];
    _l
};
private _hits = [];
{
    _x params ["_off", "_h"];
    private _o = _off vectorAdd [0, 0, _h];
    _hits append ([_a vectorAdd _o, _b vectorAdd _o] call FUNC(rayHits));
    if (_first && {_hits isNotEqualTo []}) exitWith {};
} forEach _lines;
_hits
