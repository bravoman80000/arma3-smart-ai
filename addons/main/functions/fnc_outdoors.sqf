#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Is a spot out in the open: on the ground with nothing overhead?
 *
 * Arguments:
 * 0: Position ASL <ARRAY>
 *
 * Return Value:
 * Outdoors <BOOL>
 */
params ["_p"];
((_p select 2) - getTerrainHeightASL _p) < 0.6
    && {([_p vectorAdd [0, 0, 1.8], _p vectorAdd [0, 0, 30]] call FUNC(rayHits)) isEqualTo []}
