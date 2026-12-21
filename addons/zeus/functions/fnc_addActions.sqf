#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Adds the TrueNavMesh entries to the Zeus right-click menu.
 * Select AI and right-click the spot for the order, or right-click the AI themselves
 * and then left-click the spot.
 */
private _root = QGVAR(root);
#define ICON "\a3\ui_f\data\igui\cfg\simpletasks\types\search_ca.paa"

[
    [_root, "TrueNavMesh", ICON, {}, {true}] call zen_context_menu_fnc_createAction,
    [], 54
] call zen_context_menu_fnc_addAction;

private _any = {([_objects, _groups] call FUNC(getGroups)) isNotEqualTo []};

// Orders with no spot
private _order = {
    [[_objects, _groups] call FUNC(getGroups), _args select 0, []] call EFUNC(main,sendOrder);
};
// Orders at a spot: [label prompt, code [groups, spot, args]]
private _atSpot = {
    _args params ["_prompt", "_code", ["_codeArgs", []]];
    [[_objects, _groups] call FUNC(getGroups), _hoveredEntity, _position, _code, _codeArgs, _prompt] call FUNC(withSpot);
};

private _priority = 100;
private _parent = [_root];
private _fnc_add = {
    params ["_name", "_label", "_statement", "_condition", "_args"];
    _priority = _priority - 1;
    [
        [_name, _label, "", _statement, _condition, _args] call zen_context_menu_fnc_createAction,
        _parent, _priority
    ] call zen_context_menu_fnc_addAction;
};
private _fnc_sub = {
    params ["_name", "_label", "_condition", ["_args", []]];
    _parent = [_root];
    [_name, _label, {}, _condition, _args] call _fnc_add;
    _parent = [_root, _name];
};

[QGVAR(makeSmart), "Take over (everywhere, until handed back)", _order, {
    private _all = [_objects, _groups] call FUNC(getGroups);
    _all findIf {!(_x getVariable [QEGVAR(main,smart), false])} != -1
}, ["SMART"]] call _fnc_add;
[QGVAR(makeSmartRadius), "Take over in radius...", {[[_position] call FUNC(clickPos)] call FUNC(smartRadius)}, {true}, []] call _fnc_add;
[QGVAR(orders), "Orders", _any] call _fnc_sub;
[QGVAR(move), "Move here", _atSpot, _any, ["Click where to move", {
    params ["_groups", "_spot"];
    [_groups, "MOVE", [_spot, "WALK"]] call EFUNC(main,sendOrder);
}]] call _fnc_add;
[QGVAR(run), "Run here", _atSpot, _any, ["Click where to run", {
    params ["_groups", "_spot"];
    [_groups, "MOVE", [_spot, "RUN"]] call EFUNC(main,sendOrder);
}]] call _fnc_add;
[QGVAR(hold), "Hold (stay put)", _order, _any, ["HOLD"]] call _fnc_add;
[QGVAR(guide), "Let TrueNavMesh take it again", {
    {_x setVariable [QEGVAR(main,noGuide), nil, true]} forEach ([_objects, _groups] call FUNC(getGroups));
}, {([_objects, _groups] call FUNC(getGroups)) findIf {_x getVariable [QEGVAR(main,noGuide), false]} != -1}, []] call _fnc_add;

// Extras: tactics on top of navigation (they walk the network their own way)
_parent = [_root];
[QGVAR(extras), "Extras", _any] call _fnc_sub;
[QGVAR(clearBuilding), "Clear this building", _atSpot, _any, ["Click the building", {
    params ["_groups", "_spot"];
    private _b = [_spot] call FUNC(buildingAt);
    // Compositions aren't one building: ask for the radius instead.
    if (_b isEqualTo []) exitWith {[_groups, _spot] call FUNC(clearDialog)};
    [_groups, "CLEAR", _b] call EFUNC(main,sendOrder);
}]] call _fnc_add;
[QGVAR(clearArea), "Clear area...", _atSpot, _any, ["Click the middle of the area", {
    params ["_groups", "_spot"];
    [_groups, _spot] call FUNC(clearDialog);
}]] call _fnc_add;
[QGVAR(patrol), "Patrol area...", _atSpot, _any, ["Click the middle of the patrol area", {
    params ["_groups", "_spot"];
    ["Patrol area", "The group keeps sweeping rooms inside this radius at random.", 25, _groups, _spot, "PATROL"] call FUNC(radiusDialog);
}]] call _fnc_add;
[QGVAR(hunt), "Hunt nearest enemy", _order, _any, ["HUNT"]] call _fnc_add;
[QGVAR(breachSquad), "Make breaching squad", _order, {
    ([_objects, _groups] call FUNC(getGroups)) findIf {!(_x getVariable [QEGVAR(main,breachSquad), false])} != -1
}, ["BREACHSQUAD"]] call _fnc_add;
[QGVAR(unbreachSquad), "Stop being a breaching squad", _order, {
    ([_objects, _groups] call FUNC(getGroups)) findIf {_x getVariable [QEGVAR(main,breachSquad), false]} != -1
}, ["UNBREACHSQUAD"]] call _fnc_add;
_parent = [_root];
// Hand back: its own AI from now on, also inside walk networks (until taken again).
[QGVAR(normal), "Hand back to its own AI", {
    private _all = [_objects, _groups] call FUNC(getGroups);
    {_x setVariable [QEGVAR(main,noGuide), true, true]} forEach _all;
    [_all select {_x getVariable [QEGVAR(main,smart), false]}, "NORMAL", []] call EFUNC(main,sendOrder);
}, {([_objects, _groups] call FUNC(getGroups)) findIf {!(_x getVariable [QEGVAR(main,noGuide), false])} != -1}, []] call _fnc_add;
[QGVAR(network), "Walk network", {true}] call _fnc_sub;

[QGVAR(scan), "Scan area here...", {[[_position] call FUNC(clickPos)] call FUNC(scanDialog)}, {true}, []] call _fnc_add;
[QGVAR(link), "Link from here to... (manual path)", {
    // For openings the scan missed (odd modded doors, hatches): right-click one side,
    // then left-click the other. The AI may then walk (and open any door) between them.
    GVAR(pick) = [[], {
        params ["", "_spot", "_from"];
        [QEGVAR(main,addLink), [_from, _spot]] call CBA_fnc_serverEvent;
    }, [_position] call FUNC(clickPos)];
    [objNull, "Click the other end of the link (right-click to cancel)"] call BIS_fnc_showCuratorFeedbackMessage;
}, {true}, []] call _fnc_add;
[QGVAR(forget), "Forget walk network here", {
    [QEGVAR(main,forget), [[_position] call FUNC(clickPos)]] call CBA_fnc_serverEvent;
}, {true}, []] call _fnc_add;
// Props the AI may blow when there's no other way through
private _fnc_props = {
    private _list = _objects select {!(_x isKindOf "AllVehicles")};
    if (_list isEqualTo [] && {!isNull _hoveredEntity} && {_hoveredEntity isEqualType objNull} && {!(_hoveredEntity isKindOf "AllVehicles")}) then {
        _list = [_hoveredEntity];
    };
    _list
};
_parent = [_root, QGVAR(network)];
[QGVAR(props), "This prop", {}, {(call _args) isNotEqualTo []}, _fnc_props] call _fnc_add;
_parent = [_root, QGVAR(network), QGVAR(props)];
[QGVAR(markDoor), "Mark as door (whole type)", {
    [QEGVAR(main,markDoor), [call _args]] call CBA_fnc_serverEvent;
}, {(call _args) isNotEqualTo []}, _fnc_props] call _fnc_add;
[QGVAR(unmarkDoor), "Not a door (whole type)", {
    [QEGVAR(main,markDoor), [call _args, false]] call CBA_fnc_serverEvent;
}, {(call _args) isNotEqualTo []}, _fnc_props] call _fnc_add;
[QGVAR(noWalk), "Don't walk on this (whole type)", {
    [QEGVAR(main,markNoWalk), [call _args]] call CBA_fnc_serverEvent;
}, {(call _args) isNotEqualTo []}, _fnc_props] call _fnc_add;
[QGVAR(markBreach), "Mark breachable", {
    [QEGVAR(main,markBreach), [call _args, true]] call CBA_fnc_serverEvent;
}, {(call _args) isNotEqualTo []}, _fnc_props] call _fnc_add;
[QGVAR(unmarkBreach), "Unmark breachable", {
    [QEGVAR(main,markBreach), [call _args, false]] call CBA_fnc_serverEvent;
}, {(call _args) findIf {_x getVariable [QEGVAR(main,breachable), false]} != -1}, _fnc_props] call _fnc_add;
_parent = [_root, QGVAR(network)];
[QGVAR(showNet), "Show / hide walk network", {call FUNC(toggleNetwork)}, {true}, []] call _fnc_add;
