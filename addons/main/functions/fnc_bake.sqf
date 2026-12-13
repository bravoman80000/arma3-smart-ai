#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Editor: Tools > Bake Smart AI walk networks. Scans around every "Walk Network" logic
 * in the mission and stores the light network in the logic, relative to the logic, so
 * it moves and turns with a composition it is part of. Runs in the background.
 * Several logics can cover one big structure: overlapping ones are joined at mission start.
 */
if (!is3DEN) exitWith {};
if (!isNil QGVAR(baking)) exitWith {["Already baking, please wait"] call FUNC(feedback)};

GVAR(baking) = true;
[] spawn {
    private _logics = ((all3DENEntities select 3) + (all3DENEntities select 0)) select {typeOf _x == QGVAR(navData)};
    if (_logics isEqualTo []) exitWith {
        GVAR(baking) = nil;
        ["No Walk Network logic in this mission (Systems > Modules > Smart AI)"] call FUNC(feedback);
    };
    private _total = 0;
    {
        private _logic = _x;
        private _radius = ((_logic get3DENAttribute QGVAR(radius)) select 0) max 5 min 150;
        private _origin = getPosASL _logic;
        private _dir = getDir _logic;
        [format ["Baking %1 of %2 (%3 m)...", _forEachIndex + 1, count _logics, round _radius]] call FUNC(feedback);
        private _up = ((_logic get3DENAttribute QGVAR(up)) select 0) max 2;
        private _down = ((_logic get3DENAttribute QGVAR(down)) select 0) max 2;
        private _area = [_origin, _radius, true, _up, _down] call FUNC(scanArea);
        waitUntil {
            [[_area], -1] call FUNC(scanStep);
            _area get "ready"
        };
        private _data = [_area, _origin, _dir] call FUNC(serializeArea);
        _logic set3DENAttribute [QGVAR(navData), _data];
        // Show what was baked
        private _lines = [];
        {
            private _i = _forEachIndex;
            {
                _x params ["_j", "", "_type"];
                if (_j > _i || {_type in [EDGE_CLIMB, EDGE_DROP]}) then {_lines append [_i, _j, _type]};
            } forEach _x;
        } forEach (_area get "edges");
        _logic setVariable [QGVAR(preview), [_area get "pos", _lines]];
        _total = _total + count (_area get "pos");
    } forEach _logics;
    GVAR(baking) = nil;
    [format ["Baked %1 walk network(s), %2 spots. Save the mission (or the composition) to keep them.", count _logics, _total]] call FUNC(feedback);
};
