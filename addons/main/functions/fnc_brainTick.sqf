#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Squad brain, where AI groups are local (each team thinks once a second, a quarter of
 * them every quarter second, so there are no spikes). One brain per side:
 *  - Territory: every walk-network spot remembers which side stood on it last, and where
 *    each side last knew of enemies (fades after 2 min).
 *  - Teams, from the start: every walked group becomes a team as soon as it's taken over.
 *    Squads up to the largest team size stay whole; bigger ones are split into teams
 *    that stay linked. Men on their own team up with others close by walking distance on
 *    the walk network (not straight-line distance: two men on either side of a wall are
 *    far apart). Teams that lose men take in lone men or join up. A team is a real group,
 *    so it moves in the spread formation (wedge in the open, file in corridors).
 *  - Jobs, handed out as contacts come and go: about 40% of the teams near a contact
 *    ASSAULT (move on the enemy), 30% OVERWATCH (follow an assault team about a room
 *    behind, covering), the rest HOLD (spots in their own ground watching his way in).
 *    Shares are settings. With no job a team stands by and now and then takes a hold
 *    position by a doorway nearby (one team at a time per side).
 */
if (!GVAR(squadBrain) || {count GVAR(areas) == 0}) exitWith {
    {[_x, "squad brain off", true] call FUNC(teamDisband)} forEach +GVAR(teams);
};

private _now = CBA_missionTime;
GVAR(brainSlice) = (GVAR(brainSlice) + 1) % 4;
GVAR(teams) = GVAR(teams) select {!isNull _x && {!isNil {_x getVariable QGVAR(team)}}};

private _fnc_spotAt = {_this call FUNC(spotAt)};
private _fnc_reach = {_this call FUNC(meshReach)};

// ---------- Territory ----------
// terr: [side, spot] -> [+1 own / -1 enemy, time]
if (GVAR(brainSlice) == 1 && {_now >= (missionNamespace getVariable [QGVAR(nextTerr), 0])}) then {
    GVAR(nextTerr) = _now + 1.9;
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
        private _g = _x;
        {
            private _p = [leader _g, _x] call FUNC(knownPos);
            private _area = if (_p isEqualTo []) then {createHashMap} else {[[_p]] call FUNC(findArea)};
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

// ---------- Teams' own second ----------
{if (_forEachIndex % 4 == GVAR(brainSlice)) then {[_x] call FUNC(teamTick)}} forEach +GVAR(teams);

if (GVAR(brainSlice) != 3 || {_now < (missionNamespace getVariable [QGVAR(nextBrain), 0])}) exitWith {};
GVAR(nextBrain) = _now + 1.9;

// A team close by walking distance with room for more men (same side, standing by or
// holding), or grpNull.
private _fnc_roomNear = {
    params ["_side", "_area", "_spot", "_not", "_need"];
    private _reach = [_area, _spot, GVAR(teamRadius)] call _fnc_reach;
    private _best = grpNull;
    private _bd = 1e9;
    {
        private _t = _x getVariable QGVAR(team);
        if (_x != _not && {side _x == _side} && {local _x} && {(_t get "job") in ["IDLE", "HOLD"]}
            && {({alive _x} count units _x) + _need <= GVAR(teamSize)}
        ) then {
            private _lp = getPosASL leader _x;
            if (count ([[_lp]] call FUNC(findArea)) > 0) then {
                private _s = [_area, _lp] call _fnc_spotAt;
                private _d = _reach getOrDefault [_s, 1e9];
                if (_d < _bd) then {_bd = _d; _best = _x};
            };
        };
    } forEach GVAR(teams);
    _best
};

// ---------- Teaming up ----------
// Walked groups not in a team yet: standing by under TrueNavMesh (not under a Zeus order,
// not walking to a waypoint), not breaching squads or men sent off by their group.
private _singles = [];
private _budget = 8;
{
    private _group = _x;
    if (_budget <= 0) exitWith {};
    private _st = _group getVariable QGVAR(state);
    if (isNil "_st" || {!local _group} || {!alive leader _group} || {!isNil {_group getVariable QGVAR(team)}}) then {continue};
    if !(_st getOrDefault ["auto", false]) then {continue};
    if ((_st get "task") != "HOLD" || {_st getOrDefault ["stayPut", false]}) then {continue};
    // (Still has waypoints to walk: teamed up once it has done them.)
    if ((currentWaypoint _group) < (count waypoints _group) && {count waypoints _group > 1}) then {continue};
    if ((units _group) findIf {[_x] call FUNC(handsOff)} != -1 || {_group getVariable [QGVAR(breachSquad), false]}) then {continue};
    if (!isNil {_group getVariable QGVAR(intentParent)} || {!isNil {_group getVariable QGVAR(parent)}}) then {continue};
    private _men = (units _group) select {alive _x && {isNull objectParent _x}};
    if (_men isEqualTo []) then {continue};
    private _lp = getPosASL leader _group;
    private _area = [[_lp]] call FUNC(findArea);
    if (count _area == 0 || {!([_lp] call FUNC(onMesh))}) then {continue};
    _budget = _budget - 1;
    if (count _men == 1) then {
        _singles pushBack [_men select 0, _area, [_area, _lp] call _fnc_spotAt, _group];
        continue;
    };
    // A squad: one team, or several linked ones if it's bigger than a team may be.
    [_group, grpNull] call FUNC(teamInit);
    private _rest = _men select [GVAR(teamMax)];
    while {_rest isNotEqualTo []} do {
        private _chunk = _rest select [0, GVAR(teamMax)];
        _rest = _rest select [GVAR(teamMax)];
        [side _group, _chunk, _group] call FUNC(teamMake);
    };
} forEach (GVAR(groups) select {!isNull _x});

// Men on their own: into a team close by with room, else a new team with other lone
// men close by, else a team of one (it takes in others later).
while {_singles isNotEqualTo []} do {
    (_singles deleteAt 0) params ["_unit", "_area", "_spot", "_home"];
    if (_spot < 0) then {continue};
    private _side = side _home;
    private _t = [_side, _area, _spot, grpNull, 1] call _fnc_roomNear;
    if (!isNull _t) then {
        if (isNil {_unit getVariable QGVAR(home)}) then {_unit setVariable [QGVAR(home), [_home, isGroupDeletedWhenEmpty _home]]};
        [_unit] joinSilent _t;
        if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: %2 joins team %3", _now toFixed 1, _unit, groupId _t]};
        continue;
    };
    private _reach = [_area, _spot, GVAR(teamRadius)] call _fnc_reach;
    private _mates = (_singles select {((_x select 1) get "id") isEqualTo (_area get "id") && {side (_x select 3) == _side} && {(_x select 2) in _reach}}) apply {[_reach get (_x select 2), _x]};
    _mates sort true;
    _mates = (_mates select [0, GVAR(teamSize) - 1]) apply {_x select 1};
    {_singles deleteAt (_singles find _x)} forEach _mates;
    if (_mates isEqualTo []) then {
        [_home, grpNull] call FUNC(teamInit);
    } else {
        [_side, [_unit] + (_mates apply {_x select 0}), grpNull] call FUNC(teamMake);
    };
};

// Teams down to one man (losses): he joins a team close by with room.
{
    private _team = _x;
    private _t = _team getVariable QGVAR(team);
    private _men = (units _team) select {alive _x};
    if (count _men == 1 && {(_t get "job") in ["IDLE", "HOLD"]}) then {
        private _unit = _men select 0;
        private _p = getPosASL _unit;
        private _area = [[_p]] call FUNC(findArea);
        if (count _area > 0) then {
            private _other = [side _team, _area, [_area, _p] call _fnc_spotAt, _team, 1] call _fnc_roomNear;
            if (!isNull _other) then {
                [_unit] joinSilent _other;
                [_team, "joined another team"] call FUNC(teamDisband);
                if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain: %2, last of %3, joins team %4", _now toFixed 1, _unit, groupId _team, groupId _other]};
            };
        };
    };
} forEach +GVAR(teams);

// ---------- Jobs ----------
// Contacts per side: enemies its teams and walked groups know about, inside (or by) a
// walk network, bunched 30 m together.
private _bySide = createHashMap;
{
    private _g = _x;
    private _st = _g getVariable QGVAR(state);
    if (isNil "_st" || {!local _g} || {!alive leader _g}) then {continue};
    private _side = side _g;
    private _contacts = _bySide getOrDefault [_side, []];
    _bySide set [_side, _contacts];
    {
        private _e = _x;
        // (Where the group knows of him, not where he really is.)
        private _P = [leader _g, _e] call FUNC(knownPos);
        if (_P isEqualTo []) then {
            if (GVAR(debug) && {_now - (_g getVariable [QGVAR(noIdeaLog), -1e9]) > 30}) then {
                _g setVariable [QGVAR(noIdeaLog), _now];
                ["lastknown", ["%1 knows of %2 but not where: no job for him yet", groupId _g, _e]] call FUNC(debugLog);
            };
            continue;
        };
        if (count ([[_P]] call FUNC(findArea)) == 0 && {count ([[getPosASL leader _g]] call FUNC(findArea)) == 0}) then {continue};
        private _ka = (leader _g) knowsAbout _e;
        private _i = _contacts findIf {((_x select 0) distance _P) < 30};
        if (_i < 0) then {
            _contacts pushBack [_P, [_e], _ka];
        } else {
            private _c = _contacts select _i;
            (_c select 1) pushBackUnique _e;
            _c set [2, (_c select 2) max _ka];
        };
    } forEach (((leader _g) targets [true, GVAR(reachRange)]) select {alive _x && {(leader _g knowsAbout _x) > 0.1}});
} forEach (GVAR(groups) select {!isNull _x});

private _fnc_setJob = {
    params ["_team", "_job", "_contact", ["_buddy", grpNull]];
    private _t = _team getVariable QGVAR(team);
    _contact params ["_P", "_ens", "_ka"];
    private _en = _ens select 0;
    _t set ["job", _job];
    _t set ["enemy", _en];
    _t set ["P", _P];
    _t set ["heardP", []];
    _t set ["noWay", false];
    _t set ["buddy", _buddy];
    _t set ["sent", []];
    _t set ["holdP", []];
    _t set ["aSpot", []];
    _t set ["lastKnown", _now];
    _t set ["searchUntil", -1];
    _t set ["crumbs", [getPosASL leader _team]];
    {_team reveal [_x, _ka max 1]} forEach _ens;
    [_team, _en, _P, false] call FUNC(noteEnemy);
    if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Squad brain %2: team %3 (%4 men) -> %5 for %6 at %7%8", _now toFixed 1, side _team, groupId _team, {alive _x} count units _team, _job, _en, _P apply {round _x}, ["", format [" behind %1", groupId _buddy]] select !isNull _buddy]};
};

{
    private _side = _x;
    private _contacts = _y;
    if (_contacts isEqualTo []) then {continue};
    // Teams of this side near a contact.
    private _near = (GVAR(teams) select {side _x == _side && {local _x}}) select {
        private _lp = getPosASL leader _x;
        _contacts findIf {((_x select 0) distance _lp) < GVAR(holdRange)} != -1
    };
    if (_near isEqualTo []) then {continue};
    private _fnc_job = {(_this getVariable QGVAR(team)) get "job"};
    private _assault = _near select {(_x call _fnc_job) == "ASSAULT"};
    private _over = _near select {(_x call _fnc_job) == "OVERWATCH"};
    private _idle = _near select {(_x call _fnc_job) == "IDLE"};
    private _n = count _near;
    private _wantA = (round (_n * GVAR(assaultShare) / 100)) max 1;
    private _wantO = [0, round (_n * GVAR(overwatchShare) / 100)] select GVAR(overwatchTeams);
    private _fnc_contactOf = {
        params ["_p"];
        private _c = +_contacts;
        _c = _c apply {[(_x select 0) distance _p, _x]};
        _c sort true;
        (_c select 0) select 1
    };
    private _fnc_nearest = {
        params ["_list", "_p"];
        private _l = _list apply {[(leader _x) distance _p, _x]};
        _l sort true;
        (_l select 0) select 1
    };
    // Assault: one for the contact with the fewest, from teams standing by, else a hold team.
    while {count _assault < _wantA} do {
        private _c = +_contacts;
        _c = _c apply {
            private _cP = _x select 0;
            [{(((_x getVariable QGVAR(team)) get "P") distance _cP) < 30} count _assault, _x]
        };
        _c sort true;
        private _contact = (_c select 0) select 1;
        private _pool = [_idle, _near select {(_x call _fnc_job) == "HOLD"}] select (_idle isEqualTo []);
        if (_pool isEqualTo []) exitWith {};
        private _team = [_pool, _contact select 0] call _fnc_nearest;
        _idle = _idle - [_team];
        [_team, "ASSAULT", _contact] call _fnc_setJob;
        _assault pushBack _team;
    };
    // Overwatch: one behind each assault team that has none (a team split off the same
    // squad first, so they work side by side).
    {
        private _a = _x;
        if (count _over >= _wantO || {_idle isEqualTo []}) exitWith {};
        if (_over findIf {((_x getVariable QGVAR(team)) get "buddy") isEqualTo _a} != -1) then {continue};
        // (A squad's teams: the squad's own group and the teams split off it.)
        private _fnc_root = {
            private _s = (_this getVariable QGVAR(team)) getOrDefault ["squad", grpNull];
            [_s, _this] select (isNull _s)
        };
        private _root = _a call _fnc_root;
        private _linked = _idle select {(_x call _fnc_root) isEqualTo _root};
        private _team = [[_idle, _linked] select (_linked isNotEqualTo []), getPosASL leader _a] call _fnc_nearest;
        _idle = _idle - [_team];
        [_team, "OVERWATCH", [getPosASL leader _a] call _fnc_contactOf, _a] call _fnc_setJob;
        _over pushBack _team;
    } forEach _assault;
    // The rest hold.
    {
        [_x, "HOLD", [getPosASL leader _x] call _fnc_contactOf] call _fnc_setJob;
    } forEach _idle;
} forEach _bySide;
