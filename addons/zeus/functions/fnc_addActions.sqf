#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Adds the Smart AI entries to the Zeus right-click menu.
 * Select AI units or groups, right-click a spot, and give the order there.
 */
private _root = QGVAR(root);
#define ICON "\a3\ui_f\data\igui\cfg\simpletasks\types\search_ca.paa"

[
    [_root, "Smart AI", ICON, {}, {true}] call zen_context_menu_fnc_createAction,
    [], 54
] call zen_context_menu_fnc_addAction;

private _any = {([_objects, _groups] call FUNC(getGroups)) isNotEqualTo []};
private _smart = {([_objects, _groups, true] call FUNC(getGroups)) isNotEqualTo []};
private _order = {
    _args params ["_task", "_send"];
    private _position = [_position] call FUNC(clickPos);
    private _all = [_objects, _groups] call FUNC(getGroups);
    private _orderArgs = switch (_send) do {
        case "walk": {[_position, "WALK"]};
        case "run": {[_position, "RUN"]};
        default {[]};
    };
    [_all, _task, _orderArgs] call EFUNC(main,sendOrder);
};

private _priority = 100;
private _fnc_add = {
    params ["_name", "_label", "_statement", "_condition", "_args"];
    _priority = _priority - 1;
    [
        [_name, _label, "", _statement, _condition, _args] call zen_context_menu_fnc_createAction,
        [_root], _priority
    ] call zen_context_menu_fnc_addAction;
};

[QGVAR(makeSmart), "Make smart", _order, {
    private _all = [_objects, _groups] call FUNC(getGroups);
    _all findIf {!(_x getVariable [QEGVAR(main,smart), false])} != -1
}, ["SMART", "none"]] call _fnc_add;
[QGVAR(move), "Move here", _order, _any, ["MOVE", "walk"]] call _fnc_add;
[QGVAR(run), "Run here", _order, _any, ["MOVE", "run"]] call _fnc_add;
[QGVAR(clearBuilding), "Clear this building", {
    private _all = [_objects, _groups] call FUNC(getGroups);
    private _position = [_position] call FUNC(clickPos);
    private _b = [_position] call FUNC(buildingAt);
    // Compositions aren't one building: ask for the radius instead.
    if (_b isEqualTo []) exitWith {[_all, _position] call FUNC(clearDialog)};
    [_all, "CLEAR", _b] call EFUNC(main,sendOrder);
}, _any, []] call _fnc_add;
[QGVAR(clearArea), "Clear area...", {
    [[_objects, _groups] call FUNC(getGroups), [_position] call FUNC(clickPos)] call FUNC(clearDialog);
}, _any, []] call _fnc_add;
[QGVAR(patrol), "Patrol area...", {
    ["Patrol area", "The group keeps sweeping rooms inside this radius at random, and reacts to contact.", 25,
        [_objects, _groups] call FUNC(getGroups), [_position] call FUNC(clickPos), "PATROL"] call FUNC(radiusDialog);
}, _any, []] call _fnc_add;
[QGVAR(hunt), "Hunt nearest enemy", _order, _any, ["HUNT", "none"]] call _fnc_add;
[QGVAR(leash), "Leash here...", {
    ["Leash", "The group won't chase or search beyond this radius. Your own orders can still send it anywhere.", 30,
        [_objects, _groups] call FUNC(getGroups), [_position] call FUNC(clickPos), "LEASH"] call FUNC(radiusDialog);
}, _any, []] call _fnc_add;
[QGVAR(unleash), "Remove leash", _order, {
    ([_objects, _groups, true] call FUNC(getGroups)) findIf {
        ((_x getVariable [QEGVAR(main,leash), []]) isNotEqualTo [])
    } != -1
}, ["UNLEASH", "none"]] call _fnc_add;
[QGVAR(hold), "Hold", _order, _smart, ["HOLD", "none"]] call _fnc_add;
[QGVAR(normal), "Back to normal AI", _order, _smart, ["NORMAL", "none"]] call _fnc_add;

[QGVAR(scan), "Scan area here...", {[[_position] call FUNC(clickPos)] call FUNC(scanDialog)}, {true}, []] call _fnc_add;
[QGVAR(forget), "Forget walk network here", {
    [QEGVAR(main,forget), [[_position] call FUNC(clickPos)]] call CBA_fnc_serverEvent;
}, {true}, []] call _fnc_add;
[QGVAR(showNet), "Show / hide walk network", {call FUNC(toggleNetwork)}, {true}, []] call _fnc_add;
