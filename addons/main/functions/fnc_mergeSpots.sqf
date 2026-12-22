#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Where two walk networks overlap both have a spot for the same bit of floor. Such a pair
 * becomes one spot (the one of the network that comes first, so its numbers don't change)
 * that keeps the links of both. Only plain walking spots right by each other, and only if
 * every link still works from the spot that stays. Scheduled, see joinBaked.
 *
 * Arguments (all changed in place):
 * 0: Spots <ARRAY>
 * 1: Links of each <ARRAY>
 * 2: What's known of each <ARRAY>
 * 3: Floor cells <HASHMAP>
 * 4: Which network each came from <ARRAY>
 *
 * Return Value:
 * Spots merged away <NUMBER>
 */
params ["_pos", "_edges", "_info", "_cells", "_part"];

private _grid = createHashMap;
{
    private _key = [floor ((_x select 0) / 2), floor ((_x select 1) / 2)];
    private _list = _grid getOrDefault [_key, []];
    if (_list isEqualTo []) then {_grid set [_key, _list]};
    _list pushBack _forEachIndex;
} forEach _pos;
// Spots with a door, climb, drop... of theirs or leading to them stay as they are.
private _keep = createHashMap;
{
    private _i = _forEachIndex;
    {
        if ((_x select 2) != EDGE_WALK) then {_keep set [_i, true]; _keep set [_x select 0, true]};
    } forEach _x;
} forEach _edges;

private _into = createHashMap; // spot -> the one it becomes
for "_j" from (count _pos - 1) to 0 step -1 do {
    if ((_part select _j) == 0 || {_j in _keep}) then {continue};
    private _q = _pos select _j;
    private _gx = floor ((_q select 0) / 2);
    private _gy = floor ((_q select 1) / 2);
    private _cands = [];
    for "_dx" from -1 to 1 do {
        for "_dy" from -1 to 1 do {
            {
                if ((_part select _x) < (_part select _j) && {!(_x in _into)}) then {
                    private _p = _pos select _x;
                    private _d = _p distance _q;
                    if (_d < 1.3 && {abs ((_p select 2) - (_q select 2)) < 0.4}) then {_cands pushBack [_d, _x]};
                };
            } forEach (_grid getOrDefault [[_gx + _dx, _gy + _dy], []]);
        };
    };
    if (_cands isEqualTo []) then {continue};
    _cands sort true;
    private _i = (_cands select 0) select 1;
    private _p = _pos select _i;
    if ((_p distance _q) > 0.05 && {!([_q, _p, true] call FUNC(canWalk))}) then {continue};
    // Every link of it has to start as well from the spot that stays.
    private _mine = _edges select _j;
    if (_mine findIf {
        private _next = if ((_x param [4, []]) isEqualTo []) then {_pos select (_x select 0)} else {(_x param [4, []]) select 0};
        (_p distance _next) > 0.3 && {!([_p, _next, true] call FUNC(canWalk))}
    } != -1) then {continue};
    _into set [_j, _i];
    _keep set [_i, true];
    // (Links straight from spot to spot were checked with the other end where it is now.)
    {if ((_x param [4, []]) isEqualTo []) then {_keep set [_x select 0, true]}} forEach _mine;
};
if (count _into == 0) exitWith {0};

// All at once: men may be using the network.
isNil {
    private _new = []; // old number -> new number
    private _n = 0;
    {
        if (_forEachIndex in _into) then {_new pushBack -1} else {_new pushBack _n; _n = _n + 1};
    } forEach _pos;
    {_new set [_x, _new select _y]} forEach _into;
    // Links: those of a merged spot go to the one that stays.
    {(_edges select _y) append (_edges select _x)} forEach _into;
    private _stays = createHashMap;
    {_stays set [_y, true]} forEach _into;
    private _pos2 = [];
    private _edges2 = [];
    private _info2 = [];
    private _part2 = [];
    {
        if (_forEachIndex in _into) then {continue};
        private _me = count _pos2;
        private _here = _x;
        private _moved = _forEachIndex in _stays;
        private _links = [];
        private _walk = createHashMap; // to -> its place in _links
        {
            _x params ["_to", "_cost", "_type", "_extra", ["_via", []]];
            private _oldTo = _to;
            _to = _new select _to;
            if (_to == _me && {_type == EDGE_WALK}) then {continue};
            if (_type != EDGE_WALK) then {_links pushBack [_to, _cost, _type, _extra, _via]; continue};
            // (A link with an end that moved: its length afresh.)
            if (_moved || {_oldTo in _into}) then {
                private _way = [_here] + _via + [_pos select (_into getOrDefault [_oldTo, _oldTo])];
                _cost = 0;
                for "_k" from 1 to (count _way - 1) do {_cost = _cost + ((_way select (_k - 1)) distance (_way select _k))};
            };
            private _link = [_to, _cost, _type, _extra, _via];
            private _had = _walk getOrDefault [_to, -1];
            if (_had < 0) then {_walk set [_to, _links pushBack _link]} else {
                if (_cost < ((_links select _had) select 1)) then {_links set [_had, _link]};
            };
        } forEach (_edges select _forEachIndex);
        _pos2 pushBack _x;
        _edges2 pushBack _links;
        _info2 pushBack (_info select _forEachIndex);
        _part2 pushBack (_part select _forEachIndex);
    } forEach _pos;
    {
        {_x set [3, _new select (_x select 3)]} forEach _y;
    } forEach _cells;
    // (The same arrays, the network holds on to them.)
    {
        _x params ["_old", "_fresh"];
        _old resize 0;
        _old append _fresh;
    } forEach [[_pos, _pos2], [_edges, _edges2], [_info, _info2], [_part, _part2]];
};
count _into
