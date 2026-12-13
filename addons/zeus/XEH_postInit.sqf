#include "script_component.hpp"

if (!hasInterface) exitWith {};

GVAR(groups) = [];
GVAR(nextScan) = 0;
GVAR(showNet) = false;
GVAR(net) = createHashMap;

[QEGVAR(main,feedback), {
    params ["_text"];
    if (!isNull getAssignedCuratorLogic player) then {systemChat ("[Smart AI] " + _text)};
}] call CBA_fnc_addEventHandler;
[QEGVAR(main,netData), LINKFUNC(receiveNetwork)] call CBA_fnc_addEventHandler;
[QEGVAR(main,netForget), {
    params ["_id"];
    GVAR(net) deleteAt _id;
}] call CBA_fnc_addEventHandler;

call FUNC(addActions);

#define CATEGORY "Smart AI"
#define ICON "\a3\ui_f\data\igui\cfg\simpletasks\types\search_ca.paa"

[CATEGORY, "Make Smart", {
    params ["_position", "_object"];
    private _groups = [[_object], []] call FUNC(getGroups);
    if (_groups isEqualTo []) exitWith {
        [objNull, "Place this on an AI unit"] call BIS_fnc_showCuratorFeedbackMessage;
    };
    [_groups, "SMART", []] call EFUNC(main,sendOrder);
    [objNull, "Group is now smart"] call BIS_fnc_showCuratorFeedbackMessage;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Scan Area", {
    params ["_position"];
    [_position] call FUNC(scanDialog);
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Show / Hide Walk Network", {
    call FUNC(toggleNetwork);
}, ICON] call zen_custom_modules_fnc_register;

addMissionEventHandler ["Draw3D", LINKFUNC(draw)];
