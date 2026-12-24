#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * One frame of an area scan. A dense pass finds every bit of floor, then it is
 * dissolved into a light network of room spots:
 *  FLOORS:  a vertical line down each grid column finds every floor with headroom
 *           (ground, storeys, roofs, tunnels under the terrain).
 *  NUDGE:   points hugging a wall are pushed off it so men don't scrape corners;
 *           wall tops, thin ledges and places a man doesn't fit (low or narrow at any
 *           height) are dropped.
 *  LINKS:   neighbouring points are joined where a man can walk, open a door,
 *           climb, drop or vault between them.
 *  SEEDS, FLOOD, PRUNE: only what can be reached from the ground, people or the
 *           scan centre is kept (no rooftops or wall outsides nobody can get to).
 *  CLUSTER: points are grouped into patches of floor a few metres across that can be
 *           crossed in a straight line from their middle (the "room spots").
 *  PORTALS: the best crossing between each pair of neighbouring spots (a doorway,
 *           a gap, a climb...) becomes one link of the light network.
 *  EXTRA:   spots close together that a man can walk straight between are linked too, so
 *           there's more than one way along a hallway or up a ramp.
 *  INFO:    each spot learns whether it is on the ground, open, and under a roof.
 *  The dense points are thrown away at the end.
 *
 * Arguments:
 * 0: PFH arguments [area] <ARRAY>
 * 1: PFH handle, -1 when stepped by an editor bake <NUMBER>
 */
params ["_args", "_handle"];
_args params ["_area"];

private _t0 = diag_tickTime;
private _budget = (_area getOrDefault ["budget", GVAR(scanBudget)]) / 1000;
private _center = _area get "center";
_center params ["_cx", "_cy", "_cz"];
private _s = _area get "spacing";
private _pos = _area get "pos";
private _col = _area get "col";
private _edges = _area get "edges";
private _cells = _area get "fcells";
private _ter = _area get "ter";
private _i = _area get "i";
private _phase = _area get "phase";
private _headroom = GVAR(headroom);
private _maxStep = GVAR(maxStep);
private _dead = _area get "dead";
private _parkour = _area getOrDefault ["parkour", false];

private _fnc_link = {
    params ["_from", "_to", "_type", ["_extra", []]];
    private _d = (_pos select _from) distance (_pos select _to);
    private _cost = _d + ([0, 1.5, 4, 2.5, 3, 6, 3] select _type);
    (_edges select _from) pushBack [_to, _cost, _type, _extra];
};

// Closed door props are looked through while finding floors and links (see DOORS).
// Closed door props are looked through while links are found (see DOORS). Not while
// floors are found: a door prop's own threshold is floor, and looking through it found
// the gap under the door instead (AI were routed down into it and out of the far side).
GVAR(rayIgnore) = [[], _area getOrDefault ["doors", []]] select (_phase in ["NUDGE", "LINKS"]);

while {_phase != "DONE" && {diag_tickTime - _t0 < _budget}} do {
    switch (_phase) do {
        // Door props are looked through while floors and links are found, so a closed door
        // doesn't hide the floor under it or block the way; links through them are
        // marked as door links afterwards.
        case "DOORS": {
            // In the editor, props synced to a Door module are doors (their whole class).
            if (is3DEN) then {
                {
                    if (typeOf _x in [QGVAR(doorModule), QGVAR(avoidModule)]) then {
                        private _kind = if (typeOf _x == QGVAR(avoidModule)) then {2} else {(_x get3DENAttribute QGVAR(doorKind)) param [0, 0]};
                        if !(_kind isEqualType 0) then {_kind = 0};
                        {
                            private _o = _x select 1;
                            if (_o isEqualType objNull) then {
                                if (_kind == 2) then {
                                    GVAR(noWalk) set [toLowerANSI typeOf _o, true];
                                } else {
                                    GVAR(doorClasses) set [typeOf _o, _kind == 0];
                                };
                            };
                        } forEach (get3DENConnections _x);
                    };
                } forEach ((all3DENEntities select 3) + (all3DENEntities select 0));
            };
            private _doors = (nearestObjects [ASLToAGL _center, [], (_area get "radius") + 5, true]) select {
                !(_x isKindOf "AllVehicles") && {[_x] call FUNC(isDoorObject)}
            };
            _area set ["doors", _doors];
            // Which props count as doors here (seen through by the scan, opened by the AI).
            // A ramp or floor piece wrongly taken for a door would leave a hole in the network.
            if (_doors isNotEqualTo []) then {
                private _types = [];
                {_types pushBackUnique typeOf _x} forEach _doors;
                diag_log format ["[TrueNavMesh] Scan %1: %2 door props (%3)", _area get "id", count _doors, _types joinString ", "];
            };
            _phase = "FLOORS";
            _i = 0;
        };
        case "FLOORS": {
            private _columns = _area get "columns";
            if (_i >= count _columns) exitWith {_phase = "NUDGE"; _i = 0};
            (_columns select _i) params ["_ix", "_iy"];
            private _x = _cx + _ix * _s;
            private _y = _cy + _iy * _s;
            private _top = (_cz + (_area getOrDefault ["up", GVAR(scanUp)])) max (getTerrainHeightASL [_x, _y] + 2);
            private _bottom = _cz - (_area getOrDefault ["down", GVAR(scanDown)]);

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
            // Floors that only exist in a model's visual shape (some curved ramps and decks
            // have no solid geometry where men walk, only a walking surface): an upward face
            // of a structure with no solid floor within 0.4 m of it counts too.
            if (GVAR(visualFloors)) then {
                private _added = false;
                {
                    _x params ["_vp", "_vn", "_vo", "_vpar"];
                    private _vz = _vp select 2;
                    if (!isNull _vo && {(_vn select 2) > 0.6} && {!(_vpar isKindOf "AllVehicles")} && {!(_vo isKindOf "AllVehicles")}
                        && {!(_vo in GVAR(rayIgnore))} && {!(_vpar in GVAR(rayIgnore))}
                        && {_hits findIf {abs (((_x select 0) select 2) - _vz) < 0.4} == -1}
                    ) then {
                        _hits pushBack [_vp, _vn, _vo, _vpar];
                        _added = true;
                        _area set ["visual", (_area getOrDefault ["visual", 0]) + 1];
                    };
                } forEach (lineIntersectsSurfaces [[_x, _y, _top], [_x, _y, _bottom], objNull, objNull, true, 12, "VIEW", "NONE", true]);
                // Top to bottom again.
                if (_added) then {_hits = [_hits, [], {-((_x select 0) select 2)}, "ASCEND"] call BIS_fnc_sortBy};
            };

            // Grid luck: a sample that lands on a lip, a bevel or a seam between two floor
            // pieces sees a slanted face, and the floor there was missed (moving the logic
            // half a metre "fixed" it). Look again a little to each side and keep the
            // flattest floor found close by.
            if (!_parkour) then {
                private _off = _s * 0.35;
                {
                    _x params ["_p", "_normal", "_obj"];
                    private _nz = _normal select 2;
                    if (!isNull _obj && {_nz > 0.2} && {_nz < 0.92}) then {
                        private _best = [];
                        private _bestZ = _nz;
                        {
                            private _q = _p vectorAdd _x;
                            {
                                if (!isNull (_x select 2) && {((_x select 1) select 2) > _bestZ + 0.08}) then {
                                    _best = _x;
                                    _bestZ = (_x select 1) select 2;
                                };
                            } forEach ([_q vectorAdd [0, 0, 0.5], _q vectorAdd [0, 0, -0.5], 1] call FUNC(rayHits));
                        } forEach [[_off, 0, 0], [-_off, 0, 0], [0, _off, 0], [0, -_off, 0]];
                        if (_best isNotEqualTo []) then {
                            _hits set [_forEachIndex, _best];
                            _area set ["resampled", (_area getOrDefault ["resampled", 0]) + 1];
                        };
                    };
                } forEach _hits;
            };

            // Door props are floor only at their threshold: the top of a door's frame (its
            // lintel, a few metres up) isn't somewhere to stand, and meshing it made climbs
            // and drops up and down every door face.
            private _doorList = _area getOrDefault ["doors", []];
            if (_doorList isNotEqualTo []) then {
                _hits = _hits select {
                    private _o = _x select 3;
                    if (isNull _o) then {_o = _x select 2};
                    if (isNull _o || {!(_o in _doorList)}) then {true} else {
                        private _bottom = ((_o modelToWorldWorld [0, 0, ((boundingBoxReal _o) select 0) select 2]) select 2);
                        (((_x select 0) select 2) - _bottom) < 1.5
                    };
                };
            };

            private _prevZ = _top + 100;
            private _prevTerrain = false;
            private _claims = _area getOrDefault ["claims", []];
            private _myC = [_cx, _cy];
            {
                _x params ["_p", "_normal", "_obj", ["_parent", objNull]];
                // Left to an overlapping Walk Network whose centre is closer (editor bakes).
                private _claimed = _claims isNotEqualTo [] && {
                    private _dMe = _p distance2D _myC;
                    _claims findIf {
                        _x params ["_o", "_r", "_z0", "_z1", ["_box", []]];
                        private _d = _p distance2D _o;
                        _d < _r && {(_p select 2) >= _z0} && {(_p select 2) <= _z1} && {_dMe - _d > 1.5} && {
                            // (Really inside its box or oval, not only the circle round it:
                            // else a corner is left to it that it never meshes.)
                            _box isEqualTo [] || {
                                _box params ["_ba", "_bb", "_bdir", "_brect"];
                                private _wx = (_p select 0) - (_o select 0);
                                private _wy = (_p select 1) - (_o select 1);
                                private _lx = _wx * cos _bdir - _wy * sin _bdir;
                                private _ly = _wx * sin _bdir + _wy * cos _bdir;
                                [((_lx / _ba) ^ 2) + ((_ly / _bb) ^ 2) <= 1, abs _lx <= _ba && {abs _ly <= _bb}] select _brect
                            }
                        }
                    } != -1
                };
                if (_claimed) then {_area set ["claimed", (_area getOrDefault ["claimed", 0]) + 1]};
                if (isNull _parent) then {_parent = _obj};
                // A floor faces up, has headroom, is not buried right under the terrain, and
                // is not on a prop the AI must never walk on.
                if (!_claimed && {_normal select 2 > 0.6} && {_prevZ - (_p select 2) >= _headroom} && {!_prevTerrain}
                    && {isNull _parent || {!(toLowerANSI typeOf _parent in GVAR(noWalk))}}
                ) then {
                    private _idx = count _pos;
                    _pos pushBack _p;
                    _col pushBack [_ix, _iy];
                    _ter pushBack isNull _obj;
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
            GVAR(rayIgnore) = _area getOrDefault ["doors", []];
            private _p = _pos select _i;
            private _c = _p vectorAdd [0, 0, 1];
            private _push = [0, 0, 0];
            private _walls = false;
            // Parkour: only a nudge, so a point on a narrow beam stays on it.
            private _off = [0.45, 0.15] select _parkour;
            {
                private _h = [_c, _c vectorAdd (_x vectorMultiply _off)] call FUNC(rayHits);
                private _in = 0;
                if (_h isNotEqualTo []) then {_in = _off - (((_h select 0) select 0) distance _c)};
                // Head and shoulders: a wall that leans inward is closer up there.
                if (!_parkour) then {
                    private _c2 = _p vectorAdd [0, 0, 1.55];
                    _h = [_c2, _c2 vectorAdd (_x vectorMultiply 0.35)] call FUNC(rayHits);
                    if (_h isNotEqualTo []) then {_in = _in max (0.35 - (((_h select 0) select 0) distance _c2))};
                };
                if (_in > 0) then {
                    _push = _push vectorDiff (_x vectorMultiply _in);
                    _walls = true;
                };
            } forEach [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0]];
            if (_push isNotEqualTo [0, 0, 0]) then {
                _p = _p vectorAdd _push;
                _pos set [_i, _p];
            };
            // Does all of a man fit there now? (Between two walls too close together, or
            // pushed in under something low, he doesn't. Looking up, not only sideways: right
            // under a wall that hangs over the floor there may be nothing beside him.)
            private _tight = !_parkour && {
                private _c1 = _p vectorAdd [0, 0, 1];
                private _c2 = _p vectorAdd [0, 0, 1.55];
                ([_p vectorAdd [0, 0, 0.2], _p vectorAdd [0, 0, _headroom]] call FUNC(rayHits)) isNotEqualTo []
                || {_walls && {[[0.22, 0, 0], [-0.22, 0, 0], [0, 0.22, 0], [0, -0.22, 0]] findIf {
                    ([_c1, _c1 vectorAdd _x] call FUNC(rayHits)) isNotEqualTo [] || {([_c2, _c2 vectorAdd _x] call FUNC(rayHits)) isNotEqualTo []}
                } != -1}}
            };
            if (_tight) exitWith {
                _dead set [_i, true];
                _area set ["tight", (_area getOrDefault ["tight", 0]) + 1];
                _i = _i + 1;
            };
            // Is there floor (or a wall) a step to each side? A point with a drop on
            // both sides is a wall top or thin ledge: nobody should walk there.
            private _open = [];
            {
                private _o = _p vectorAdd _x;
                private _wall = ([_p vectorAdd [0, 0, 0.3], _o vectorAdd [0, 0, 0.3]] call FUNC(rayHits)) isNotEqualTo [];
                // (Looking for floor, a door's threshold counts.)
                private _ign = GVAR(rayIgnore);
                GVAR(rayIgnore) = [];
                _open pushBack (!_wall && {([_o vectorAdd [0, 0, 0.3], _o vectorAdd [0, 0, -0.5]] call FUNC(rayHits)) isEqualTo []});
                GVAR(rayIgnore) = _ign;
            } forEach [[0.35, 0, 0], [-0.35, 0, 0], [0, 0.35, 0], [0, -0.35, 0]];
            if (_parkour) then {
                // Thin ledges and wall tops are kept in a parkour area; a point with a drop
                // beside it is where jumps may start.
                if (true in _open) then {(_area get "edgePts") set [_i, true]};
            } else {
                if ((_open select 0 && {_open select 1}) || {_open select 2 && {_open select 3}}) then {
                    (_area get "dead") set [_i, true];
                } else {
                    // Ledges: a point with a drop beside it is moved back from the edge, so
                    // routes keep men off it.
                    if (true in _open) then {
                        private _away = [0, 0, 0];
                        {
                            if (_open select _forEachIndex) then {_away = _away vectorDiff _x};
                        } forEach [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0]];
                        if (_away isNotEqualTo [0, 0, 0]) then {
                            private _q = _p vectorAdd ((vectorNormalized _away) vectorMultiply 0.3);
                            if (([_p vectorAdd [0, 0, 0.5], _q vectorAdd [0, 0, 0.5]] call FUNC(rayHits)) isEqualTo []) then {
                                private _h = [_q vectorAdd [0, 0, 0.4], _q vectorAdd [0, 0, -0.4]] call FUNC(rayHits);
                                if (_h isNotEqualTo []) then {_pos set [_i, ((_h select 0) select 0)]};
                            };
                        };
                        _area set ["ledges", (_area getOrDefault ["ledges", 0]) + 1];
                    };
                };
            };
            _i = _i + 1;
        };

        case "LINKS": {
            if (_i >= count _pos) exitWith {
                GVAR(rayIgnore) = [];
                _phase = ["DOORLINKS", "LADDERS"] select ((_area getOrDefault ["doors", []]) isEqualTo []);
                _i = 0;
            };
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
                    // A slope steeper than a step between columns (a ramp's crest): still a walk
                    // if the floor runs smoothly between them.
                    private _slope = abs _dz > _maxStep && {abs _dz <= ((_a distance2D _b) * 1.25)} && {
                        private _m = (_a vectorAdd _b) vectorMultiply 0.5;
                        private _ign = GVAR(rayIgnore);
                        GVAR(rayIgnore) = [];
                        private _mh = [_m vectorAdd [0, 0, 0.6], _m vectorAdd [0, 0, -0.6], 3] call FUNC(rayHits);
                        GVAR(rayIgnore) = _ign;
                        _mh isNotEqualTo [] && {abs ((((_mh select 0) select 0) select 2) - (_m select 2)) < 0.2}
                    };
                    if (_j in _dead) then {
                    } else { if (abs _dz <= _maxStep || {_slope}) then {
                        // Room for all of him, so men don't clip corners, sloping walls or low beams.
                        private _hits = [_a, _b, false, _parkour] call FUNC(fits);
                        if (_hits isEqualTo []) then {
                            [_i, _j, EDGE_WALK] call _fnc_link;
                            [_j, _i, EDGE_WALK] call _fnc_link;
                        } else {
                            private _door = [_hits] call FUNC(doorFromHits);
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

            // Seams: where two floor pieces meet with a small lip, crack or bevel, the row of
            // columns on the seam can find no floor (the ray hits the bevel's slope, or falls
            // through the crack), cutting everything beyond it off. Walk across one missing
            // column when there is solid floor, at the right height, under the middle.
            if (!_parkour) then {
                {
                    _x params ["_dx", "_dy"];
                    private _mid = _cells getOrDefault [[_ix + _dx, _iy + _dy], []];
                    {
                        private _j = _x;
                        private _b = _pos select _j;
                        private _dz = (_b select 2) - (_a select 2);
                        if (!(_j in _dead) && {abs _dz <= _maxStep}
                            && {_mid findIf {abs (((_pos select _x) select 2) - ((_a select 2) + _dz / 2)) < 0.8} == -1}
                        ) then {
                            private _m = (_a vectorAdd _b) vectorMultiply 0.5;
                            private _ign = GVAR(rayIgnore);
                            GVAR(rayIgnore) = [];
                            private _mh = [_m vectorAdd [0, 0, 0.5], _m vectorAdd [0, 0, -0.5], 3] call FUNC(rayHits);
                            GVAR(rayIgnore) = _ign;
                            if (_mh isNotEqualTo [] && {abs ((((_mh select 0) select 0) select 2) - (_m select 2)) < 0.35}
                                && {([_a, _b, true, false, true] call FUNC(fits)) isEqualTo []}
                            ) then {
                                [_i, _j, EDGE_WALK] call _fnc_link;
                                [_j, _i, EDGE_WALK] call _fnc_link;
                                _area set ["seams", (_area getOrDefault ["seams", 0]) + 1];
                            };
                        };
                    } forEach (_cells getOrDefault [[_ix + 2 * _dx, _iy + 2 * _dy], []]);
                } forEach [[1, 0], [0, 1]];
            };

            // Parkour jumps: from the edge of a drop, across a gap of 1 to 2.2 m to floor on
            // the same level or a little lower, with nothing in the way and no floor between.
            if (_parkour && {_i in (_area get "edgePts")}) then {
                {
                    private _dir = _x;
                    private _done = false;
                    for "_d" from 1 to 2.2 step (_s max 0.3) do {
                        if (_done) exitWith {};
                        private _t = _a vectorAdd [_d * sin _dir, _d * cos _dir, 0];
                        private _tix = round (((_t select 0) - _cx) / _s);
                        private _tiy = round (((_t select 1) - _cy) / _s);
                        {
                            private _j = _x;
                            private _b = _pos select _j;
                            private _dz = (_b select 2) - (_a select 2);
                            if (!_done && {!(_j in _dead)} && {_dz > -1.2} && {_dz < 0.4} && {(_b distance2D _t) < (_s max 0.3)}
                                && {(_edges select _i) findIf {(_x select 0) == _j} == -1}
                            ) then {
                                private _mid = (_a vectorAdd _b) vectorMultiply 0.5;
                                if (([_mid vectorAdd [0, 0, 0.3], _mid vectorAdd [0, 0, -1.2]] call FUNC(rayHits)) isEqualTo []
                                    && {([_a vectorAdd [0, 0, 0.5], _b vectorAdd [0, 0, 0.5]] call FUNC(rayHits)) isEqualTo []}
                                    && {([_a vectorAdd [0, 0, 1.5], _b vectorAdd [0, 0, 1.5]] call FUNC(rayHits)) isEqualTo []}
                                ) then {
                                    [_i, _j, EDGE_JUMP] call _fnc_link;
                                    if (_dz > -0.4) then {[_j, _i, EDGE_JUMP] call _fnc_link};
                                    _done = true;
                                };
                            };
                        } forEach (_cells getOrDefault [[_tix, _tiy], []]);
                    };
                } forEach [0, 45, 90, 135, 180, 225, 270, 315];
            };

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
                                // Room for his shoulders and over the top: something to vault, not
                                // the foot of a wall.
                                && {
                                    private _side = vectorNormalized [(_a select 1) - (_b select 1), (_b select 0) - (_a select 0), 0] vectorMultiply 0.25;
                                    private _mid = (_a vectorAdd _b) vectorMultiply 0.5;
                                    ([_mid vectorAdd [0, 0, 1.25], _mid vectorAdd [0, 0, 2.2]] call FUNC(rayHits)) isEqualTo []
                                    && {[_side, _side vectorMultiply -1] findIf {
                                        ([_a vectorAdd _x vectorAdd [0, 0, 1.25], _b vectorAdd _x vectorAdd [0, 0, 1.25]] call FUNC(rayHits)) isNotEqualTo []
                                    } == -1}
                                }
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
        // Walk links that pass through a (now shown again) door prop become door links.
        case "DOORLINKS": {
            if (_i >= count _pos) exitWith {_phase = "LADDERS"; _i = 0};
            if (_i in _dead) exitWith {_i = _i + 1};
            private _a = _pos select _i;
            private _near = (_area get "doors") select {(_x distance2D _a) < 10};
            if (_near isNotEqualTo []) then {
                {
                    private _edge = _x;
                    _edge params ["_j", "_cost", "_type"];
                    if (_type == EDGE_WALK) then {
                        private _b = _pos select _j;
                        {
                            private _hit = (lineIntersectsSurfaces [_a vectorAdd [0, 0, 1], _b vectorAdd [0, 0, 1], objNull, objNull, true, 1, "GEOM", "NONE"])
                                + (lineIntersectsSurfaces [_a vectorAdd [0, 0, 0.5], _b vectorAdd [0, 0, 0.5], objNull, objNull, true, 1, "GEOM", "NONE"]);
                            private _door = _x;
                            if (_hit findIf {(_x select 2) == _door || {(_x select 3) == _door}} != -1) exitWith {
                                _edge set [2, EDGE_DOOR];
                            };
                        } forEach _near;
                    };
                } forEach (_edges select _i);
                // Fill in which door, and its cost
                {
                    if ((_x select 2) == EDGE_DOOR && {(_x select 3) isEqualTo []}) then {
                        private _b = _pos select (_x select 0);
                        private _mid = (_a vectorAdd _b) vectorMultiply 0.5;
                        private _door = objNull;
                        private _bd = 1e9;
                        {
                            private _d = (getPosASL _x) distance2D _mid;
                            if (_d < _bd) then {_bd = _d; _door = _x};
                        } forEach _near;
                        _x set [3, [_door, 1]];
                        _x set [1, (_x select 1) + 1.5];
                    };
                } forEach (_edges select _i);
            };
            _i = _i + 1;
        };

        // Ladders (built in or standalone props): the floor at the foot of each is linked
        // to the floor at its top, so floors only a ladder reaches are kept.
        case "LADDERS": {
            private _fnc_point = {
                params ["_p", "_zMin", "_zMax", "_highest"];
                private _ix = round (((_p select 0) - _cx) / _s);
                private _iy = round (((_p select 1) - _cy) / _s);
                private _n = ceil (1.5 / _s);
                private _best = -1;
                private _score = 1e9;
                for "_dx" from -_n to _n do {
                    for "_dy" from -_n to _n do {
                        {
                            private _q = _pos select _x;
                            private _h = _q distance2D _p;
                            private _z = _q select 2;
                            if (!(_x in _dead) && {_h <= 1.5} && {_z >= _zMin} && {_z <= _zMax}) then {
                                private _sc = if (_highest) then {_h - _z * 3} else {_h + abs (_z - (_p select 2))};
                                if (_sc < _score) then {_score = _sc; _best = _x};
                            };
                        } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
                    };
                };
                _best
            };
            {
                _x params ["_obj", "_idx", "_bottom", "_top"];
                private _lo = [_bottom, (_bottom select 2) - 1, (_bottom select 2) + 1, false] call _fnc_point;
                if (_lo >= 0) then {
                    private _hi = [_top, (((_pos select _lo) select 2) + 1.5) max ((_top select 2) - 3), (_top select 2) + 0.8, true] call _fnc_point;
                    if (_hi >= 0) then {
                        [_lo, _hi, EDGE_LADDER, [_obj, _idx]] call _fnc_link;
                        [_hi, _lo, EDGE_LADDER, [_obj, _idx]] call _fnc_link;
                    };
                };
            } forEach ([_center, _area get "radius"] call FUNC(findLadders));
            _phase = "SEEDS";
            _i = 0;
        };

        // Keep only what can be reached from the ground, from where people are, or from the
        // scan centre: rooftops and the outsides of walls nobody can get to are dropped.
        case "SEEDS": {
            private _seeds = [];
            {if (_x && {!(_forEachIndex in _dead)}) then {_seeds pushBack _forEachIndex}} forEach _ter;
            private _radius = _area get "radius";
            private _fnc_near = {
                params ["_p"];
                private _ix = round (((_p select 0) - _cx) / _s);
                private _iy = round (((_p select 1) - _cy) / _s);
                private _best = -1;
                private _bd = 3;
                for "_dx" from -3 to 3 do {
                    for "_dy" from -3 to 3 do {
                        {
                            private _q = _pos select _x;
                            private _dz = (_q select 2) - (_p select 2);
                            private _d = (_q distance2D _p) + abs _dz;
                            if (_dz > -2 && {_dz < 1} && {_d < _bd} && {!(_x in _dead)}) then {_bd = _d; _best = _x};
                        } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
                    };
                };
                _best
            };
            {
                private _n = [getPosASL _x] call _fnc_near;
                if (_n >= 0) then {_seeds pushBackUnique _n};
            } forEach (allUnits select {alive _x && {_x distance2D _center < _radius}});
            private _c = [_center] call _fnc_near;
            if (_c < 0) then {
                // The centre is in mid-air: the floor below it (a floating composition
                // isn't connected to the ground, so it needs a seed of its own).
                private _bd = 1e9;
                private _ix = round (((_center select 0) - _cx) / _s);
                private _iy = round (((_center select 1) - _cy) / _s);
                for "_dx" from -4 to 4 do {
                    for "_dy" from -4 to 4 do {
                        {
                            private _dz = (_cz - ((_pos select _x) select 2));
                            if (_dz > -1 && {_dz < 20} && {_dz < _bd} && {!(_x in _dead)}) then {_bd = _dz; _c = _x};
                        } forEach (_cells getOrDefault [[_ix + _dx, _iy + _dy], []]);
                    };
                };
            };
            if (_c >= 0) then {_seeds pushBackUnique _c};
            // In the editor, placed men count as people in the area too.
            if (is3DEN) then {
                {
                    if (_x isKindOf "CAManBase" && {_x distance2D _center < _radius}) then {
                        private _n = [getPosASL _x] call _fnc_near;
                        if (_n >= 0) then {_seeds pushBackUnique _n};
                    };
                } forEach (all3DENEntities select 0);
            };
            private _reached = createHashMap;
            {_reached set [_x, true]} forEach _seeds;
            _area set ["reached", _reached];
            _area set ["queue", _seeds];
            _phase = ["FLOOD", "PRUNE"] select (_seeds isEqualTo []);
            _i = 0;
        };
        case "FLOOD": {
            private _queue = _area get "queue";
            if (_i >= count _queue) exitWith {_phase = "ISLANDS"; _i = 0};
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
        case "ISLANDS": {
            // Rooms nothing reached (behind doors the scan didn't recognise, floating
            // compositions): keep any sizeable floor that has a roof over it, so a big
            // structure isn't cut down to the room around the logic. Rooftops and wall
            // tops (no roof) are still dropped.
            private _reached = _area get "reached";
            private _seen = _area getOrDefault ["seen", createHashMap];
            _area set ["seen", _seen];
            while {_i < count _pos && {(_i in _reached) || {_i in _dead} || {_i in _seen}}} do {_i = _i + 1};
            if (_i >= count _pos) exitWith {_area deleteAt "seen"; _phase = "PRUNE"; _i = 0};
            private _comp = [_i];
            _seen set [_i, true];
            private _k = 0;
            while {_k < count _comp} do {
                {
                    private _to = _x select 0;
                    if (!(_to in _seen) && {!(_to in _dead)}) then {_seen set [_to, true]; _comp pushBack _to};
                } forEach (_edges select (_comp select _k));
                _k = _k + 1;
            };
            if (count _comp >= 40) then {
                private _step = ((count _comp) / 6) max 1;
                private _roofed = 0;
                for "_m" from 0 to 5 do {
                    private _p = _pos select (_comp select (floor (_m * _step) min (count _comp - 1)));
                    if ((lineIntersectsSurfaces [_p vectorAdd [0, 0, 1.2], _p vectorAdd [0, 0, 40], objNull, objNull, true, 1, "GEOM", "NONE"]) isNotEqualTo []) then {_roofed = _roofed + 1};
                };
                if (_roofed >= 4 || {GVAR(keepIslands) == "ALL"}) then {
                    {_reached set [_x, true]} forEach _comp;
                    _area set ["islands", (_area getOrDefault ["islands", 0]) + 1];
                } else {
                    // Logged, so a floor nothing walks to (a missed link) can be found.
                    private _p = _pos select (_comp select 0);
                    diag_log format ["[TrueNavMesh] Scan %1: dropped an open floor nothing walks to: %2 points, near ASL %3 (%4 m above the scan centre)", _area get "id", count _comp, _p apply {round _x}, round ((_p select 2) - _cz)];
                };
            };
            _i = _i + 1;
        };
        case "PRUNE": {
            if (_i >= count _pos) exitWith {
                _area deleteAt "queue";
                _area deleteAt "reached";
                _area set ["cl", createHashMap];   // point -> spot
                _area set ["cPos", []];
                _area set ["cSize", []];           // [points, points on terrain]
                _area set ["mCells", createHashMap];
                _phase = "CLUSTER";
                _i = 0;
            };
            private _reached = _area get "reached";
            if (count _reached > 0 && {!(_i in _reached)}) then {
                // Counted for the bake's note (floors that were found but cut off).
                if (_area get "eden" && {!(_i in _dead)}) then {
                    private _drop = _area getOrDefault ["dropped", []];
                    _drop pushBack _i;
                    _area set ["dropped", _drop];
                };
                _dead set [_i, true];
                _edges set [_i, []];
            };
            _i = _i + 1;
        };

        case "CLUSTER": {
            if (_i >= count _pos) exitWith {_phase = "PORTALS"; _i = 0; _area set ["best", createHashMap]};
            private _cl = _area get "cl";
            if (_i in _dead || {_i in _cl}) exitWith {_i = _i + 1};
            private _cPos = _area get "cPos";
            private _R = _area getOrDefault ["spotSize", GVAR(spotSize)];

            // Rough patch around this point (no rays), to find its middle.
            private _seedP = _pos select _i;
            private _blob = [_i];
            private _inBlob = createHashMapFromArray [[_i, true]];
            private _q = 0;
            while {_q < count _blob} do {
                private _n = _blob select _q;
                _q = _q + 1;
                {
                    _x params ["_to", "", "_type"];
                    if (_type == EDGE_WALK && {!(_to in _inBlob)} && {!(_to in _cl)}) then {
                        private _p = _pos select _to;
                        if (_p distance2D _seedP <= _R && {abs ((_p select 2) - (_seedP select 2)) <= 1}) then {
                            _inBlob set [_to, true];
                            _blob pushBack _to;
                        };
                    };
                } forEach (_edges select _n);
            };
            private _sum = [0, 0, 0];
            {_sum = _sum vectorAdd (_pos select _x)} forEach _blob;
            private _mid = _sum vectorMultiply (1 / count _blob);
            private _centre = _i;
            private _bd = 1e9;
            {
                private _d = (_pos select _x) distance _mid;
                if (_d < _bd) then {_bd = _d; _centre = _x};
            } forEach _blob;

            // The real patch: points walkable from the middle in a straight line.
            private _c = count _cPos;
            private _cp = _pos select _centre;
            _cPos pushBack _cp;
            _cl set [_centre, _c];
            private _members = [_centre];
            private _rejected = createHashMap;
            _q = 0;
            while {_q < count _members} do {
                private _n = _members select _q;
                _q = _q + 1;
                {
                    _x params ["_to", "", "_type"];
                    if (_type == EDGE_WALK && {!(_to in _cl)} && {!(_to in _rejected)}) then {
                        private _p = _pos select _to;
                        if (_p distance2D _cp <= _R && {abs ((_p select 2) - (_cp select 2)) <= 1}
                            && {([_cp, _p, true, _parkour, !_parkour] call FUNC(fits)) isEqualTo []}
                        ) then {
                            _cl set [_to, _c];
                            _members pushBack _to;
                        } else {
                            _rejected set [_to, true];
                        };
                    };
                } forEach (_edges select _n);
            };

            // Floor index: which spot each square metre of floor belongs to.
            private _mCells = _area get "mCells";
            private _onTerrain = 0;
            {
                private _p = _pos select _x;
                if (_ter select _x) then {_onTerrain = _onTerrain + 1};
                private _key = [floor (_p select 0), floor (_p select 1)];
                private _list = _mCells getOrDefault [_key, []];
                if (_list isEqualTo []) then {_mCells set [_key, _list]};
                if (_list findIf {(_x select 3) == _c && {abs ((_x select 2) - (_p select 2)) < 0.5}} == -1) then {
                    _list pushBack [_p select 0, _p select 1, _p select 2, _c];
                };
            } forEach _members;
            (_area get "cSize") pushBack [count _members, _onTerrain];
            if (_i in _cl) then {_i = _i + 1};
        };

        case "PORTALS": {
            if (_i >= count _pos) exitWith {_phase = "COARSE"; _i = 0};
            private _cl = _area get "cl";
            private _ci = _cl getOrDefault [_i, -1];
            if (_ci >= 0) then {
                private _cPos = _area get "cPos";
                private _best = _area get "best";
                private _a = _pos select _i;
                private _ca = _cPos select _ci;
                {
                    _x params ["_j", "_cost", "_type", "_extra"];
                    private _cj = _cl getOrDefault [_j, -1];
                    if (_cj >= 0 && {_cj != _ci}) then {
                        private _b = _pos select _j;
                        private _score = (_ca distance _a) + _cost + (_b distance (_cPos select _cj));
                        private _key = [_ci, _cj, _type];
                        private _old = _best getOrDefault [_key, []];
                        if (_old isEqualTo [] || {_score < (_old select 0)}) then {
                            _best set [_key, [_score, _a, _b, _extra]];
                        };
                    };
                } forEach (_edges select _i);
            };
            _i = _i + 1;
        };

        case "COARSE": {
            // Swap the dense points for the light network.
            private _cPos = _area get "cPos";
            private _cEdges = _cPos apply {[]};
            {
                _x params ["_ci", "_cj", "_type"];
                _y params ["_score", "_a", "_b", "_extra"];
                (_cEdges select _ci) pushBack [_cj, _score, _type, _extra, [_a, _b]];
            } forEach (_area get "best");
            _area set ["fine", count _pos - count _dead];
            _area set ["pos", _cPos];
            _area set ["edges", _cEdges];
            _area set ["cells", _area get "mCells"];
            _area set ["dead", createHashMap];
            {_area deleteAt _x} forEach ["cPos", "mCells", "best", "cl", "col", "ter", "fcells", "edgePts"];
            _pos = _cPos;
            _edges = _cEdges;
            _phase = ["EXTRA", "INFO"] select _parkour;
            _i = 0;
        };

        // Links so far only join patches of floor that touch at the right place. Any two spots
        // close together with a straight walk between them (floor, height and width checked
        // all the way) are linked as well: nearest first, up to 8 walking links a spot.
        // (Spots are looked up on a 6 m grid, so a big ship takes longer in proportion only.)
        case "EXTRA": {
            if (_i >= count _pos) exitWith {_area deleteAt "grid"; _area deleteAt "doors"; _phase = "INFO"; _i = 0};
            private _grid = _area getOrDefault ["grid", createHashMap];
            if (count _grid == 0) then {
                {
                    private _key = [floor ((_x select 0) / 6), floor ((_x select 1) / 6)];
                    private _list = _grid getOrDefault [_key, []];
                    if (_list isEqualTo []) then {_grid set [_key, _list]};
                    _list pushBack _forEachIndex;
                } forEach _pos;
                _area set ["grid", _grid];
            };
            private _a = _pos select _i;
            private _mine = _edges select _i;
            private _n = {(_x select 2) == EDGE_WALK} count _mine;
            if (_n < 8) then {
                private _gx = floor ((_a select 0) / 6);
                private _gy = floor ((_a select 1) / 6);
                private _cands = [];
                for "_dx" from -1 to 1 do {
                    for "_dy" from -1 to 1 do {
                        {
                            private _b = _pos select _x;
                            private _d = _a distance _b;
                            if (_x > _i && {_d < 6} && {abs ((_b select 2) - (_a select 2)) < ((_d * 0.7) max 0.6)}) then {_cands pushBack [_d, _x]};
                        } forEach (_grid getOrDefault [[_gx + _dx, _gy + _dy], []]);
                    };
                };
                _cands sort true;
                private _doors = _area getOrDefault ["doors", []];
                {
                    _x params ["_d", "_j"];
                    if (_n >= 8) exitWith {};
                    if (_mine findIf {(_x select 0) == _j && {(_x select 2) in [EDGE_WALK, EDGE_DOOR]}} != -1) then {continue};
                    if ({(_x select 2) == EDGE_WALK} count (_edges select _j) >= 8) then {continue};
                    private _b = _pos select _j;
                    // (Not past a door prop that happens to stand open: that way needs a door link.)
                    private _mid = (_a vectorAdd _b) vectorMultiply 0.5;
                    if (_doors findIf {private _o = getPosASL _x; (_o distance _mid) < _d / 2 + 1.5 && {([_o select 0, _o select 1, _a select 2] distance _mid) < _d / 2 + 0.5}} != -1) then {continue};
                    if ([_a, _b, true] call FUNC(canWalk)) then {
                        _mine pushBack [_j, _d, EDGE_WALK, [], []];
                        (_edges select _j) pushBack [_i, _d, EDGE_WALK, [], []];
                        _n = _n + 1;
                        _area set ["extra", (_area getOrDefault ["extra", 0]) + 1];
                    };
                } forEach _cands;
            };
            _i = _i + 1;
        };

        case "INFO": {
            if (_i >= count _pos) exitWith {_area deleteAt "cSize"; _phase = "DONE"};
            private _p = _pos select _i;
            ((_area get "cSize") select _i) params ["_n", "_onTerrain"];
            private _roof = ([_p vectorAdd [0, 0, 2], _p vectorAdd [0, 0, 40]] call FUNC(rayHits)) isNotEqualTo [];
            // Open: a patch of at least ~12 square metres (a room or yard, not a corridor).
            (_area get "info") pushBack [_onTerrain * 2 > _n, !_parkour && {_n * _s * _s >= 12}, _roof, _parkour];
            _i = _i + 1;
        };
    };
};

GVAR(rayIgnore) = [];

// Time spent per stage, reported when done (to see where a slow scan goes)
private _was = _area get "phase";
if (_phase != _was) then {
    private _times = _area getOrDefault ["times", []];
    _times pushBack [_was, diag_tickTime - (_area getOrDefault ["phaseT", _area get "started"])];
    _area set ["times", _times];
    _area set ["phaseT", diag_tickTime];
};
_area set ["i", _i];
_area set ["phase", _phase];

if (_phase == "DONE") then {
    if (_handle >= 0) then {[_handle] call CBA_fnc_removePerFrameHandler};
    _area deleteAt "columns";
    _area set ["ready", true];
    private _links = 0;
    {_links = _links + count _x} forEach _edges;
    _area set ["links", _links];
    [format ["Area scanned: %1 floor points became %2 spots, %3 links, %4 s",
        _area get "fine", count _pos, _links, (diag_tickTime - (_area get "started")) toFixed 1]] call FUNC(feedback);
    private _times = _area getOrDefault ["times", []];
    private _sum = createHashMap;
    {_sum set [_x select 0, (_sum getOrDefault [_x select 0, 0]) + (_x select 1)]} forEach _times;
    private _parts = [];
    {_parts pushBack format ["%1 %2s", toLower _x, _y toFixed 0]} forEach _sum;
    diag_log format ["[TrueNavMesh] Scan %1: %2 m, %3 floor points (%7 from visual surfaces, %8 seams bridged, %9 moved back from ledges, %10 resampled off lips/seams, %11 dropped as too low or narrow for a man), %4 spots, %12 extra links between them, %6 closed-off rooms kept, stages: %5", _area get "id", _area get "radius", _area get "fine", count _pos, _parts joinString ", ", _area getOrDefault ["islands", 0], _area getOrDefault ["visual", 0], _area getOrDefault ["seams", 0], _area getOrDefault ["ledges", 0], _area getOrDefault ["resampled", 0], _area getOrDefault ["tight", 0], _area getOrDefault ["extra", 0]];
    if (_area get "eden") then {[format ["Stages: %1", _parts joinString ", "]] call FUNC(feedback)};
    // Ladder links between spots (also ladders the dense pass didn't reach)
    [_area] call FUNC(linkLadders);
    if !(_area get "eden") then {
        // Pieces Zeus placed before the scan are part of the network now: they don't block it.
        private _c = _area get "center";
        private _r = _area get "radius";
        private _began = CBA_missionTime - (diag_tickTime - (_area get "started"));
        private _in = 0;
        {
            _x params ["_obj", "_made"];
            if (!isNull _obj && {_made <= _began} && {(_obj distance2D _c) < _r + (boundingBoxReal _obj) # 2}) then {
                _obj setVariable [QGVAR(inScan), getPosASL _obj, true];
                _in = _in + 1;
            };
        } forEach (GVAR(newProps) + (GVAR(dynProps) apply {[_x, _x getVariable [QGVAR(propMade), 0]]}));
        ["placed", ["scan %1 done: %2 placed piece(s) are part of the network and don't block it", _area get "id", _in]] call FUNC(debugLog);
        // Overlapping networks (baked or scanned) become one, linked across the seams.
        private _touch = (values GVAR(areas)) select {
            (_x get "ready") && {(_x get "id") isNotEqualTo (_area get "id")}
            && {((_x getOrDefault ["parts", [[_x get "center", _x get "radius"]]]) findIf {((_x select 0) distance2D _c) < (_x select 1) + _r}) != -1}
        };
        if (_touch isEqualTo []) then {
            [_area] call FUNC(sendNetwork);
        } else {
            // The older (or baked) network first, so it keeps its id and stays preferred
            (_touch + [_area]) spawn FUNC(joinBaked);
        };
    };
};
