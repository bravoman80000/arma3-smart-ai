#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus: every faction with men that can be placed (in Zeus or the editor: some mods,
 * like Webknight's, only mark their men for one of the two), and its infantry groups.
 * Worked out once, then kept.
 *
 * Return Value:
 * [[side number, faction class, label, [men classes], [[group name, [classes]], ...]], ...] <ARRAY>
 */
if (!isNil QGVAR(factionCache)) exitWith {GVAR(factionCache)};

private _men = createHashMap; // faction -> classes
{
    private _c = configName _x;
    if (_c isKindOf "CAManBase" && {getNumber (_x >> "side") in [0, 1, 2, 3]}) then {
        private _f = getText (_x >> "faction");
        if (_f != "") then {(_men getOrDefault [_f, [], true]) pushBack _c};
    };
} forEach ("getNumber (_x >> 'scope') == 2 || {getNumber (_x >> 'scopeCurator') == 2}" configClasses (configFile >> "CfgVehicles"));
// Each faction's men by name, for picking them one by one
{
    _men set [_x, [_y apply {[getText (configFile >> "CfgVehicles" >> _x >> "displayName"), _x]}, [], {toLower (_x select 0)}] call BIS_fnc_sortBy apply {_x select 1}];
} forEach _men;

// Infantry groups, by the folder named after the faction under each side
private _groups = createHashMap;
{
    {
        private _f = configName _x;
        {
            {
                private _list = ("true" configClasses _x) apply {getText (_x >> "vehicle")};
                if (_list isNotEqualTo [] && {_list findIf {!(_x isKindOf "CAManBase")} == -1}) then {
                    private _name = getText (_x >> "name");
                    if (_name == "") then {_name = configName _x};
                    (_groups getOrDefault [_f, [], true]) pushBack [format ["%1 (%2)", _name, count _list], _list];
                };
            } forEach ("true" configClasses _x);
        } forEach ("true" configClasses _x);
    } forEach ("true" configClasses _x);
} forEach ("true" configClasses (configFile >> "CfgGroups"));

private _sides = ["OPFOR", "BLUFOR", "Independent", "Civilian"];
private _out = [];
{
    private _cfg = configFile >> "CfgFactionClasses" >> _x;
    private _sideNum = getNumber (configFile >> "CfgVehicles" >> (_y select 0) >> "side");
    private _name = [getText (_cfg >> "displayName"), _x] select (getText (_cfg >> "displayName") == "");
    _out pushBack [_sideNum, _x, format ["%1: %2 (%3 men)", _sides select _sideNum, _name, count _y], _y, _groups getOrDefault [_x, []]];
} forEach _men;
_out = [_out, [], {format ["%1 %2", _x select 0, _x select 2]}] call BIS_fnc_sortBy;
GVAR(factionCache) = _out;
_out
