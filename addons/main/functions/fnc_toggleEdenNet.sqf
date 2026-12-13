#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Editor: Tools > Show / hide Smart AI walk networks.
 */
GVAR(edenShowNet) = !(missionNamespace getVariable [QGVAR(edenShowNet), true]);
[["Baked walk networks hidden", "Baked walk networks shown (near the camera)"] select GVAR(edenShowNet)] call FUNC(feedback);
