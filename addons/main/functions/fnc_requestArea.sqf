#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * An area covering both positions: an existing one, or a new scan.
 *
 * Arguments:
 * 0: From ASL <ARRAY>
 * 1: To ASL <ARRAY>
 *
 * Return Value:
 * Area (may still be scanning), or an empty hashmap if too far apart <HASHMAP>
 */
params ["_from", "_to"];

private _area = [[_from, _to]] call FUNC(findArea);
if (count _area > 0) exitWith {_area};

// A scan already running nearby: wait for that one instead of starting another on top of it
// (several groups or men asking at once). If it doesn't cover the trip, the plan gets as
// close as it can and the next plan scans what's missing.
private _running = (values GVAR(areas)) select {
    !(_x get "ready") && {(_from distance2D (_x get "center")) < (_x get "radius") || {(_to distance2D (_x get "center")) < (_x get "radius")}}
};
if (_running isNotEqualTo []) exitWith {_running select 0};

// By default only Zeus (and editor bakes) make walk networks; the AI don't scan by themselves.
if (!GVAR(autoScan)) exitWith {createHashMap};

private _needed = (_from distance2D _to) / 2 + 12;
if (_needed > GVAR(maxRadius)) exitWith {createHashMap};

private _mid = (_from vectorAdd _to) vectorMultiply 0.5;
[_mid, _needed max GVAR(defaultRadius)] call FUNC(scanArea)
