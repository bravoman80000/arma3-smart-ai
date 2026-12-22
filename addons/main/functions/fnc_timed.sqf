#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Runs a per-frame handler and counts how long it took (debug log, see perfTick).
 *
 * Arguments:
 * 0: Part <STRING>
 * 1: Code <CODE>
 * 2: Arguments for it <ARRAY> (default: [])
 */
params ["_part", "_code", ["_args", []]];
private _start = diag_tickTime;
// (In a scope of its own: the code's own variables can't change these.)
call {_args call _code; nil};
[_part, _start] call FUNC(perfAdd);
