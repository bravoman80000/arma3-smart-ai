#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Joins baked networks whose circles overlap into one network, linking spots across
 * the seams where a man can walk straight between them. Server, scheduled.
 *
 * Arguments:
 * Baked areas <ARRAY>
 */
private _areas = +_this;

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
                        private _a = _x;
                        _gj findIf {((_a get "center") distance2D (_x get "center")) < (_a get "radius") + (_x get "radius")} != -1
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
        private _parts = [[_main get "center", _main get "radius"]];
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
                _parts pushBack [_a get "center", _a get "radius"];
                GVAR(areas) deleteAt (_a get "id");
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

        // Stitch the seams: spots of different parts close together, walkable in a straight line.
        private _grid = createHashMap;
        {
            private _key = [floor ((_x select 0) / 4), floor ((_x select 1) / 4)];
            private _list = _grid getOrDefault [_key, []];
            if (_list isEqualTo []) then {_grid set [_key, _list]};
            _list pushBack _forEachIndex;
        } forEach _pos;
        private _links = 0;
        {
            private _i = _forEachIndex;
            private _p = _x;
            private _gx = floor ((_p select 0) / 4);
            private _gy = floor ((_p select 1) / 4);
            private _cands = [];
            for "_dx" from -1 to 1 do {
                for "_dy" from -1 to 1 do {
                    {
                        if (_x > _i && {(_part select _x) != (_part select _i)}) then {
                            private _q = _pos select _x;
                            private _d = _p distance _q;
                            if (_d < 4.5 && {abs ((_q select 2) - (_p select 2)) < 1}) then {_cands pushBack [_d, _x]};
                        };
                    } forEach (_grid getOrDefault [[_gx + _dx, _gy + _dy], []]);
                };
            };
            _cands sort true;
            {
                _x params ["_d", "_j"];
                if (_forEachIndex < 3 && {[_p, _pos select _j] call FUNC(canWalk)}) then {
                    (_edges select _i) pushBack [_j, _d, EDGE_WALK, [], []];
                    (_edges select _j) pushBack [_i, _d, EDGE_WALK, [], []];
                    _links = _links + 1;
                };
            } forEach _cands;
        } forEach _pos;
        diag_log format ["[Smart AI] Joined %1 baked networks into one (%2 spots, %3 seam links)", count _group, count _pos, _links];
    };
} forEach _groups;
