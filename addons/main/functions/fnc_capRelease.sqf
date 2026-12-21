#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Lets go of men held in place by the walked men cap (their pathing is off, see guideTick)
 * when nothing holds them any more: handed back to their own AI, off the walk networks or
 * the network forgotten, in a vehicle, or in a player's squad.
 *
 * Arguments:
 * 0: Group to let go now, whatever its state <GROUP> (default: grpNull = check everyone)
 */
params [["_only", grpNull]];

private _checked = createHashMap; // group -> still held
GVAR(capMen) = GVAR(capMen) select {
    private _unit = _x;
    private _group = group _unit;
    if (!alive _unit || {isNull _group}) exitWith {false};
    private _hold = _checked getOrDefaultCall [hashValue _group, {
        private _men = units _group;
        private _keep = _group != _only
            && {_group getVariable [QGVAR(capHeld), false]}
            && {isNil {_group getVariable QGVAR(state)}}
            && {!(_group getVariable [QGVAR(noGuide), false])}
            && {_men findIf {isPlayer _x || {!isNull objectParent _x}} == -1}
            && {[getPosASL leader _group] call FUNC(onMesh)};
        if (!_keep && {_group getVariable [QGVAR(capHeld), false]}) then {
            _group setVariable [QGVAR(capHeld), nil];
            _group setVariable [QGVAR(guided), nil, true];
            ["frozen", ["%1 let go by the cap: pathing on (%2)", groupId _group, ["nothing holds it any more", "there's room, walked now"] select (_group == _only)]] call FUNC(debugLog);
        };
        _keep
    }, true];
    // (A man TrueNavMesh walks now keeps his pathing off: that's how he's walked.)
    if (!_hold && {isNil {_unit getVariable QGVAR(state)}}) then {
        _unit enableAI "PATH";
        if (local _unit && {_unit != leader _group}) then {_unit doFollow leader _group};
    };
    _hold
};
