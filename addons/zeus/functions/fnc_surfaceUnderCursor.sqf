#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * The first surface under the Zeus mouse cursor: a floor inside a composition,
 * a tunnel, a rooftop... (the normal Zeus position only ever finds the terrain).
 *
 * Return Value:
 * Position ASL, [] if nothing is under the cursor <ARRAY>
 */
private _from = AGLToASL positionCameraToWorld [0, 0, 0];
private _far = AGLToASL screenToWorld getMousePosition;
private _dir = vectorNormalized (_far vectorDiff _from);
if (_dir isEqualTo [0, 0, 0]) exitWith {[]};
private _hits = lineIntersectsSurfaces [_from, _from vectorAdd (_dir vectorMultiply 3000), objNull, objNull, true, 1, "GEOM", "VIEW"];
if (_hits isEqualTo []) exitWith {[]};
(_hits select 0) select 0
