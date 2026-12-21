#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain (once a second, where AI groups are local). One brain per side:
 *  - Territory: every walk-network spot remembers which side stood on it last, and where
 *    each side last knew of enemies (fades after 2 min).
 *  - Contacts: the enemies the side's walked groups know about, bunched 15 m together.
 *    (Each group still only knows what it knows: a team is only made for a contact one
 *    of its men's groups knows about.)
 *  - Teams: idle walked men who are close by walking distance on the walk network (not
 *    straight-line distance: two men on either side of a wall are far apart) are put
 *    together in temporary teams of a few men. A team is a real group, so it moves in
 *    the spread formation (wedge in the open, file in corridors). Teams short of men
 *    pick up idle men they pass. When the contact is over the men go back to their
 *    own groups.
 *  - Jobs: ASSAULT moves on the enemy by the shortest way (stacking at doors), OVERWATCH
 *    follows an assault team about one room behind and holds the angles it passed,
 *    HOLD takes spots in the side's own ground that can see the enemy's way in.
 */
if (!GVAR(squadBrain) || {count GVAR(areas) == 0}) exitWith {
    {[_x, "squad brain off"] call FUNC(teamDisband)} forEach +GVAR(teams);
};

private _now = CBA_missionTime;
GVAR(teams) = GVAR(teams) select {!isNull _x && {!isNil {_x getVariable QGVAR(team)}}};

// The walk-network spot a position stands on (no rays: the 1 m floor index).
private _fnc_spotAt = {
    params ["_area", "_p"];
    private _cells = _area get "cells";
    private _best = -1;
    private _bd = 1e9;
    for "_dx" from -1 to 1 do {
        for "_dy" from -1 to 1 do {
            {
                private _d = abs ((_x select 2) - (_p select 2)) * 2 + abs _dx + abs _dy;
                if (abs ((_x select 2) - (_p select 2)) < 1.6 && {_d < _bd}) then {_bd = _d; _best = _x select 3};
            } forEach (_cells getOrDefault [[floor (_p select 0) + _dx, floor (_p select 1) + _dy], []]);
        };
    };
    _best
};

// Walking distance from a spot to every spot within reach (Dijkstra, capped).
private _fnc_reach = {
    params ["_area", "_start", "_max"];
    private _edges = _area get "edges";
    private _blocked = _area get "blocked";
    private _objBlock = _area getOrDefault ["objBlock", createHashMap];
    private _dist = createHashMapFromArray [[_start, 0]];
    private _open = [[0, _start]];
    private _iter = 0;
    while {_open isNotEqualTo [] && {_iter < 400}} do {
        _iter = _iter + 1;
        _open sort true;
        (_open deleteAt 0) params ["_d", "_n"];
        if (_d > (_dist getOrDefault [_n, 1e9])) then {continue};
        {
            _x params ["_m", "_cost", "_type"];
            private _nd = _d + _cost;
            if (_type in [EDGE_WALK, EDGE_DOOR] && {_nd <= _max} && {_nd < (_dist getOrDefault [_m, 1e9])}
                && {!([_n, _m] in _blocked)} && {!([_n, _m] in _objBlock)}
            ) then {
                _dist set [_m, _nd];
                _open pushBack [_nd, _m];
            };
        } forEach (_edges select _n);
    };
    _dist
};

// ---------- Territory ----------
// terr: [side, spot] -> [+1 own / -1 enemy, time]
if (_now >= (missionNamespace getVariable [QGVAR(nextTerr), 0])) then {
    GVAR(nextTerr) = _now + 2;
    {
        private _unit = _x;
        if (!alive _unit || {!(_unit isKindOf "CAManBase")} || {!isNull objectParent _unit}) then {continue};
        private _p = getPosASL _unit;
        private _area = [[_p]] call FUNC(findArea);
        if (count _area == 0) then {continue};
        private _terr = _area getOrDefault ["terr", createHashMap];
        _area set ["terr", _terr];
        private _s = [_area, _p] call _fnc_spotAt;
        if (_s >= 0) then {_terr set [[side group _unit, _s], [1, _now]]};
    } forEach (allUnits select {local _x || {isPlayer _x}});
    // Where each side knows enemies are.
    {
        private _st = _x getVariable QGVAR(state);
        if (isNil "_st" || {!alive leader _x}) then {continue};
        private _side = side _x;
        {
            private _p = getPosASL _x;
            private _area = [[_p]] call FUNC(findArea);
            if (count _area > 0) then {
                private _terr = _area getOrDefault ["terr", createHashMap];
                _area set ["terr", _terr];
                private _s = [_area, _p] call _fnc_spotAt;
                if (_s >= 0) then {_terr set [[_side, _s], [-1, _now]]};
            };
        } forEach (((leader _x) targets [true, GVAR(reachRange)]) select {alive _x});
    } forEach (GVAR(groups) select {!isNull _x && {local _x}});
    // Old marks fade.
    {
        private _terr = _y getOrDefault ["terr", createHashMap];
        {if (_now - (_y select 1) > 120) then {_terr deleteAt _x}} forEach +_terr;
    } forEach GVAR(areas);
};

// ---------- Teams already out ----------
{[_x] call FUNC(teamTick)} forEach +GVAR(teams);

// ---------- New teams (each side every 2 s) ----------
if (_now < (missionNamespace getVariable [QGVAR(nextBrain), 0])) exitWith {};
GVAR(nextBrain) = _now + 2;

// Idle walked men, by side: walked automatically, standing by (not under a Zeus order,
// not reacting), inside a walk network, not in a team or breaching squad.
private _free = createHashMap; // side -> [[unit, area, spot, group]]
private _knowers = createHashMap; // side -> groups that know enemies
{
    private _group = _x;
    private _st = _group getVariable QGVAR(state);
    if (isNil "_st" || {!local _group} || {!alive leader _group}) then {continue};
    if (!isNil {_group getVariable QGVAR(team)}) then {continue};
    private _side = side _group;
    if ((units _group) findIf {isPlayer _x} != -1) then {continue};
    private _k = _knowers getOrDefault [_side, []];
    _k pushBack _group;
    _knowers set [_side, _k];
    if !(_st getOrDefault ["auto", false]) then {continue};
    if ((_st get "task") != "HOLD" || {_st getOrDefault ["stayPut", false]}) then {continue};
    if (_group getVariable [QGVAR(breachSquad), false]) then {continue};
    if (!isNil {_group getVariable QGVAR(intentParent)} || {!isNil {_group getVariable QGVAR(parent)}}) then {continue};
    {
        if (alive _x && {!isPlayer _x} && {isNull objectParent _x} && {local _x}) then {
            private _p = getPosASL _x;
            private _area = [[_p]] call FUNC(findArea);
            if (count _area > 0) then {
                private _s = [_area, _p] call _fnc_spotAt;
                if (_s >= 0) then {
                    private _l = _free getOrDefault [_side, []];
                    _l pushBack [_x, _area, _s, _group];
                    _free set [_side, _l];
                };
            };
        };
    } forEach units _group;
} forEach (GVAR(groups) select {!isNull _x});
// Teams know too.
{
    private _k = _knowers getOrDefault [side _x, []];
    _k pushBack _x;
    _knowers set [side _x, _k];
} forEach GVAR(teams);

{
    private _side = _x;
    private _groups = _y;
    private _freeMen = _free getOrDefault [_side, []];
    // Contacts: known enemies inside (or by) a walk network, bunched 15 m together.
    private _contacts = []; // [P, [enemies], knowsAbout, knower group]
    {
        private _g = _x;
        {
            private _e = _x;
            private _P = getPosASL _e;
            if (count ([[_P]] call FUNC(findArea)) == 0 && {count ([[getPosASL leader _g]] call FUNC(findArea)) == 0}) then {continue};
            private _ka = (leader _g) knowsAbout _e;
            private _i = _contacts findIf {((_x select 0) distance _P) < 15};
            if (_i < 0) then {
                _contacts pushBack [_P, [_e], _ka, _g];
            } else {
                private _c = _contacts select _i;
                (_c select 1) pushBackUnique _e;
                if (_ka > (_c select 2)) then {_c set [2, _ka]; _c set [3, _g]};
            };
        } forEach (((leader _g) targets [true, GVAR(reachRange)]) select {alive _x && {(leader _g knowsAbout _x) > 0.1}});
    } forEach _groups;
    if (_contacts isEqualTo []) then {continue};

    private _sideTeams = GVAR(teams) select {side _x == _side};
    private _made = 0;
    {
        _x params ["_P", "_ens", "_ka", "_kg"];
        if (_made >= 2 || {_freeMen isEqualTo []}) then {continue};
        // Teams already on this contact.
        private _on = _sideTeams select {
            private _t = _x getVariable QGVAR(team);
            ((_t get "enemy") in _ens) || {((_t get "P") distance _P) < 15}
        };
        private _assault = _on select {((_x getVariable QGVAR(team)) get "job") == "ASSAULT"};
        private _over = _on select {((_x getVariable QGVAR(team)) get "job") == "OVERWATCH"};
        private _wantAssault = ceil ((count _ens) / 3) min GVAR(assaultTeams) max 1;

        // Make a team around the free man nearest to a point, of free men close by walking.
        private _fnc_make = {
            params ["_job", "_near", "_buddy", ["_maxDist", 1e9]];
            private _cands = _freeMen apply {[(_x select 0) distance _near, _x]};
            _cands sort true;
            if (_cands isEqualTo [] || {((_cands select 0) select 0) > _maxDist}) exitWith {grpNull};
            private _seed = (_cands select 0) select 1;
            _seed params ["_su", "_sArea", "_sSpot"];
            private _reach = [_sArea, _sSpot, GVAR(teamRadius)] call _fnc_reach;
            private _mates = (_freeMen select {(_x select 1) isEqualTo _sArea && {(_x select 2) in _reach} && {(_x select 0) != _su}}) apply {[_reach get (_x select 2), _x]};
            _mates sort true;
            private _men = [_seed] + ((_mates select [0, GVAR(teamSize) - 1]) apply {_x select 1});
            _freeMen = _freeMen - _men;
            private _team = [_side, _job, _men, _ens select 0, _P, _buddy, _kg] call FUNC(teamMake);
            _made = _made + 1;
            _team
        };

        // Assault first, then its overwatch, then hold teams with the rest close by.
        if (count _assault < _wantAssault) then {
            private _t = ["ASSAULT", _P, grpNull] call _fnc_make;
            if (!isNull _t) then {_assault pushBack _t; _sideTeams pushBack _t};
        };
        if (GVAR(overwatchTeams) && {_made < 2}) then {
            {
                private _a = _x;
                if (_over findIf {((_x getVariable QGVAR(team)) get "buddy") isEqualTo _a} == -1 && {_freeMen isNotEqualTo []}) then {
                    private _t = ["OVERWATCH", getPosASL leader _a, _a, 40] call _fnc_make;
                    if (!isNull _t) then {_over pushBack _t; _sideTeams pushBack _t};
                };
            } forEach _assault;
        };
        if (_made < 2) then {
            private _t = ["HOLD", _P, grpNull, GVAR(holdRange)] call _fnc_make;
            if (!isNull _t) then {_sideTeams pushBack _t};
        };
    } forEach _contacts;
} forEach _knowers;
