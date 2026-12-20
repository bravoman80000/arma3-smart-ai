#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Editor: Tools > Bake TrueNavMesh walk networks. Scans around every "Walk Network" logic
 * in the mission and stores the light network in the logic, relative to the logic, so
 * it moves and turns with a composition it is part of. Runs in the background.
 * Several logics can cover one big structure: overlapping ones are joined at mission start.
 * Tools > Bake selected... bakes only the selected logics (after changing one room).
 *
 * Arguments:
 * 0: Only the selected Walk Network logics <BOOL> (default: false)
 */
params [["_selectedOnly", false, [false]]];
if (!is3DEN) exitWith {};
private _pick = [];
if (_selectedOnly) then {
    _pick = ((get3DENSelected "logic") + (get3DENSelected "object")) select {typeOf _x == QGVAR(navData)};
};
if (_selectedOnly && {_pick isEqualTo []}) exitWith {["Select the Walk Network logic(s) to bake first"] call FUNC(feedback)};
// A bake that stopped (a script error) doesn't block the next one forever.
if (!isNil QGVAR(baking) && {diag_tickTime - (missionNamespace getVariable [QGVAR(bakeBeat), 0]) < 15}) exitWith {
    ["Already baking, please wait"] call FUNC(feedback);
};
GVAR(rayIgnore) = [];
GVAR(bakeBeat) = diag_tickTime;

GVAR(baking) = true;
_pick spawn {
    private _logics = if (_this isNotEqualTo []) then {_this} else {
        ((all3DENEntities select 3) + (all3DENEntities select 0)) select {typeOf _x == QGVAR(navData)}
    };
    if (_logics isEqualTo []) exitWith {
        GVAR(baking) = nil;
        ["No Walk Network logic in this mission (Systems > Modules > TrueNavMesh)"] call FUNC(feedback);
    };
    private _total = 0;
    {
        private _logic = _x;
        if (isNull _logic) then {continue};
        private _radius = [_logic] call FUNC(logicRadius);
        private _origin = getPosASL _logic;
        private _dir = getDir _logic;
        [format ["Baking %1 of %2 (%3 m)...", _forEachIndex + 1, count _logics, round _radius]] call FUNC(feedback);
        private _up = ((_logic get3DENAttribute QGVAR(up)) param [0, 25]) max 2;
        private _down = ((_logic get3DENAttribute QGVAR(down)) param [0, 15]) max 2;
        private _spacing = (_logic get3DENAttribute QGVAR(spacing)) param [0, 0];
        if !(_spacing isEqualType 0) then {_spacing = 0};
        // The module decides (older logics saved 0 = "the setting": 1 m now).
        if (_spacing <= 0) then {_spacing = 1};
        private _parkour = (_logic get3DENAttribute QGVAR(parkour)) param [0, false];
        if !(_parkour isEqualType true) then {_parkour = false};
        private _area = [_origin, _radius, true, _up, _down, _spacing, _parkour] call FUNC(scanArea);
        // Overlapping logics: each floor point is meshed only by the logic whose centre is
        // closest (plus a 1.5 m margin each way so the seams join at mission start), so
        // overlapping networks don't double up.
        private _claims = [];
        {
            if (_x != _logic && {!isNull _x}) then {
                private _o = getPosASL _x;
                private _r = [_x] call FUNC(logicRadius);
                if ((_o distance2D _origin) < _r + _radius) then {
                    private _u = ((_x get3DENAttribute QGVAR(up)) param [0, 25]) max 2;
                    private _dn = ((_x get3DENAttribute QGVAR(down)) param [0, 15]) max 2;
                    _claims pushBack [_o, _r, (_o select 2) - _dn, (_o select 2) + _u];
                };
            };
        } forEach (((all3DENEntities select 3) + (all3DENEntities select 0)) select {typeOf _x == QGVAR(navData)});
        _area set ["claims", _claims];
        private _spot = (_logic get3DENAttribute QGVAR(spotSize)) param [0, 0];
        if (_spot isEqualType 0 && {_spot > 0}) then {_area set ["spotSize", _spot max 1 min 4]};
        // Fast: most of each frame (the editor slows down). Background: keep editing while it bakes.
        _area set ["budget", [GVAR(scanBudget), 40] select (GVAR(bakeSpeed) == "FAST")];
        private _note = diag_tickTime + 3;
        private _names = createHashMapFromArray [
            ["FLOORS", "finding floors"], ["NUDGE", "checking walls"], ["LINKS", "linking"],
            ["DOORLINKS", "linking doors"], ["LADDERS", "linking ladders"], ["SEEDS", "pruning"], ["FLOOD", "pruning"], ["ISLANDS", "finding closed-off rooms"], ["PRUNE", "pruning"],
            ["CLUSTER", "grouping into spots"], ["PORTALS", "linking spots"], ["COARSE", "finishing"], ["INFO", "finishing"]
        ];
        waitUntil {
            GVAR(bakeBeat) = diag_tickTime;
            [[_area], -1] call FUNC(scanStep);
            if (diag_tickTime > _note && {!(_area get "ready")}) then {
                _note = diag_tickTime + 3;
                private _phase = _area get "phase";
                private _of = if (_phase == "FLOORS") then {count (_area get "columns")} else {count (_area get "pos")};
                [format ["Baking %1 of %2: %3, %4%5", _forEachIndex + 1, count _logics, _names getOrDefault [_phase, "working"],
                    round (100 * ((_area get "i") / (_of max 1)) min 100), "%"]] call FUNC(feedback);
            };
            _area get "ready"
        };
        private _data = [_area, _origin, _dir] call FUNC(serializeArea);
        _logic set3DENAttribute [QGVAR(navData), _data];
        private _nDrop = count (_area getOrDefault ["dropped", []]);
        if (_nDrop > 0) then {
            [format ["Baked %1 of %2: %3 floor points were cut off (listed in the RPT). If a floor there should be walkable, put a man or another Walk Network on it, or join it with a Walk Link.", _forEachIndex + 1, count _logics, _nDrop]] call FUNC(feedback);
        };
        if ((_area getOrDefault ["claimed", 0]) > 0) then {
            diag_log format ["[TrueNavMesh] Bake %1: %2 floor points left to overlapping Walk Network(s) closer to them", _forEachIndex + 1, _area get "claimed"];
        };
        _total = _total + count (_area get "pos");
    } forEach _logics;
    GVAR(baking) = nil;
    [format ["Baked %1 walk network(s), %2 spots. Save the mission (or the composition) to keep them.", count _logics, _total]] call FUNC(feedback);
};
