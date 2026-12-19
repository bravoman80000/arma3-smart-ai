#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Editor preview for Walk Network logics: the area that will be baked (rings at the
 * top and bottom of the scanned height) and, once baked, the network itself.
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
        private _up = (_logic get3DENAttribute QGVAR(up)) param [0, 25];
        private _down = (_logic get3DENAttribute QGVAR(down)) param [0, 15];
        // The stored network can be big: read it once a second, not every frame.
        if (diag_tickTime > (_logic getVariable [QGVAR(textT), 0])) then {
            _logic setVariable [QGVAR(textT), diag_tickTime + 1];
            _logic setVariable [QGVAR(text), (_logic get3DENAttribute QGVAR(navData)) param [0, ""]];
        };
        private _text = _logic getVariable [QGVAR(text), ""];
        private _baked = _text != "";
        private _col = [[1, 0.85, 0, 1], [0.2, 1, 0.2, 1]] select _baked;
        private _colDim = +_col;
        _colDim set [3, 0.4];
        private _n = 48;
        for "_k" from 0 to (_n - 1) do {
            private _a1 = 360 * _k / _n;
            private _a2 = 360 * (_k + 1) / _n;
            private _p1 = _o vectorAdd [_r * sin _a1, _r * cos _a1, 0];
            private _p2 = _o vectorAdd [_r * sin _a2, _r * cos _a2, 0];
            drawLine3D [ASLToAGL (_p1 vectorAdd [0, 0, _up]), ASLToAGL (_p2 vectorAdd [0, 0, _up]), _colDim];
            drawLine3D [ASLToAGL (_p1 vectorAdd [0, 0, -_down]), ASLToAGL (_p2 vectorAdd [0, 0, -_down]), _colDim];
            if (_k % 12 == 0) then {
                drawLine3D [ASLToAGL (_p1 vectorAdd [0, 0, _up]), ASLToAGL (_p1 vectorAdd [0, 0, -_down]), _colDim];
            };
        };
        // The area itself is the logic's own editor circle; these rings show the height.
        drawIcon3D ["", _col, ASLToAGL (_o vectorAdd [0, 0, 2]), 0, 0, 0,
            format ["Walk Network %1 m%2", round _r, ["  (not baked)", "  (baked)"] select _baked], 2, 0.035, "RobotoCondensed", "center"];

        // The baked network near the camera (Tools > Show / hide TrueNavMesh walk networks)
        private _prev = [];
        if (_baked && {missionNamespace getVariable [QGVAR(edenShowNet), true]}) then {
            // Rebuilt from the stored text when it changes or the logic is moved
            private _key = [count _text, _o, getDir _logic];
            private _cache = _logic getVariable [QGVAR(previewKey), []];
            if (_cache isNotEqualTo _key) then {
                _logic setVariable [QGVAR(previewKey), _key];
                _logic setVariable [QGVAR(preview), [_logic, _text] call FUNC(previewBaked)];
            };
            _prev = _logic getVariable [QGVAR(preview), []];
        };
        if (_prev isNotEqualTo [] && {_o distance _cam < _r + 150}) then {
            _prev params ["_pos", "_lines"];
            private _colors = [[0.2, 1, 0.2, 0.7], [1, 0.85, 0, 1], [0, 1, 1, 1], [0.25, 0.45, 1, 1], [1, 0.2, 1, 1], [1, 1, 1, 1], [1, 0.5, 0, 1]];
            for "_k" from 0 to (count _lines - 1) step 3 do {
                private _a = _pos select (_lines select _k);
                if (_a distance _cam < 80) then {
                    drawLine3D [ASLToAGL (_a vectorAdd [0, 0, 0.1]), ASLToAGL ((_pos select (_lines select (_k + 1))) vectorAdd [0, 0, 0.1]), _colors select (_lines select (_k + 2))];
                };
            };
        };
        // Gap view: floors the last bake found but cut off (until the logic is moved).
        (_logic getVariable [QGVAR(dropped), [[], []]]) params ["_drop", "_at"];
        if (_drop isNotEqualTo [] && {_at isEqualTo _o} && {missionNamespace getVariable [QGVAR(edenShowNet), true]} && {_o distance _cam < _r + 150}) then {
            {
                if (_x distance _cam < 60) then {
                    drawLine3D [ASLToAGL (_x vectorAdd [-0.2, 0, 0.1]), ASLToAGL (_x vectorAdd [0.2, 0, 0.1]), [1, 0.1, 0.1, 1]];
                    drawLine3D [ASLToAGL (_x vectorAdd [0, -0.2, 0.1]), ASLToAGL (_x vectorAdd [0, 0.2, 0.1]), [1, 0.1, 0.1, 1]];
                };
            } forEach _drop;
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
