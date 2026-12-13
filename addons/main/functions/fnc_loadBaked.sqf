#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Turns a baked Walk Network logic into a ready area at mission start. Server only.
 *
 * Arguments:
 * 0: Logic <OBJECT>
 *
 * Return Value:
 * Area, or an empty hashmap <HASHMAP>
 */
params ["_logic"];

private _text = _logic getVariable [QGVAR(navData), ""];
if (_text == "") exitWith {createHashMap};
private _data = parseSimpleArray _text;
if (count _data < 6 || {!((_data select 0) in [1, 2])}) exitWith {
    diag_log format ["[Smart AI] Walk Network %1: baked data unreadable (%2 characters)", _logic, count _text];
    createHashMap
};
_data params ["", "_radius", "_spots", "_edges", "_cellList", "_info"];

private _origin = getPosASL _logic;
if (count _data >= 7) then {
    // Height above the terrain where it was baked (the logic itself may have been put on the ground)
    _origin set [2, getTerrainHeightASL _origin + (_data select 6)];
};
diag_log format ["[Smart AI] Walk Network at %1 (height above terrain %2, baked at %3)", _origin, ((getPosATL _logic) select 2) toFixed 1, _data param [6, "unknown"]];
private _dir = getDir _logic;
private _c = cos _dir;
private _s = sin _dir;
private _fnc_world = {
    _this params ["_mx", "_my", "_mz"];
    _origin vectorAdd [_mx * _c + _my * _s, -_mx * _s + _my * _c, _mz]
};

private _pos = _spots apply {_x call _fnc_world};
private _doors = createHashMap;
private _edgesW = _edges apply {
    _x apply {
        _x params ["_to", "_cost", "_type", "_door", "_v"];
        private _extra = [];
        if (_type == EDGE_DOOR) then {
            _type = EDGE_WALK;
            if (_door isNotEqualTo []) then {
                _door params ["_cls", "_rel", "_n"];
                private _obj = _doors getOrDefault [[_cls, _rel], objNull];
                if (isNull _obj) then {
                    _obj = (nearestObjects [ASLToAGL (_rel call _fnc_world), [_cls], 3, true]) param [0, objNull];
                    _doors set [[_cls, _rel], _obj];
                };
                if (!isNull _obj) then {_type = EDGE_DOOR; _extra = [_obj, _n]};
            };
        };
        private _via = if (_v isEqualTo []) then {[]} else {[(_v select 0) call _fnc_world, (_v select 1) call _fnc_world]};
        [_to, _cost, _type, _extra, _via]
    }
};
private _cells = createHashMap;
{
    private _p = (_x select [0, 3]) call _fnc_world;
    private _key = [floor (_p select 0), floor (_p select 1)];
    private _list = _cells getOrDefault [_key, []];
    if (_list isEqualTo []) then {_cells set [_key, _list]};
    _list pushBack (_p + [_x select 3]);
} forEach _cellList;

private _id = GVAR(nextAreaId);
GVAR(nextAreaId) = _id + 1;
private _area = createHashMapFromArray [
    ["id", _id],
    ["center", _origin],
    ["radius", _radius],
    ["spacing", 1],
    ["ready", true],
    ["eden", false],
    ["baked", true],
    ["pos", _pos],
    ["edges", _edgesW],
    ["cells", _cells],
    ["info", _info apply {_x apply {_x > 0}}],
    ["blocked", createHashMap],
    ["dead", createHashMap]
];
GVAR(areas) set [_id, _area];
// Check: do the spots sit on a floor in the mission? (If not, the network is misplaced.)
private _onFloor = {
    (lineIntersectsSurfaces [_x vectorAdd [0, 0, 0.6], _x vectorAdd [0, 0, -0.6], objNull, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo []
    || {abs ((getTerrainHeightASL _x) - (_x select 2)) < 0.6}
} count _pos;
diag_log format ["[Smart AI] Walk Network %1 loaded as network %2: %3 spots, %4 on a floor, origin ASL %5, logic ASL %6 ATL %7, dir %8",
    _logic, _id, count _pos, _onFloor, _origin, getPosASL _logic, getPosATL _logic, _dir];
_area set ["onFloor", _onFloor];
_area
