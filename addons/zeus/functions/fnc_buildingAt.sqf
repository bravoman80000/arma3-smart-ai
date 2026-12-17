#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The building at a spot, as a clear order centre and radius.
 *
 * Arguments:
 * 0: Position ASL <ARRAY>
 *
 * Return Value:
 * [centre ASL, radius], or [] if no building there <ARRAY>
 */
params ["_position"];

private _houses = (nearestObjects [ASLToAGL _position, ["House", "Building"], 25]) select {
    private _bb = boundingBoxReal _x;
    private _r = ((_bb select 1) vectorDiff (_bb select 0)) select [0, 2];
    (_x distance2D _position) < (vectorMagnitude (_r + [0])) / 2 + 1
};
if (_houses isEqualTo []) exitWith {[]};
private _b = _houses select 0;
private _bb = boundingBoxReal _b;
private _size = ((_bb select 1) vectorDiff (_bb select 0)) select [0, 2];
private _radius = (vectorMagnitude (_size + [0])) / 2 + 2;
// Small pieces (composition parts, props) aren't a building to clear.
if (_radius < 6) exitWith {[]};
[getPosWorld _b, _radius]
