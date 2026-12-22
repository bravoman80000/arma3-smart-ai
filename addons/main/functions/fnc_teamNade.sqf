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

if (!GVAR(grenades)) exitWith {false};
private _leader = leader _team;
if !([_leader] call FUNC(nadeFree)) exitWith {false};
private _side = side _team;
if (_see && {({alive _x && {(_side getFriend side group _x) < 0.6} && {(_leader knowsAbout _x) >= 1}} count ((ASLToAGL _P) nearEntities ["CAManBase", 6])) < 2}) exitWith {false};
// The men closest to him first.
private _men = ((units _team) select {
    alive _x && {local _x} && {!isPlayer _x} && {!isNil {_x getVariable QGVAR(state)}} && {((getPosASL _x) distance _P) > 10} && {((getPosASL _x) distance _P) < 32}
}) apply {[(getPosASL _x) distance _P, _x]};
_men sort true;
private _thrown = false;
{
    if (!_thrown) then {
        _x params ["", "_m"];
        private _u = _m getVariable QGVAR(state);
        if ((_u getOrDefault ["mode", ""]) in ["STAND", "MOVE"] && {!(_u getOrDefault ["planning", false])}) then {
            _thrown = [_m, _u, [_P], ["enemy out of sight", "enemies bunched up"] select _see] call FUNC(throwAt);
        };
    };
} forEach (_men select [0, 2]);
_thrown
