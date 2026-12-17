#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * If everything a line hit is one building's door, returns that door.
 * Doors are found by their selection names (door_1, Door_2_rot, ...).
 *
 * Arguments:
 * 0: Hits from rayHits <ARRAY>
 *
 * Return Value:
 * [building, door number], or [] if anything else is in the way <ARRAY>
 */
params ["_hits"];

private _door = [];
private _ok = _hits isNotEqualTo [];
{
    if (_ok) then {
        _x params ["", "", "_obj", "_parent", ["_selections", []]];
        private _bld = [_parent, _obj] select (isNull _parent);
        private _num = -1;
        {
            private _s = toLowerANSI _x;
            if (_num < 0 && {_s find "door" == 0}) then {
                private _digits = "";
                private _stop = false;
                {
                    if (!_stop) then {
                        if (_x >= 48 && {_x <= 57}) then {
                            _digits = _digits + toString [_x];
                        } else {
                            if (_digits != "") then {_stop = true};
                        };
                    };
                } forEach toArray _s;
                if (_digits != "") then {_num = parseNumber _digits};
            };
        } forEach _selections;

        // Modded doors often have no "door" part names: a small object that has door
        // animations or an "open" action is taken to be a door itself.
        if (_num < 1 && {!isNull _bld} && {[_bld] call FUNC(isDoorObject)}) then {_num = 1};
        if (isNull _bld || {_num < 1}) then {
            _ok = false;
        } else {
            if (_door isEqualTo []) then {
                _door = [_bld, _num];
            } else {
                if (_door select 0 != _bld) then {_ok = false};
            };
        };
    };
} forEach _hits;

[[], _door] select _ok
