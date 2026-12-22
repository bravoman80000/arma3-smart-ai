#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Would going there take a man into the blast of a friendly grenade that hasn't gone off?
 * Men already inside it aren't stopped, so they can walk out.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Where he's going ASL <ARRAY>
 *
 * Return Value:
 * Wait <BOOL>
 */
params ["_unit", "_to"];
private _now = CBA_missionTime;
// [side, spot, radius, given up at, projectile, seen flying]
GVAR(liveNades) = GVAR(liveNades) select {
    _now < (_x select 3) && {!(_x select 5) || {!isNull (_x select 4)}}
};
private _side = side group _unit;
private _me = getPosASL _unit;
GVAR(liveNades) findIf {
    _x params ["_s", "_spot", "_radius", "", "_projectile"];
    if (!isNull _projectile) then {_spot = getPosASL _projectile};
    _s == _side && {(_spot distance _me) > _radius}
    // (Passing through counts too, not only stopping there.)
    && {private _way = _to vectorDiff _me;
        private _k = (((_spot vectorDiff _me) vectorDotProduct _way) / ((_way vectorDotProduct _way) max 0.01)) max 0 min 1;
        ((_me vectorAdd (_way vectorMultiply _k)) distance _spot) < _radius}
} != -1
