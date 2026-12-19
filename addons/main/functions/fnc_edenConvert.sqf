#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden: swaps TrueNavMesh's modules for plain Game Logics and init lines (so players can
 * join without the mod: only the server/host needs it), or back again for editing.
 *
 * A mission lists the mods of every object placed in it, so a Walk Network, Door or
 * Breachable module makes every joining player need TrueNavMesh. Plain Game Logics and
 * init lines don't: players without the mod just set a few variables nobody reads.
 *
 * Arguments:
 * 0: To plain logics (true) or back to modules (false) <BOOL>
 */
params [["_toPlain", true, [true]]];
if (!is3DEN) exitWith {};

private _all = (all3DENEntities select 3) + (all3DENEntities select 0);
private _fnc_init = {(_this get3DENAttribute "init") param [0, ""]};
private _n = 0;

collect3DENHistory {
    if (_toPlain) then {
        // Walk Networks -> Game Logics carrying the baked data
        {
            private _m = _x;
            private _pos = (_m get3DENAttribute "position") select 0;
            private _rot = (_m get3DENAttribute "rotation") select 0;
            private _line = format [
                "this setVariable ['%1', %2]; this setVariable ['%3', %4]; this setVariable ['%5', %6]; this setVariable ['%7', %8]; this setVariable ['%9', %10];",
                QGVAR(navData), str ((_m get3DENAttribute QGVAR(navData)) param [0, ""]),
                QGVAR(radius), [_m] call FUNC(logicRadius),
                QGVAR(up), (_m get3DENAttribute QGVAR(up)) param [0, 25],
                QGVAR(down), (_m get3DENAttribute QGVAR(down)) param [0, 15],
                QGVAR(spotSize), (_m get3DENAttribute QGVAR(spotSize)) param [0, 0]
            ];
            private _l = create3DENEntity ["Logic", "Logic", _pos, true];
            _l set3DENAttribute ["position", _pos];
            _l set3DENAttribute ["rotation", _rot];
            _l set3DENAttribute ["init", _line];
            _l set3DENAttribute ["name", ""];
            delete3DENEntities [_m];
            _n = _n + 1;
        } forEach (_all select {typeOf _x == QGVAR(navData)});

        // Door modules -> one Game Logic listing the door classes
        private _doors = _all select {typeOf _x == QGVAR(doorModule)};
        if (_doors isNotEqualTo []) then {
            private _classes = [];
            {
                {_classes pushBackUnique typeOf _x} forEach ((get3DENConnections _x) apply {_x select 1} select {_x isEqualType objNull});
            } forEach _doors;
            private _l = create3DENEntity ["Logic", "Logic", (_doors select 0) get3DENAttribute "position" select 0, true];
            _l set3DENAttribute ["init", format ["%1 = (missionNamespace getVariable ['%1', []]) + %2;", QGVAR(presetDoors), str _classes]];
            delete3DENEntities _doors;
            _n = _n + count _doors;
        };

        // Breachable modules -> a line in each synced prop's init
        {
            {
                private _o = _x;
                if (_o isEqualType objNull) then {
                    private _init = _o call _fnc_init;
                    private _add = format ["this setVariable ['%1', true];", QGVAR(breachable)];
                    if (_init find _add < 0) then {_o set3DENAttribute ["init", (_init + " " + _add) trim [" ", 0]]};
                };
            } forEach ((get3DENConnections _x) apply {_x select 1});
            delete3DENEntities [_x];
            _n = _n + 1;
        } forEach (_all select {typeOf _x == QGVAR(breachable)});
    } else {
        // Game Logics carrying baked data -> Walk Network modules
        {
            private _l = _x;
            private _init = _l call _fnc_init;
            if (_init find QGVAR(navData) >= 0) then {
                // Read the values the init line would set
                private _vars = createHashMap;
                {
                    private _v = _init regexFind [format ["'%1', ([^;]+)\]", _x]];
                    if (_v isNotEqualTo []) then {_vars set [_x, parseSimpleArray ("[" + (((_v select 0) select 1) select 0) + "]") select 0]};
                } forEach [QGVAR(navData), QGVAR(radius), QGVAR(up), QGVAR(down), QGVAR(spotSize)];
                private _pos = (_l get3DENAttribute "position") select 0;
                private _rot = (_l get3DENAttribute "rotation") select 0;
                private _m = create3DENEntity ["Logic", QGVAR(navData), _pos, true];
                _m set3DENAttribute ["position", _pos];
                _m set3DENAttribute ["rotation", _rot];
                {
                    if (_x == QGVAR(radius)) then {_m set3DENAttribute ["size3", [_y, _y, -1]]} else {_m set3DENAttribute [_x, _y]};
                } forEach _vars;
                delete3DENEntities [_l];
                _n = _n + 1;
            };
            if (_init find QGVAR(presetDoors) >= 0) then {
                private _v = _init regexFind ["\+ (\[.*\]);"];
                private _classes = if (_v isNotEqualTo []) then {parseSimpleArray (((_v select 0) select 1) select 0)} else {[]};
                private _pos = (_l get3DENAttribute "position") select 0;
                {
                    private _cls = _x;
                    private _m = create3DENEntity ["Logic", QGVAR(doorModule), _pos, true];
                    private _door = (_all select {typeOf _x == _cls}) param [0, objNull];
                    if (!isNull _door) then {add3DENConnection ["Sync", [_m], _door]};
                } forEach _classes;
                delete3DENEntities [_l];
                _n = _n + 1;
            };
        } forEach (_all select {typeOf _x == "Logic"});

        // Breachable init lines -> one Breachable module synced to those props
        private _line = format ["this setVariable ['%1', true];", QGVAR(breachable)];
        private _props = _all select {(_x call _fnc_init) find _line >= 0};
        if (_props isNotEqualTo []) then {
            private _m = create3DENEntity ["Logic", QGVAR(breachable), (_props select 0) get3DENAttribute "position" select 0, true];
            {
                private _init = _x call _fnc_init;
                private _i = _init find _line;
                _x set3DENAttribute ["init", ((_init select [0, _i]) + (_init select [_i + count _line])) trim [" ", 0]];
                add3DENConnection ["Sync", [_m], _x];
            } forEach _props;
            _n = _n + 1;
        };
    };
};

[format ["%1 %2 TrueNavMesh item(s). %3", ["Converted back", "Converted"] select _toPlain, _n,
    ["Rebake and edit as usual. Convert again before saving if players without the mod should be able to join.",
     "Players can now join without TrueNavMesh (the host/server still needs it). Save the mission. To edit or rebake, convert back first."] select _toPlain
]] call FUNC(feedback);
