#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * An assault team throws a grenade at the enemy ahead: one who's just gone out of sight, or
 * two or more close together. Only the team in front does this; teams covering or holding
 * behind others never throw. The throw itself is checked by throwAt.
 *
 * Arguments:
 * 0: Team <GROUP>
 * 1: Where the enemy is, or was last seen or heard ASL <ARRAY>
 * 2: In sight now <BOOL>
 *
 * Return Value:
 * Throwing <BOOL>
 */
params ["_team", "_P", "_see"];

if (!GVAR(grenades) || {isNil QGVAR(nadeMags)}) exitWith {false};
private _leader = leader _team;
private _t = _team getVariable [QGVAR(team), createHashMap];
private _now = CBA_missionTime;
if (_now < (_t getOrDefault ["nadeLater", -1])) exitWith {false};
private _may = [_leader] call FUNC(nadeFree);
if (_may == 0) exitWith {false};
private _side = side _team;
if (_see && {({alive _x && {(_side getFriend side group _x) < 0.6} && {(_leader knowsAbout _x) >= 1}} count ((ASLToAGL _P) nearEntities ["CAManBase", 6])) < 2}) exitWith {false};
private _fnc_not = {
    params ["_why"];
    if (_now >= (_t getOrDefault ["nextNoNade", 0])) then {
        _t set ["nextNoNade", _now + 15];
        ["nade", ["%1 throws nothing: %2", groupId _team, _why]] call FUNC(debugLog);
    };
    false
};
// The men closest to him first, those who have one.
private _with = (units _team) select {
    alive _x && {local _x} && {!isPlayer _x} && {!isNil {_x getVariable QGVAR(state)}}
        && {(((_x getVariable [QGVAR(nadesHeld), []]) + magazines _x) findIf {
            (toLowerANSI _x) in GVAR(nadeMags) && {_may == 2 || {(GVAR(nadeMags) get toLowerANSI _x) select 0}}
        }) != -1}
};
if (_with isEqualTo []) exitWith {[["nobody has a flashbang, and it's too soon for a frag", "nobody has a grenade"] select (_may == 2)] call _fnc_not};
private _men = (_with select {((getPosASL _x) distance _P) > 6 && {((getPosASL _x) distance _P) < 32}}) apply {[(getPosASL _x) distance _P, _x]};
if (_men isEqualTo []) exitWith {[format ["he's %1 m away (6 to 32 m it has to be)", round (_leader distance (ASLToAGL _P))]] call _fnc_not};
_men sort true;
// Where to: right at him, else the floor close to him that's open to him (round the corner he
// went behind, say).
private _spots = [_P];
private _area = [_leader] call FUNC(areaOf);
private _close = [];
private _cells = _area getOrDefault ["cells", createHashMap];
private _floor = [];
for "_dx" from -5 to 5 step 2 do {
    for "_dy" from -5 to 5 step 2 do {
        {
            private _d = _x distance _P;
            if (_d < 6 && {_d > 0.8} && {abs ((_x select 2) - (_P select 2)) < 1.5}) then {_close pushBack [_d, _floor pushBack _x]};
        } forEach ((_cells getOrDefault [[floor (_P select 0) + _dx, floor (_P select 1) + _dy], []]) apply {_x select [0, 3]});
    };
};
_close sort true;
{
    private _q = _floor select (_x select 1);
    if (count _spots < 5 && {([_q vectorAdd [0, 0, 0.5], _P vectorAdd [0, 0, 1], 1] call FUNC(rayHits)) isEqualTo []}) then {_spots pushBack _q};
} forEach (_close select [0, 10]);

private _thrown = false;
private _blocker = grpNull;
{
    if (!_thrown) then {
        _x params ["", "_m"];
        private _u = _m getVariable QGVAR(state);
        if ((_u getOrDefault ["mode", ""]) in ["STAND", "MOVE"] && {!(_u getOrDefault ["planning", false])}) then {
            _thrown = [_m, _u, _spots, ["enemy out of sight", "enemies bunched up"] select _see, [], _may == 2] call FUNC(throwAt);
            if (!_thrown && {isNull _blocker}) then {_blocker = (_u getOrDefault ["noThrow", []]) param [1, grpNull]};
        };
    };
} forEach (_men select [0, 2]);
if (_thrown) exitWith {_t set ["nadeWait", -1]; true};

// Only another team of ours in the way: it's asked to fall back, and this one waits for it a
// few seconds and tries again each second.
if (isNull _blocker) exitWith {_t set ["nadeWait", -1]; false};
private _wait = _t getOrDefault ["nadeWait", -1];
if (_wait < 0) then {
    if ([_blocker, _P, 14, _team] call FUNC(nadeClear)) then {
        _wait = _now + 8;
        _t set ["nadeWait", _wait];
        _t set ["sent", []];
        private _st = _team getVariable QGVAR(state);
        if (!isNil "_st" && {(_st get "task") != "HOLD"}) then {
            [_team, "HOLD", [], true] call FUNC(order);
            _st set ["stayPut", false];
        };
    };
};
if (_wait > _now) exitWith {true};
// Not to be: on with the attack.
_t set ["nadeWait", -1];
_t set ["nadeLater", _now + 20];
false
