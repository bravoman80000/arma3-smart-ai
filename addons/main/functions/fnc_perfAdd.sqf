#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Debug log: adds the time since a moment to a part's total (written by perfTick).
 *
 * Arguments:
 * 0: Part <STRING>
 * 1: diag_tickTime when it started <NUMBER>
 */
if (!GVAR(debug)) exitWith {};
params ["_name", "_t0"];
private _ms = (diag_tickTime - _t0) * 1000;
private _had = GVAR(perf) getOrDefault [_name, [0, 0]];
GVAR(perf) set [_name, [(_had select 0) + _ms, (_had select 1) max _ms]];
