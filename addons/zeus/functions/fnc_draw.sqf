#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Draw3D for Zeus: smart group labels and, when shown, the walk network near the camera.
 */
if (isNull curatorCamera) exitWith {};
private _camera = getPosASL curatorCamera;

if (EGVAR(main,zeusLabels)) then {
    if (diag_tickTime > GVAR(nextScan)) then {
        GVAR(nextScan) = diag_tickTime + 2;
        GVAR(groups) = allGroups select {_x getVariable [QEGVAR(main,smart), false]};
    };
    {
        private _label = _x getVariable [QEGVAR(main,status), ""];
        private _leader = leader _x;
        if (_label != "" && {alive _leader}) then {
            private _pos = ASLToAGL (getPosASL _leader) vectorAdd [0, 0, 2.4];
            if (_camera distance _pos < 600) then {
                drawIcon3D ["", [0.55, 0.85, 1, 0.9], _pos, 0, 0, 0, "Smart: " + _label, 2, 0.03, "RobotoCondensed", "center"];
            };
        };
    } forEach GVAR(groups);
};

if (!GVAR(showNet)) exitWith {};
private _r = EGVAR(main,drawRange);
private _br = ceil (_r / 8);
private _bx = floor ((_camera select 0) / 8);
private _by = floor ((_camera select 1) / 8);
private _colors = [[0.2, 1, 0.2, 0.55], [1, 0.85, 0, 1], [0, 1, 1, 1], [0.25, 0.45, 1, 1], [1, 0.2, 1, 1]];
{
    _y params ["_pos", "_lines", "_buckets"];
    for "_dx" from -_br to _br do {
        for "_dy" from -_br to _br do {
            {
                private _a = _pos select (_lines select _x);
                if (_a distance _camera < _r) then {
                    private _b = _pos select (_lines select (_x + 1));
                    drawLine3D [
                        ASLToAGL (_a vectorAdd [0, 0, 0.08]),
                        ASLToAGL (_b vectorAdd [0, 0, 0.08]),
                        _colors select (_lines select (_x + 2))
                    ];
                };
            } forEach (_buckets getOrDefault [[_bx + _dx, _by + _dy], []]);
        };
    };
} forEach GVAR(net);
