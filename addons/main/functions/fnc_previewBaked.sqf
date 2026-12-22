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
private _fnc_world = {
    params ["_mx", "_my", "_mz"];
    _origin vectorAdd [_mx * _c + _my * _s, -_mx * _s + _my * _c, _mz]
};
private _pos = _spots apply {_x call _fnc_world};
private _links = _edges apply {
    _x apply {
        _x params ["_j", "_cost", "_type", "", ["_via", []]];
        [_j, _cost, _type, [], _via apply {_x call _fnc_world}]
    }
};
[_pos, _links] call FUNC(netLines)
