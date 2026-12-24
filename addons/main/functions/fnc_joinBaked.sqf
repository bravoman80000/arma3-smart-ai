#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Joins walk networks whose circles overlap into one network, linking spots across
 * the seams where a man can walk straight between them. Server, scheduled.
 * Used for baked networks at mission start and when a Zeus scan overlaps others.
 *
 * Arguments:
 * Areas <ARRAY>
 */
// Not +_this: that would deep-copy the area hashmaps and the join would be lost.
private _areas = _this select {true};

// Sort into groups of overlapping areas.
private _groups = _areas apply {[_x]};
private _changed = true;
while {_changed} do {
    _changed = false;
    for "_i" from 0 to (count _groups - 2) do {
        if (!_changed) then {
            for "_j" from (_i + 1) to (count _groups - 1) do {
                if (!_changed) then {
                    private _gi = _groups select _i;
                    private _gj = _groups select _j;
                    private _touch = _gi findIf {
                        private _pa = _x getOrDefault ["parts", [[_x get "center", _x get "radius"]]];
                        _gj findIf {
                            private _pb = _x getOrDefault ["parts", [[_x get "center", _x get "radius"]]];
                            _pa findIf {private _p = _x; _pb findIf {((_p select 0) distance2D (_x select 0)) < (_p select 1) + (_x select 1)} != -1} != -1
                        } != -1
                    } != -1;
                    if (_touch) then {
                        _gi append _gj;
                        _groups deleteAt _j;
                        _changed = true;
                    };
                };
            };
        };
    };
};

{
    private _group = _x;
    if (count _group > 1) then {
        private _main = _group select 0;
        private _pos = _main get "pos";
        private _edges = _main get "edges";
        private _info = _main get "info";
        private _cells = _main get "cells";
        private _part = _pos apply {0};
        private _parts = +(_main getOrDefault ["parts", [[_main get "center", _main get "radius"]]]);
        private _gone = [];
        {
            if (_forEachIndex > 0) then {
                private _a = _x;
                private _off = count _pos;
                _pos append (_a get "pos");
                _info append (_a get "info");
                {
                    _edges pushBack (_x apply {
                        private _e = +_x;
                        _e set [0, (_e select 0) + _off];
                        _e
                    });
                } forEach (_a get "edges");
                {
                    private _key = _x;
                    private _list = _cells getOrDefault [_key, []];
                    if (_list isEqualTo []) then {_cells set [_key, _list]};
                    {_list pushBack [_x select 0, _x select 1, _x select 2, (_x select 3) + _off]} forEach _y;
                } forEach (_a get "cells");
                private _k = _forEachIndex;
                {_part pushBack _k} forEach (_a get "pos");
                _parts append (_a getOrDefault ["parts", [[_a get "center", _a get "radius"]]]);
                if (_a getOrDefault ["baked", false]) then {_main set ["baked", true]};
                GVAR(areas) deleteAt (_a get "id");
                _gone pushBack (_a get "id");
            };
        } forEach _group;

        // Bounding circle of all parts
        private _sum = [0, 0, 0];
        {_sum = _sum vectorAdd (_x select 0)} forEach _parts;
        private _c = _sum vectorMultiply (1 / count _parts);
        private _r = 0;
        {_r = _r max (((_x select 0) distance2D _c) + (_x select 1))} forEach _parts;
        _main set ["center", _c];
        _main set ["radius", _r];
        _main set ["parts", _parts];

        // Spots both networks have for the same bit of floor become one.
        private _merged = [_pos, _edges, _info, _cells, _part] call FUNC(mergeSpots);
        _main set ["reachCache", []];
        _main set ["losCache", createHashMap];

        // Stitch the seams: spots of different parts close together, walkable in a straight line.
        private _grid = createHashMap;
        {
            private _key = [floor ((_x select 0) / 6), floor ((_x select 1) / 6)];
            private _list = _grid getOrDefault [_key, []];
            if (_list isEqualTo []) then {_grid set [_key, _list]};
            _list pushBack _forEachIndex;
        } forEach _pos;
        private _links = 0;
        {
            private _i = _forEachIndex;
            private _p = _x;
            private _gx = floor ((_p select 0) / 6);
            private _gy = floor ((_p select 1) / 6);
            private _cands = [];
            for "_dx" from -1 to 1 do {
                for "_dy" from -1 to 1 do {
                    {
                        if (_x > _i && {(_part select _x) != (_part select _i)}) then {
                            private _q = _pos select _x;
                            private _d = _p distance _q;
                            if (_d < 6 && {abs ((_q select 2) - (_p select 2)) < ((_d * 0.6) max 1)}) then {_cands pushBack [_d, _x]};
                        };
                    } forEach (_grid getOrDefault [[_gx + _dx, _gy + _dy], []]);
                };
            };
            _cands sort true;
            private _made = 0;
            {
                _x params ["_d", "_j"];
                // (Not beside a way that's as good as straight already: it only doubles it.)
                private _has = (_edges select _i) findIf {
                    _x params ["_m", "_c1", "_t1"];
                    _t1 == EDGE_WALK && {_m == _j || {_c1 < _d && {(_edges select _m) findIf {(_x select 0) == _j && {(_x select 2) == EDGE_WALK} && {_c1 + (_x select 1) <= _d * 1.1}} != -1}}}
                } != -1;
                if (_has) then {continue};
                if (_forEachIndex < 10 && {_made < 4} && {[_p, _pos select _j, true] call FUNC(canWalk)}) then {
                    (_edges select _i) pushBack [_j, _d, EDGE_WALK, [], []];
                    (_edges select _j) pushBack [_i, _d, EDGE_WALK, [], []];
                    _made = _made + 1;
                    _links = _links + 1;
                };
            } forEach _cands;
        } forEach _pos;
        {[QGVAR(netForget), [_x]] call CBA_fnc_globalEvent} forEach _gone;
        _main deleteAt "liftsFor"; // (linked again by blockTick)
        // Ladders whose top and bottom were in two different networks
        [_main] call FUNC(linkLadders);
        [_main] call FUNC(sendNetwork);
        diag_log format ["[TrueNavMesh] Joined %1 networks into one (%2 spots, %3 seam links, %4 doubled spots merged)", count _group, count _pos, _links, _merged];
    };
} forEach _groups;
