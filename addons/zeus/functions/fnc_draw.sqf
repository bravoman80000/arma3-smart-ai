#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Draw3D for Zeus: smart group labels and, when shown, the walk network near the camera.
 */
if (isNull curatorCamera) exitWith {};
private _camera = getPosASL curatorCamera;

if (EGVAR(main,zeusLabels)) then {
    if (diag_tickTime > GVAR(nextScan)) then {
        GVAR(nextScan) = diag_tickTime + 2;
        GVAR(groups) = allGroups select {_x getVariable [QEGVAR(main,smart), false] || {(_x getVariable [QEGVAR(main,guided), ""]) != ""}};
    };
    {
        // A group with a TrueNavMesh order shows the order; any other group near a walk
        // network shows what guiding does for it.
        private _label = _x getVariable [QEGVAR(main,status), ""];
        private _guided = _x getVariable [QEGVAR(main,guided), ""];
        if (_guided != "" && {!(_x getVariable [QEGVAR(main,smart), false]) || {_label == ""}}) then {_label = _guided};
        private _leader = leader _x;
        if (_label != "" && {alive _leader}) then {
            private _pos = ASLToAGL (getPosASL _leader) vectorAdd [0, 0, 2.4];
            if (_camera distance _pos < 600) then {
                drawIcon3D ["", [0.55, 0.85, 1, 0.9], _pos, 0, 0, 0, "TNM: " + _label, 2, 0.03, "RobotoCondensed", "center"];
            };
        };
    } forEach GVAR(groups);
};

// Picking a spot: a line from each group to the cursor.
if (GVAR(pick) isNotEqualTo []) then {
    private _spot = call FUNC(surfaceUnderCursor);
    if (_spot isNotEqualTo []) then {
        private _to = ASLToAGL _spot;
        drawIcon3D ["\a3\ui_f\data\igui\cfg\cursors\select_target_ca.paa", [1, 0.85, 0.3, 1], _to, 1, 1, 0, "", 0];
        {
            drawLine3D [ASLToAGL (getPosASL leader _x) vectorAdd [0, 0, 1], _to, [1, 0.85, 0.3, 1]];
        } forEach (GVAR(pick) select 0);
    };
};

if (!GVAR(showNet)) exitWith {};
private _r = EGVAR(main,drawRange);
// Draw around what the Zeus camera is looking at (the camera itself is usually high up).
if (diag_frameNo % 5 == 0 || {isNil QGVAR(netFocus)}) then {
    private _dir = (AGLToASL positionCameraToWorld [0, 0, 1]) vectorDiff _camera;
    private _hit = lineIntersectsSurfaces [_camera, _camera vectorAdd (_dir vectorMultiply 1000), curatorCamera, objNull, true, 1, "VIEW", "GEOM"];
    GVAR(netFocus) = if (_hit isEqualTo []) then {_camera} else {(_hit select 0) select 0};
};
// What's near it is worked out again only once it has moved a few metres (or the network
// changed), three times a second at most. In between the same lines are drawn as they are.
if ((GVAR(netAt) isEqualTo [] || {(GVAR(netAt) distance GVAR(netFocus)) > 4} || {GVAR(netRange) != _r}) && {diag_tickTime > GVAR(netNext) || {GVAR(netAt) isEqualTo []}}) then {
    GVAR(netNext) = diag_tickTime + 0.33;
    GVAR(netAt) = GVAR(netFocus);
    GVAR(netRange) = _r;
    GVAR(netLines) = [values GVAR(net), GVAR(netAt), _r, 1500] call EFUNC(main,nearLines);
};
{drawLine3D _x} forEach GVAR(netLines);
