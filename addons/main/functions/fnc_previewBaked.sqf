#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Editor: a baked network's spots and links in world space, for drawing.
 *
 * Arguments:
 * 0: Logic <OBJECT>
 * 1: Baked text <STRING>
 *
 * Return Value:
 * [positions ASL, flat lines [from, to, type, ...]], or [] <ARRAY>
 */
params ["_logic", "_text"];

private _data = parseSimpleArray _text;
if (count _data < 6 || {!((_data select 0) in [1, 2])}) exitWith {[]};
_data params ["", "", "_spots", "_edges"];
private _origin = getPosASL _logic;
private _dir = getDir _logic;
private _c = cos _dir;
private _s = sin _dir;
private _pos = _spots apply {
    _x params ["_mx", "_my", "_mz"];
    _origin vectorAdd [_mx * _c + _my * _s, -_mx * _s + _my * _c, _mz]
};
private _lines = [];
{
    private _i = _forEachIndex;
    {
        _x params ["_j", "", "_type"];
        if (_j > _i || {_type in [EDGE_CLIMB, EDGE_DROP, EDGE_JUMP]}) then {_lines append [_i, _j, _type]};
    } forEach _x;
} forEach _edges;
[_pos, _lines]
