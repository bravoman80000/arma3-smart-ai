#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Sets up the "Send down Reinforcements" window: ZEN's Spawn Reinforcements window with
 * the vehicle parts hidden and its properties reused for the lift. The side, faction
 * trees and unit lists come from ZEN's own list of factions, groups and men.
 *
 * Arguments:
 * 0: Display <DISPLAY>
 */
#define IDC_OK 1
#define IDC_TITLE 10
#define IDC_SIDE 62301
#define IDC_TREE_MODE 62305
#define IDC_TREE_GROUPS 62306
#define IDC_TREE_UNITS 62307
#define IDC_UNIT_LIST 62308
#define IDC_UNIT_COUNT 62309
#define IDC_UNIT_CLEAR 62310
#define IDC_ORDER 62311
#define IDC_VEHICLE_BEHAVIOUR 62312
#define IDC_GROUPS 62313
#define IDC_FLY_HEIGHT 62314
#define IDC_UNIT_RP 62315
#define IDC_BEHAVIOUR 62316
#define MAX_MEN 40

params ["_display"];
_display setVariable [QGVAR(lift), missionNamespace getVariable [QGVAR(guiLift), -1]];
(missionNamespace getVariable [QGVAR(guiSaved), [0, 0, [], 1, 0, 0]]) params ["_side", "_treeMode", "_unitList", "_order", "_groupCount", "_behaviour"];

// The window's parts by class name (the groups and labels have no idc)
private _byName = createHashMap;
{_byName set [ctrlClassName _x, _x]} forEach (allControls _display);
private _ctrlContent = _display displayCtrl 30; // ZEN's IDC_CONTENT
private _ctrlGroupSelect = _byName get "GroupSelect";
private _ctrlProperties = _byName get "Properties";
// ZEN's grid unit, from where it put the group box (5.5 units down)
private _unit = ((ctrlPosition _ctrlGroupSelect) select 1) / 5.5;

(_display displayCtrl IDC_TITLE) ctrlSetText "SEND DOWN REINFORCEMENTS";

// No vehicle: hide that box and move the rest up
(_byName get "VehicleSelect") ctrlShow false;
_ctrlGroupSelect ctrlSetPositionY (_unit * 1.1);
_ctrlGroupSelect ctrlCommit 0;
_ctrlProperties ctrlSetPositionY (_unit * 15.4);
_ctrlProperties ctrlSetPositionH (_unit * 4.4);
_ctrlProperties ctrlCommit 0;
{
    if (ctrlParentControlsGroup _x == _ctrlProperties && {ctrlClassName _x == "Background"}) then {
        _x ctrlSetPositionH (_unit * 3.4);
        _x ctrlCommit 0;
    };
} forEach (allControls _display);
{(_byName getOrDefault [_x, controlNull]) ctrlShow false} forEach ["VehicleBehaviourLabel", "FlyHeightLabel", "UnitRPLabel"];
{(_display displayCtrl _x) ctrlShow false} forEach [IDC_VEHICLE_BEHAVIOUR, IDC_FLY_HEIGHT, IDC_UNIT_RP];
// Three rows: once down, how many groups, behaviour
{
    _x params ["_label", "_ctrl", "_text", "_row"];
    private _l = _byName getOrDefault [_label, controlNull];
    _l ctrlSetText _text;
    _l ctrlSetPositionY (_unit * (1.1 + 1.1 * _row));
    _l ctrlCommit 0;
    private _c = _display displayCtrl _ctrl;
    _c ctrlSetPositionY (_unit * (1.1 + 1.1 * _row));
    _c ctrlCommit 0;
} forEach [
    ["VehicleLZLabel", IDC_ORDER, "Once down", 0],
    ["InsertionLabel", IDC_GROUPS, "How many groups", 1],
    ["UnitBehaviourLabel", IDC_BEHAVIOUR, "Behaviour", 2]
];
_ctrlContent ctrlSetPositionH (_unit * 19.8);
_ctrlContent ctrlCommit 0;
[_display] call zen_common_fnc_initDisplayPositioning;

private _ctrlOrder = _display displayCtrl IDC_ORDER;
lbClear _ctrlOrder;
{
    private _i = _ctrlOrder lbAdd (_x select 1);
    _ctrlOrder lbSetData [_i, _x select 0];
    _ctrlOrder lbSetTooltip [_i, _x select 2];
} forEach [
    ["HOLD", "Hold by the beam", "They stay near where they landed."],
    ["SAD", "Seek and destroy", "They go for the nearest enemy they know of."],
    ["MOVE", "Move to a spot I click", "After OK, left-click where they should go."]
];
_ctrlOrder lbSetCurSel _order;
private _ctrlGroups = _display displayCtrl IDC_GROUPS;
lbClear _ctrlGroups;
for "_n" from 1 to 4 do {_ctrlGroups lbAdd str _n};
_ctrlGroups lbSetCurSel _groupCount;
(_display displayCtrl IDC_BEHAVIOUR) lbSetCurSel _behaviour;

// Side picked: fill the group and unit trees from ZEN's lists
private _fnc_sideChanged = {
    params ["_ctrlSide", "_sideIndex"];
    private _display = ctrlParent _ctrlSide;
    private _color = [[1, 0, 2, 3] select _sideIndex] call BIS_fnc_sideColor;
    (uiNamespace getVariable ["zen_modules_reinforcementsCache", [[], [], []]]) params ["", "_infantry", "_groups"];

    private _tree = _display displayCtrl IDC_TREE_GROUPS;
    tvClear _tree;
    {
        private _f = _tree tvAdd [[], _x];
        {
            private _c = _tree tvAdd [[_f], _x];
            {
                _x params ["_name", "_icon", "_units"];
                private _path = [_f, _c, _tree tvAdd [[_f, _c], _name]];
                _tree tvSetTooltip [_path, format ["%1 (%2 men)", _name, count _units]];
                _tree tvSetPicture [_path, _icon];
                _tree tvSetPictureColor [_path, _color];
                _tree tvSetData [_path, str _path];
                _tree setVariable [str _path, _units];
            } forEach _y;
            _tree tvSort [[_f, _c], false];
        } forEach _y;
        _tree tvSort [[_f], false];
    } forEach ((_groups param [_sideIndex, createHashMap]) );
    _tree tvSort [[], false];

    _tree = _display displayCtrl IDC_TREE_UNITS;
    tvClear _tree;
    {
        private _f = _tree tvAdd [[], getText (configFile >> "CfgFactionClasses" >> _x >> "displayName")];
        {
            private _c = _tree tvAdd [[_f], getText (configFile >> "CfgEditorSubcategories" >> _x >> "displayName")];
            {
                private _name = getText (configFile >> "CfgVehicles" >> _x >> "displayName");
                private _path = [_f, _c, _tree tvAdd [[_f, _c], _name]];
                _tree tvSetTooltip [_path, _name];
                _tree tvSetPicture [_path, [_x] call zen_common_fnc_getVehicleIcon];
                _tree tvSetPictureColor [_path, _color];
                _tree tvSetData [_path, _x];
            } forEach _y;
            _tree tvSort [[_f, _c], false];
        } forEach _y;
        _tree tvSort [[_f], false];
    } forEach ((_infantry param [_sideIndex, createHashMap]));
    _tree tvSort [[], false];

    lbClear (_display displayCtrl IDC_UNIT_LIST);
    (_display displayCtrl IDC_UNIT_COUNT) ctrlSetText "0";
};

private _fnc_addUnit = {
    params ["_display", "_class"];
    private _list = _display displayCtrl IDC_UNIT_LIST;
    if (lbSize _list >= MAX_MEN || {!isClass (configFile >> "CfgVehicles" >> _class)}) exitWith {};
    private _cfg = configFile >> "CfgVehicles" >> _class;
    private _name = getText (_cfg >> "displayName");
    private _i = _list lbAdd _name;
    _list lbSetTooltip [_i, format ["%1\n%2", _name, getText (configFile >> "CfgFactionClasses" >> getText (_cfg >> "faction") >> "displayName")]];
    _list lbSetPicture [_i, [_class] call zen_common_fnc_getVehicleIcon];
    _list lbSetPictureColor [_i, [getNumber (_cfg >> "side")] call BIS_fnc_sideColor];
    _list lbSetData [_i, _class];
    (_display displayCtrl IDC_UNIT_COUNT) ctrlSetText str lbSize _list;
};
_display setVariable [QGVAR(addUnit), _fnc_addUnit];

private _ctrlSide = _display displayCtrl IDC_SIDE;
_ctrlSide ctrlAddEventHandler ["LBSelChanged", _fnc_sideChanged];
_ctrlSide lbSetCurSel _side;
[_ctrlSide, _side] call _fnc_sideChanged;

private _ctrlMode = _display displayCtrl IDC_TREE_MODE;
private _fnc_mode = {
    params ["_ctrl", "_mode"];
    private _display = ctrlParent _ctrl;
    (_display displayCtrl IDC_TREE_GROUPS) ctrlShow (_mode == 0);
    (_display displayCtrl IDC_TREE_UNITS) ctrlShow (_mode == 1);
};
_ctrlMode ctrlAddEventHandler ["ToolBoxSelChanged", _fnc_mode];
_ctrlMode lbSetCurSel _treeMode;
[_ctrlMode, _treeMode] call _fnc_mode;

(_display displayCtrl IDC_TREE_GROUPS) ctrlAddEventHandler ["TreeDblClick", {
    params ["_tree", "_path"];
    if (count _path < 3) exitWith {};
    private _display = ctrlParent _tree;
    {[_display, _x] call (_display getVariable QGVAR(addUnit))} forEach (_tree getVariable [_tree tvData _path, []]);
}];
(_display displayCtrl IDC_TREE_UNITS) ctrlAddEventHandler ["TreeDblClick", {
    params ["_tree", "_path"];
    if (count _path < 3) exitWith {};
    private _display = ctrlParent _tree;
    [_display, _tree tvData _path] call (_display getVariable QGVAR(addUnit));
}];
{[_display, _x] call _fnc_addUnit} forEach _unitList;

// Double-click or Delete takes a man out; the bin empties the list
private _ctrlList = _display displayCtrl IDC_UNIT_LIST;
_ctrlList ctrlAddEventHandler ["LBDblClick", {
    params ["_list", "_i"];
    _list lbDelete _i;
    (ctrlParent _list displayCtrl IDC_UNIT_COUNT) ctrlSetText str lbSize _list;
}];
_ctrlList ctrlAddEventHandler ["KeyDown", {
    params ["_list", "_key"];
    if (_key != 211 || {lbCurSel _list < 0}) exitWith {false}; // 211 = Delete
    _list lbDelete lbCurSel _list;
    (ctrlParent _list displayCtrl IDC_UNIT_COUNT) ctrlSetText str lbSize _list;
    true
}];
(_display displayCtrl IDC_UNIT_CLEAR) ctrlAddEventHandler ["ButtonClick", {
    params ["_ctrl"];
    private _display = ctrlParent _ctrl;
    lbClear (_display displayCtrl IDC_UNIT_LIST);
    (_display displayCtrl IDC_UNIT_COUNT) ctrlSetText "0";
}];

(_display displayCtrl IDC_OK) ctrlAddEventHandler ["ButtonClick", {
    params ["_ctrl"];
    private _display = ctrlParent _ctrl;
    private _list = _display displayCtrl IDC_UNIT_LIST;
    private _men = [];
    for "_i" from 0 to (lbSize _list - 1) do {_men pushBack (_list lbData _i)};
    private _side = lbCurSel (_display displayCtrl IDC_SIDE);
    private _orderIndex = lbCurSel (_display displayCtrl IDC_ORDER);
    private _groupIndex = lbCurSel (_display displayCtrl IDC_GROUPS);
    private _behaviour = lbCurSel (_display displayCtrl IDC_BEHAVIOUR);
    GVAR(guiSaved) = [_side, lbCurSel (_display displayCtrl IDC_TREE_MODE), _men, _orderIndex, _groupIndex, _behaviour];
    if (_men isEqualTo []) exitWith {[objNull, "Nobody picked: double-click groups or men to add them"] call BIS_fnc_showCuratorFeedbackMessage};

    private _id = _display getVariable [QGVAR(lift), -1];
    private _sideNum = [1, 0, 2, 3] select (_side max 0);
    private _order = (_display displayCtrl IDC_ORDER) lbData _orderIndex;
    private _groups = [];
    for "_g" from 0 to (_groupIndex max 0) do {_groups pushBack +_men};
    if (_order == "MOVE") exitWith {
        EGVAR(zeus,pick) = [[], {
            params ["", "_spot", "_args"];
            [QGVAR(reinforce), (_args select [0, 4]) + [_spot, _args select 4]] call CBA_fnc_serverEvent;
        }, [_id, _sideNum, _groups, "MOVE", _behaviour]];
        [objNull, "Now left-click where they should go (right-click to cancel)"] call BIS_fnc_showCuratorFeedbackMessage;
    };
    [QGVAR(reinforce), [_id, _sideNum, _groups, _order, [], _behaviour]] call CBA_fnc_serverEvent;
}];
