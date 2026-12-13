#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * One frame of an area scan. Three passes:
 *  FLOORS: a vertical line down each grid column finds every floor with headroom
 *          (ground, storeys, roofs, tunnels under the terrain).
 *  NUDGE:  points hugging a wall are pushed off it so men don't scrape corners.
 *  LINKS:  neighbouring points are joined where a man can walk, open a door,
 *          climb, drop or vault between them.
 *
 * Arguments:
 * 0: PFH arguments [area] <ARRAY>
 * 1: PFH handle <NUMBER>
 */
params ["_args", "_handle"];
_args params ["_area"];

private _t0 = diag_tickTime;
private _budget = GVAR(scanBudget) / 1000;
private _center = _area get "center";
_center params ["_cx", "_cy", "_cz"];
private _s = _area get "spacing";
private _pos = _area get "pos";
private _col = _area get "col";
private _edges = _area get "edges";
private _cells = _area get "cells";
private _i = _area get "i";
private _phase = _area get "phase";
private _headroom = GVAR(headroom);
private _maxStep = GVAR(maxStep);
private _dead = _area get "dead";

private _fnc_link = {
    params ["_from", "_to", "_type", ["_extra", []]];
    private _d = (_pos select _from) distance (_pos select _to);
    private _cost = _d + ([0, 1.5, 4, 2.5, 3] select _type);
    (_edges select _from) pushBack [_to, _cost, _type, _extra];
};

while {_phase != "DONE" && {diag_tickTime - _t0 < _budget}} do {
    switch (_phase) do {
        case "FLOORS": {
            private _columns = _area get "columns";
            if (_i >= count _columns) exitWith {_phase = "NUDGE"; _i = 0};
            (_columns select _i) params ["_ix", "_iy"];
            private _x = _cx + _ix * _s;
            private _y = _cy + _iy * _s;
            private _top = (_cz + GVAR(scanUp)) max (getTerrainHeightASL [_x, _y] + 2);
            private _bottom = _cz - GVAR(scanDown);

            // Collect every surface top to bottom. Continue below the terrain for tunnels.
            private _hits = [];
            private _from = [_x, _y, _top];
            for "_pass" from 1 to 4 do {
                if (_from select 2 <= _bottom) exitWith {};
                private _h = [_from, [_x, _y, _bottom], 24, false] call FUNC(rayHits);
                if (_h isEqualTo []) exitWith {};
                _hits append _h;
                private _last = _h select -1;
                if (!isNull (_last select 2) && {count _h < 20}) exitWith {};
                _from = (_last select 0) vectorAdd [0, 0, -0.03];
            };

            private _prevZ = _top + 100;
            private _prevTerrain = false;
            {
                _x params ["_p", "_normal", "_obj"];
                // A floor faces up, has headroom, and is not buried right under the terrain.
                if (_normal select 2 > 0.6 && {_prevZ - (_p select 2) >= _headroom} && {!_prevTerrain}) then {
                    private _idx = count _pos;
                    _pos pushBack _p;
                    _col pushBack [_ix, _iy];
                    _edges pushBack [];
                    private _list = _cells getOrDefault [[_ix, _iy], []];
                    if (_list isEqualTo []) then {_cells set [[_ix, _iy], _list]};
                    _list pushBack _idx;
                };
                _prevZ = _p select 2;
                _prevTerrain = isNull _obj;
            } forEach _hits;
            _i = _i + 1;
        };

        case "NUDGE": {
            if (_i >= count _pos) exitWith {_phase = "LINKS"; _i = 0};
            private _p = _pos select _i;
            private _c = _p vectorAdd [0, 0, 1];
            private _push = [0, 0, 0];
            {
                private _h = [_c, _c vectorAdd (_x vectorMultiply 0.45)] call FUNC(rayHits);
                if (_h isNotEqualTo []) then {
                    private _dist = ((_h select 0) select 0) distance _c;
                    _push = _push vectorAdd (_x vectorMultiply (_dist - 0.45));
                };
            } forEach [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0]];
            if (_push isNotEqualTo [0, 0, 0]) then {
                _p = _p vectorAdd _push;
                _pos set [_i, _p];
            };
            // Is there floor (or a wall) a step to each side? A point with a drop on
            // both sides is a wall top or thin ledge: nobody should walk there.
            private _open = [];
            {
                private _o = _p vectorAdd _x;
                private _wall = ([_p vectorAdd [0, 0, 0.3], _o vectorAdd [0, 0, 0.3]] call FUNC(rayHits)) isNotEqualTo [];
                _open pushBack (!_wall && {([_o vectorAdd [0, 0, 0.3], _o vectorAdd [0, 0, -0.5]] call FUNC(rayHits)) isEqualTo []});
            } forEach [[0.35, 0, 0], [-0.35, 0, 0], [0, 0.35, 0], [0, -0.35, 0]];
            if ((_open select 0 && {_open select 1}) || {_open select 2 && {_open select 3}}) then {
                (_area get "dead") set [_i, true];
            };
            _i = _i + 1;
        };

        case "LINKS": {
            if (_i >= count _pos) exitWith {_phase = "SEEDS"; _i = 0};
            if (_i in _dead) exitWith {_i = _i + 1};
            private _a = _pos select _i;
            (_col select _i) params ["_ix", "_iy"];

            // Walk, door, climb and drop links to the next column over.
            {
                _x params ["_dx", "_dy"];
                private _axis = _dx == 0 || {_dy == 0};
                {
                    private _j = _x;
                    private _b = _pos select _j;
                    private _dz = (_b select 2) - (_a select 2);
                    if (_j in _dead) then {
                    } else { if (abs _dz <= _maxStep) then {
                        // Knee height checked at both shoulders, so men don't clip corners.
                        private _side = vectorNormalized [(_a select 1) - (_b select 1), (_b select 0) - (_a select 0), 0] vectorMultiply 0.25;
                        private _r1 = ([(_a vectorAdd _side) vectorAdd [0, 0, 0.5], (_b vectorAdd _side) vectorAdd [0, 0, 0.5]] call FUNC(rayHits))
                            + ([(_a vectorDiff _side) vectorAdd [0, 0, 0.5], (_b vectorDiff _side) vectorAdd [0, 0, 0.5]] call FUNC(rayHits));
                        private _r2 = [_a vectorAdd [0, 0, 1.4], _b vectorAdd [0, 0, 1.4]] call FUNC(rayHits);
                        if (_r1 isEqualTo [] && {_r2 isEqualTo []}) then {
                            [_i, _j, EDGE_WALK] call _fnc_link;
                            [_j, _i, EDGE_WALK] call _fnc_link;
                        } else {
                            private _door = [_r1 + _r2] call FUNC(doorFromHits);
                            if (_door isNotEqualTo []) then {
                                [_i, _j, EDGE_DOOR, _door] call _fnc_link;
                                [_j, _i, EDGE_DOOR, _door] call _fnc_link;
                            };
                        };
                    } else {
                        if (_axis && {abs _dz <= GVAR(maxDrop)}) then {
                            private _lo = [_a, _b] select (_dz < 0);
                            private _hi = [_b, _a] select (_dz < 0);
                            private _loIdx = [_i, _j] select (_dz < 0);
                            private _hiIdx = [_j, _i] select (_dz < 0);
                            private _hz = _hi select 2;
                            // Room to go up from the low spot, and over the edge at the top.
                            private _clear = ([_lo vectorAdd [0, 0, 0.3], [_lo select 0, _lo select 1, _hz + 1.3]] call FUNC(rayHits)) isEqualTo []
                                && {([[_lo select 0, _lo select 1, _hz + 0.6], _hi vectorAdd [0, 0, 0.6]] call FUNC(rayHits)) isEqualTo []}
                                && {([[_lo select 0, _lo select 1, _hz + 1.3], _hi vectorAdd [0, 0, 1.3]] call FUNC(rayHits)) isEqualTo []};
                            if (_clear) then {
                                [_hiIdx, _loIdx, EDGE_DROP] call _fnc_link;
                                if (GVAR(allowClimb) && {abs _dz <= GVAR(maxClimb)}) then {
                                    [_loIdx, _hiIdx, EDGE_CLIMB] call _fnc_link;
                                };
                            };
                        };
                    }; };
                } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
            } forEach [[1, 0], [0, 1], [1, 1], [-1, 1]];

            // Vault links two columns over: blocked at the knee, clear at the chest.
            if (GVAR(allowVault)) then {
                {
                    _x params ["_dx", "_dy"];
                    {
                        private _j = _x;
                        private _b = _pos select _j;
                        if (!(_j in _dead) && {abs ((_b select 2) - (_a select 2)) <= 0.5}) then {
                            private _knee = [_a vectorAdd [0, 0, 0.4], _b vectorAdd [0, 0, 0.4]] call FUNC(rayHits);
                            if (_knee isNotEqualTo [] && {([_knee] call FUNC(doorFromHits)) isEqualTo []}
                                && {([_a vectorAdd [0, 0, 1.25], _b vectorAdd [0, 0, 1.25]] call FUNC(rayHits)) isEqualTo []}
                                && {([_a vectorAdd [0, 0, 1.6], _b vectorAdd [0, 0, 1.6]] call FUNC(rayHits)) isEqualTo []}
                            ) then {
                                [_i, _j, EDGE_VAULT] call _fnc_link;
                                [_j, _i, EDGE_VAULT] call _fnc_link;
                            };
                        };
                    } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
                } forEach [[2, 0], [0, 2]];
            };
            _i = _i + 1;
        };
        // Keep only what can be reached from where people are (or the scan centre):
        // rooftops and the outsides of walls nobody can get to are dropped.
        case "SEEDS": {
            private _seeds = [];
            private _radius = _area get "radius";
            {
                private _n = [_area, getPosASL _x, 3] call FUNC(nearestNode);
                if (_n >= 0) then {_seeds pushBackUnique _n};
            } forEach (allUnits select {alive _x && {_x distance2D _center < _radius}});
            private _c = [_area, _center, 4] call FUNC(nearestNode);
            if (_c >= 0) then {_seeds pushBackUnique _c};
            if (_seeds isEqualTo []) exitWith {_phase = "DONE"};
            private _reached = createHashMap;
            {_reached set [_x, true]} forEach _seeds;
            _area set ["reached", _reached];
            _area set ["queue", _seeds];
            _phase = "FLOOD";
            _i = 0;
        };
        case "FLOOD": {
            private _queue = _area get "queue";
            if (_i >= count _queue) exitWith {_phase = "PRUNE"; _i = 0};
            private _reached = _area get "reached";
            {
                private _to = _x select 0;
                if !(_to in _reached) then {
                    _reached set [_to, true];
                    _queue pushBack _to;
                };
            } forEach (_edges select (_queue select _i));
            _i = _i + 1;
        };
        case "PRUNE": {
            if (_i >= count _pos) exitWith {
                _area deleteAt "queue";
                _area deleteAt "reached";
                _phase = "DONE";
            };
            if !(_i in (_area get "reached")) then {
                _dead set [_i, true];
                _edges set [_i, []];
            };
            _i = _i + 1;
        };
    };
};

_area set ["i", _i];
_area set ["phase", _phase];

if (_phase == "DONE") then {
    [_handle] call CBA_fnc_removePerFrameHandler;
    _area deleteAt "columns";
    _area set ["ready", true];
    private _links = 0;
    {_links = _links + count _x} forEach _edges;
    _area set ["links", _links];
    [format ["Area scanned: %1 usable points, %2 links, %3 s", count _pos - count _dead, _links, (diag_tickTime - (_area get "started")) toFixed 1]] call FUNC(feedback);
    [_area] call FUNC(sendNetwork);
};
