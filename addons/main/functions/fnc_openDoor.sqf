#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Opens a building door. Locked doors (as set by Zeus or the mission) stay shut.
 * Works with modded doors (OPTRE etc.): every animation or animation source of the
 * object named after that door number is opened, and if there is none, the door's
 * own "Open" action is run.
 *
 * Arguments:
 * 0: Building <OBJECT>
 * 1: Door number <NUMBER>
 *
 * Return Value:
 * Door can be passed <BOOL>
 */
params ["_bld", "_n"];

if (isNull _bld) exitWith {true};
if (GVAR(debug)) then {diag_log format ["[TrueNavMesh] %1 Opening door %2 of %3 at %4", CBA_missionTime toFixed 1, _n, typeOf _bld, (getPosASL _bld) apply {round _x}]};
if ((_bld getVariable [format ["bis_disabled_Door_%1", _n], 0]) == 1) exitWith {false};
if (!GVAR(openDoors)) exitWith {false};

// Door number in a name like "Door_2_rot", "door2_slide", "dvere_1" ("" if none)
private _fnc_doorNum = {
    params ["_name"];
    private _s = toLowerANSI _name;
    private _at = _s find "door";
    if (_at < 0) then {_at = _s find "dvere"};
    if (_at < 0) exitWith {-1};
    private _digits = "";
    private _stop = false;
    {
        if (!_stop) then {
            if (_x >= 48 && {_x <= 57}) then {_digits = _digits + toString [_x]} else {
                if (_digits != "") then {_stop = true};
            };
        };
    } forEach toArray (_s select [_at]);
    [-1, parseNumber _digits] select (_digits != "")
};

private _opened = false;
private _cfg = configOf _bld;
private _fnc_numbered = {
{
    if (([configName _x] call _fnc_doorNum) == _n) then {
        _bld animateSource [configName _x, 1];
        _opened = true;
    };
} forEach configProperties [_cfg >> "AnimationSources", "isClass _x"];
{
    if (([_x] call _fnc_doorNum) == _n) then {
        _bld animate [_x, 1];
        _opened = true;
    };
} forEach animationNames _bld;

};
private _fnc_actions = {
if (!_opened) then {
    // A door prop with its own "Open" action (config): use it the way a player would.
    // Animating its parts directly can leave scripted doors stuck half open.
    {
        private _statement = getText (_x >> "statement");
        private _label = toLowerANSI (getText (_x >> "displayName") + " " + configName _x);
        private _num = [_statement] call _fnc_doorNum;
        if (!_opened && {_label find "open" >= 0} && {_num == _n || {_num < 0}}) then {
            // Config statements use "this" for the object.
            _bld call compile (_statement regexReplace ["\bthis\b", "_this"]);
            _opened = true;
        };
    } forEach configProperties [_cfg >> "UserActions", "isClass _x"];
};

if (!_opened) then {
    // Doors whose open action is added by a script (addAction), as some modded doors do:
    // run that action as if the nearest smart unit used it.
    private _user = (_bld nearEntities [["CAManBase"], 6]) param [0, objNull];
    {
        if (!_opened) then {
            private _p = _bld actionParams _x;
            if (_p isNotEqualTo []) then {
                _p params ["_title", "_script", ["_arguments", []]];
                private _t = toLowerANSI _title;
                if (_t find "open" >= 0 && {_t find "close" < 0}) then {
                    if (_script isEqualType "") then {_script = compile _script};
                    [_bld, _user, _x, _arguments] call _script;
                    _opened = true;
                };
            };
        };
    } forEach (actionIDs _bld);
};
};
// A door prop (a separate door object, like OPTRE's): its own Open action first, the way a
// player opens it, since animating its parts directly can leave it stuck half open.
// Building doors: their numbered door animations first.
if ([_bld] call FUNC(isDoorObject)) then {
    call _fnc_actions;
    if (!_opened) then {call _fnc_numbered};
} else {
    call _fnc_numbered;
    if (!_opened) then {call _fnc_actions};
};
if (!_opened) then {
    // Last resort, no action to use: open any door animation.
    {
        private _a = toLowerANSI configName _x;
        if (_a find "door" >= 0 || {_a find "hatch" >= 0} || {_a find "gate" >= 0}) then {_bld animateSource [configName _x, 1]; _opened = true};
    } forEach configProperties [_cfg >> "AnimationSources", "isClass _x"];
    {
        private _a = toLowerANSI _x;
        if (_a find "door" >= 0 || {_a find "hatch" >= 0}) then {_bld animate [_x, 1]; _opened = true};
    } forEach animationNames _bld;
};

// What can be seen from where changes once it's open.
if (_opened) then {
    [{
        {_y set ["losCache", createHashMap]} forEach GVAR(areas);
        ["sight", "a door opened: view checks start afresh"] call FUNC(debugLog);
    }, [], 2] call CBA_fnc_waitAndExecute;
};

// Nothing on it could be opened (a sealed prop door): treat it as locked.
_opened
