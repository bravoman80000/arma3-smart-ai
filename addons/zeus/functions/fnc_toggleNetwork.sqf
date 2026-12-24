#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Shows or hides the walk networks for this Zeus.
 */
GVAR(showNet) = !GVAR(showNet);
if (!GVAR(showNet)) then {GVAR(net) = createHashMap; GVAR(netLines) = []};
GVAR(netAt) = [];
[QEGVAR(main,netRequest), [clientOwner, GVAR(showNet)]] call CBA_fnc_serverEvent;
[objNull, ["Walk network hidden", "Walk network shown (green walk, yellow door, cyan climb, blue drop, pink vault)"] select GVAR(showNet)] call BIS_fnc_showCuratorFeedbackMessage;
