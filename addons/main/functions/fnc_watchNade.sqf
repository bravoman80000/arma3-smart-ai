#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Debug log: a hand grenade in the air, and who's close when it goes off.
 *
 * Arguments:
 * 0: Thrower <OBJECT>
 * 1: Magazine <STRING>
 * 2: The grenade <OBJECT>
 */
params ["_unit", "_mag", "_projectile"];

if (!GVAR(debug) || {!local _unit} || {isNull _projectile} || {isNil QGVAR(nadeMags)} || {!((toLowerANSI _mag) in GVAR(nadeMags))}) exitWith {};
if (isNil {_unit getVariable QGVAR(state)}) then {["nade", ["%1 (%2) threw a %3: not walked by TrueNavMesh", _unit, groupId group _unit, _mag]] call FUNC(debugLog)};
GVAR(flying) = GVAR(flying) select {!isNull (_x select 0)};
// (Where ours was meant to land, to see how far off it goes off.)
(_unit getVariable [QGVAR(lastThrow), [[], -1e9]]) params ["_spot", "_at"];
if (CBA_missionTime - _at > 5) then {_spot = []};
GVAR(flying) pushBack [_projectile, _unit, side group _unit, _mag, _spot];
_projectile addEventHandler ["Explode", {
    params ["_projectile", "_pos"];
    private _i = GVAR(flying) findIf {(_x select 0) isEqualTo _projectile};
    if (_i == -1) exitWith {};
    (GVAR(flying) deleteAt _i) params ["", "_who", "_side", "_mag", "_spot"];
    private _friends = 0;
    private _enemies = 0;
    {
        private _d = (aimPos _x) distance _pos;
        if (alive _x && {_d < 20}) then {
            private _open = ([_pos vectorAdd [0, 0, 0.3], aimPos _x] call FUNC(rayHits)) isEqualTo [];
            _x setVariable [QGVAR(blast), [CBA_missionTime, str _who, _side, _mag, _d, _open, _x == _who]];
            if (_open && {_d < 12}) then {
                if ((_side getFriend side group _x) >= 0.6) then {_friends = _friends + 1} else {_enemies = _enemies + 1};
            };
        };
    } forEach ((ASLToAGL _pos) nearEntities ["CAManBase", 20]);
    ["nade", ["%1 of %2 (%3) went off at %4: within 12 m and in the open %5 friendly, %6 enemy%7", _mag, _who, _side, _pos apply {round _x}, _friends, _enemies,
        if (_spot isEqualTo []) then {""} else {format [", %1 m from where it was aimed", (_pos distance _spot) toFixed 1]}]] call FUNC(debugLog);
}];
