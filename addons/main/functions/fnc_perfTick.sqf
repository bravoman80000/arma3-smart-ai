#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Debug log, every frame: every 10 s while men are walked, one line with the frame rate and
 * how many milliseconds of each frame every part of TrueNavMesh took.
 * ("engage" and "followers" are part of "walking".)
 */
if (!GVAR(debug)) exitWith {};
GVAR(perfFrames) = GVAR(perfFrames) + 1;
GVAR(perfWorst) = GVAR(perfWorst) max (diag_deltaTime * 1000);
private _took = diag_tickTime - GVAR(perfT);
if (_took < 10) exitWith {};
private _walked = {!isNil {_x getVariable QGVAR(state)}} count allUnits;
if (_walked > 0 && {!isGamePaused}) then {
    private _parts = [];
    private _sum = 0;
    {
        _y params ["_total", "_max"];
        if !(_x in ["engage", "followers"]) then {_sum = _sum + _total};
        _parts pushBack [_total, format ["%1 %2 (worst %3)", _x, (_total / GVAR(perfFrames)) toFixed 2, _max toFixed 1]];
    } forEach GVAR(perf);
    _parts sort false;
    ["timing", ["FPS %1, worst frame %2 ms, %3 walked men, %4 AI. TrueNavMesh %5 ms of each %6 ms frame: %7",
        round (GVAR(perfFrames) / _took), round GVAR(perfWorst), _walked, {!isPlayer _x} count allUnits,
        (_sum / GVAR(perfFrames)) toFixed 2, (1000 * _took / GVAR(perfFrames)) toFixed 1, (_parts apply {_x select 1}) joinString ", "]] call FUNC(debugLog);
};
GVAR(perf) = createHashMap;
GVAR(perfFrames) = 0;
GVAR(perfWorst) = 0;
GVAR(perfT) = diag_tickTime;
