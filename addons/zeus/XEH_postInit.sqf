#include "script_component.hpp"

if (!hasInterface) exitWith {};

GVAR(groups) = [];
GVAR(nextScan) = 0;
GVAR(showNet) = false;
GVAR(net) = createHashMap;     // area -> lines ready to draw, in blocks (main lineBuckets)
GVAR(netLines) = [];           // the ones drawn now
GVAR(netAt) = [];              // worked out for this spot
GVAR(netRange) = 0;            // and this range
GVAR(netNext) = 0;

// Men Zeus moves by hand: the wall and fall guards take where he put them as good.
[{
    {
        if !(_x getVariable [QGVAR(movedEH), false]) then {
            _x setVariable [QGVAR(movedEH), true];
            _x addEventHandler ["CuratorObjectEdited", {
                params ["", "_obj"];
                {_x setVariable [QEGVAR(main,zeusMoved), CBA_missionTime, true]} forEach ([[_obj], crew _obj] select (!(_obj isKindOf "CAManBase")));
            }];
            // Props placed by hand block walk networks (blockTick); clutter from fights doesn't.
            _x addEventHandler ["CuratorObjectPlaced", {
                params ["", "_obj"];
                if (_obj isKindOf "Static" || {_obj isKindOf "Thing"}) then {_obj setVariable [QEGVAR(main,placed), true, true]};
            }];
            _x addEventHandler ["CuratorGroupPlaced", {
                params ["", "_group"];
                {_x setVariable [QEGVAR(main,zeusMoved), CBA_missionTime, true]} forEach units _group;
            }];
        };
    } forEach allCurators;
}, 5] call CBA_fnc_addPerFrameHandler;

[QEGVAR(main,feedback), {
    params ["_text"];
    if (!isNull getAssignedCuratorLogic player) then {systemChat ("[TrueNavMesh] " + _text)};
}] call CBA_fnc_addEventHandler;
[QEGVAR(main,netData), LINKFUNC(receiveNetwork)] call CBA_fnc_addEventHandler;
[QEGVAR(main,netForget), {
    params ["_id"];
    GVAR(net) deleteAt _id;
    GVAR(netAt) = [];
}] call CBA_fnc_addEventHandler;

call FUNC(addActions);

// Remember the surface under the cursor at each click in the Zeus view, so orders and
// modules work on floors inside compositions, not just on the terrain below them.
GVAR(clicks) = [[], []]; // [left [pos, time], right [pos, time]]
GVAR(pick) = [];      // waiting for a left-click: [groups, code, args]
private _fnc_onClick = {
    params ["", "_button"];
    if (_button in [0, 1]) then {
        private _spot = call FUNC(surfaceUnderCursor);
        GVAR(clicks) set [[0, 1] find _button, [_spot, diag_tickTime]];
        if (GVAR(pick) isNotEqualTo []) then {
            GVAR(pick) params ["_groups", "_code", "_args"];
            GVAR(pick) = [];
            if (_button == 0 && {_spot isNotEqualTo []}) then {[_groups, _spot, _args] call _code};
        };
    };
    false
};
GVAR(onClick) = _fnc_onClick;
[{
    private _display = findDisplay 312;
    if (!isNull _display && {!(_display getVariable [QGVAR(hooked), false])}) then {
        _display setVariable [QGVAR(hooked), true];
        _display displayAddEventHandler ["MouseButtonDown", GVAR(onClick)];
        private _area = _display displayCtrl 53;
        if (!isNull _area) then {_area ctrlAddEventHandler ["MouseButtonDown", GVAR(onClick)]};
    };
}, 0.5] call CBA_fnc_addPerFrameHandler;

#define CATEGORY "TrueNavMesh"
#define ICON "\a3\ui_f\data\igui\cfg\simpletasks\types\search_ca.paa"

[CATEGORY, "Take Over", {
    params ["_position", "_object"];
    private _groups = [[_object], []] call FUNC(getGroups);
    if (_groups isEqualTo []) exitWith {
        [objNull, "Place this on an AI unit"] call BIS_fnc_showCuratorFeedbackMessage;
    };
    [_groups, "SMART", []] call EFUNC(main,sendOrder);
    [objNull, "Taken over: walked by TrueNavMesh everywhere until handed back"] call BIS_fnc_showCuratorFeedbackMessage;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Take Over (radius)", {
    params ["_position"];
    [[_position, 0] call FUNC(clickPos)] call FUNC(smartRadius);
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "TrueNavMesh on / off (group)", {
    params ["_position", "_object"];
    private _groups = [[_object], []] call FUNC(getGroups);
    if (_groups isEqualTo []) exitWith {
        [objNull, "Place this on an AI unit"] call BIS_fnc_showCuratorFeedbackMessage;
    };
    private _off = !((_groups select 0) getVariable [QEGVAR(main,noGuide), false]);
    {_x setVariable [QEGVAR(main,noGuide), _off, true]} forEach _groups;
    if (_off) then {[_groups select {_x getVariable [QEGVAR(main,smart), false]}, "NORMAL", []] call EFUNC(main,sendOrder)};
    [objNull, ["TrueNavMesh takes this group again inside walk networks", "Group is left to its own AI (TrueNavMesh leaves it alone)"] select _off] call BIS_fnc_showCuratorFeedbackMessage;
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Scan Area", {
    params ["_position"];
    [[_position, 0] call FUNC(clickPos)] call FUNC(scanDialog);
}, ICON] call zen_custom_modules_fnc_register;

[CATEGORY, "Show / Hide Walk Network", {
    call FUNC(toggleNetwork);
}, ICON] call zen_custom_modules_fnc_register;

addMissionEventHandler ["Draw3D", {["zeus view", FUNC(draw)] call EFUNC(main,timed)}];
