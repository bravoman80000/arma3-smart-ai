#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Editor preview for Walk Network logics: a label and, once baked, the network itself.
 * (The volume baked is the logic's own editor box.)
 */
if (!is3DEN) exitWith {};

if (diag_tickTime > (missionNamespace getVariable [QGVAR(edenListT), 0])) then {
    GVAR(edenListT) = diag_tickTime + 1;
    GVAR(edenLogics) = ((all3DENEntities select 3) + (all3DENEntities select 0)) select {typeOf _x == QGVAR(navData)};
};
private _cam = getPosASL get3DENCamera;
{
    private _logic = _x;
    private _o = getPosASL _logic;
    // A logic deleted since the list was made is null for up to a second: skip it.
    if (!isNull _logic && {_o distance2D _cam < 1500}) then {
        private _r = [_logic] call FUNC(logicRadius);
        // The stored network can be big: read it once a second, not every frame.
        if (diag_tickTime > (_logic getVariable [QGVAR(textT), 0])) then {
            _logic setVariable [QGVAR(textT), diag_tickTime + 1];
            _logic setVariable [QGVAR(text), (_logic get3DENAttribute QGVAR(navData)) param [0, ""]];
        };
        private _text = _logic getVariable [QGVAR(text), ""];
        private _baked = _text != "";
        private _col = [[1, 0.85, 0, 1], [0.2, 1, 0.2, 1]] select _baked;
        // (The volume itself is the logic's own editor box.)
        drawIcon3D ["", _col, ASLToAGL (_o vectorAdd [0, 0, 2]), 0, 0, 0,
            format ["Walk Network%1", ["  (not baked)", "  (baked)"] select _baked], 2, 0.035, "RobotoCondensed", "center"];

        // The baked network near the camera (Tools > Show / hide TrueNavMesh walk networks)
        private _prev = createHashMap;
        if (_baked && {missionNamespace getVariable [QGVAR(edenShowNet), true]}) then {
            // Rebuilt from the stored text when it changes or the logic is moved
            private _key = [count _text, _o, getDir _logic];
            private _cache = _logic getVariable [QGVAR(previewKey), []];
            if (_cache isNotEqualTo _key) then {
                _logic setVariable [QGVAR(previewKey), _key];
                private _made = [_logic, _text] call FUNC(previewBaked);
                private _colors = [[0.2, 1, 0.2, 0.7], [1, 0.85, 0, 1], [0, 1, 1, 1], [0.25, 0.45, 1, 1], [1, 0.2, 1, 1], [1, 1, 1, 1], [1, 0.5, 0, 1], [0.6, 0.2, 1, 1]];
                _logic setVariable [QGVAR(preview), if (_made isEqualTo []) then {createHashMap} else {[_made select 0, _made select 1, _colors] call FUNC(lineBuckets)}];
                _logic setVariable [QGVAR(previewAt), []];
            };
            _prev = _logic getVariable [QGVAR(preview), createHashMap];
        };
        if (count _prev > 0 && {_o distance _cam < _r + 150}) then {
            // (Worked out again once the camera has moved a few metres.)
            private _at = _logic getVariable [QGVAR(previewAt), []];
            if (_at isEqualTo [] || {(_at distance _cam) > 4}) then {
                _logic setVariable [QGVAR(previewAt), _cam];
                _logic setVariable [QGVAR(previewLines), [[_prev], _cam, 60, 1500] call FUNC(nearLines)];
            };
            {drawLine3D _x} forEach (_logic getVariable [QGVAR(previewLines), []]);
        };
    };
} forEach (missionNamespace getVariable [QGVAR(edenLogics), []]);

// Walk Links: a line between each pair of synced link modules.
if (diag_tickTime > (missionNamespace getVariable [QGVAR(edenLinksT), 0])) then {
    GVAR(edenLinksT) = diag_tickTime + 1;
    private _pairs = [];
    {
        private _a = _x;
        if (typeOf _a == QGVAR(linkModule)) then {
            {
                private _b = _x select 1;
                if (_b isEqualType objNull && {typeOf _b == QGVAR(linkModule)} && {!([_b, _a] in _pairs)}) then {_pairs pushBack [_a, _b]};
            } forEach (get3DENConnections _a);
        };
    } forEach ((all3DENEntities select 3) + (all3DENEntities select 0));
    GVAR(edenLinks) = _pairs;
};
{
    _x params ["_a", "_b"];
    if (!isNull _a && {!isNull _b} && {(getPosASL _a) distance _cam < 200}) then {
        drawLine3D [ASLToAGL (getPosASL _a vectorAdd [0, 0, 0.3]), ASLToAGL (getPosASL _b vectorAdd [0, 0, 0.3]), [0, 1, 1, 1]];
    };
} forEach (missionNamespace getVariable [QGVAR(edenLinks), []]);
