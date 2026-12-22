#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Eden: keeps every Grav Lift and Grav Lift Exit module's height above the ground stored in
 * it, whenever the mission is saved or played and whenever the selection changes (so after
 * each move). In a mission the module's stored height is what counts.
 */
if (!is3DEN || {!isNil QGVAR(edenEHs)}) exitWith {};
GVAR(edenEHs) = ["OnMissionSave", "OnMissionAutosave", "OnMissionPreview", "OnSelectionChange"] apply {
    add3DENEventHandler [_x, {with missionNamespace do {call FUNC(edenHeights)}}]
};
call FUNC(edenHeights);
