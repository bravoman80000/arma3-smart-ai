#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Links two points of a walk network by hand (an opening, ramp top or seam the scan
 * missed). Used by Zeus "Link" and by Eden Walk Link modules.
 *
 * Arguments:
 * 0: Area <HASHMAP>
 * 1: From ASL <ARRAY>
 * 2: To ASL <ARRAY>
 * 3: Kind: 0 walk (a door in the way makes it a door link), 1 climb up / drop down,
 *    2 drop only (from the higher end) <NUMBER> (default: 0)
 *
 * Return Value:
 * Link type added, or an error text <NUMBER or STRING>
 */
params ["_area", "_from", "_to", ["_kind", 0]];

if (count _area == 0 || {!(_area getOrDefault ["ready", false])}) exitWith {"both ends must be inside one walk network"};
private _a = [_area, _from] call FUNC(nearestNode);
private _b = [_area, _to] call FUNC(nearestNode);
if (_a < 0 || {_b < 0}) exitWith {"no walk network at one of the ends"};
if (_a == _b) exitWith {"both ends are in the same spot"};

private _pos = _area get "pos";
private _edges = _area get "edges";
private _cost = ((_pos select _a) distance _from) + (_from distance _to) + (_to distance (_pos select _b)) + 0.5;
private _type = EDGE_WALK;
private _door = [];
if (_kind == 0) then {
    // A door in the way becomes a door link, so the AI open it.
    private _hits = ([_from vectorAdd [0, 0, 1], _to vectorAdd [0, 0, 1], 8] call FUNC(rayHits));
    _door = [_hits] call FUNC(doorFromHits);
    if (_door isEqualTo [] && {_hits isNotEqualTo []}) then {
        // Something else in the way (modded door with odd names): open whatever it is.
        private _obj = (_hits select 0) select 3;
        if (isNull _obj) then {_obj = (_hits select 0) select 2};
        if (!isNull _obj) then {_door = [_obj, 1]};
    };
    _type = [EDGE_WALK, EDGE_DOOR] select (_door isNotEqualTo []);
};
// Already linked this way (a module applied again after a join): nothing to do.
if ((_edges select _a) findIf {(_x select 0) == _b && {(_x select 2) == _type || {_kind > 0}}} != -1) exitWith {_type};

if (_kind == 0) then {
    (_edges select _a) pushBack [_b, _cost, _type, _door, [_from, _to]];
    (_edges select _b) pushBack [_a, _cost, _type, _door, [_to, _from]];
} else {
    // Higher end first
    private _hiA = (_from select 2) >= (_to select 2);
    private _hi = [_b, _a] select _hiA;
    private _lo = [_a, _b] select _hiA;
    private _pHi = [_to, _from] select _hiA;
    private _pLo = [_from, _to] select _hiA;
    (_edges select _hi) pushBack [_lo, _cost + 2.5, EDGE_DROP, [], [_pHi, _pLo]];
    _type = EDGE_DROP;
    if (_kind == 1) then {
        (_edges select _lo) pushBack [_hi, _cost + 4, EDGE_CLIMB, [], [_pLo, _pHi]];
        _type = EDGE_CLIMB;
    };
};
(_area get "blocked") deleteAt [_a, _b];
(_area get "blocked") deleteAt [_b, _a];
_type
