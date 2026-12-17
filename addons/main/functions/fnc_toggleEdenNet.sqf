#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Editor: Tools > Show / hide TrueNavMesh walk networks.
 */
GVAR(edenShowNet) = !(missionNamespace getVariable [QGVAR(edenShowNet), true]);
[["Baked walk networks hidden", "Baked walk networks shown (near the camera)"] select GVAR(edenShowNet)] call FUNC(feedback);
