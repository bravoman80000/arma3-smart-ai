#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden (on save, autosave and play): writes each Grav Lift and Grav Lift Exit module's
 * height above the ground into it. In a mission a module can end up on the terrain under
 * the floating composition it was placed in; its stored height puts it back.
 */
if (!is3DEN) exitWith {};
{
    if (typeOf _x in [QGVAR(module), QGVAR(exit)]) then {
        private _p = getPosASL _x;
        private _atl = str ((round (((_p select 2) - getTerrainHeightASL _p) * 100)) / 100);
        if (((_x get3DENAttribute QGVAR(atl)) param [0, ""]) isNotEqualTo _atl) then {
            _x set3DENAttribute [QGVAR(atl), _atl];
        };
    };
} forEach (all3DENEntities select 3);
