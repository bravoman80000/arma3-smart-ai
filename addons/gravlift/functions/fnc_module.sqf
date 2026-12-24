#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Grav Lift module (server, mission start): sets up the lift toward the synced exit
 * (a Grav Lift Exit module, or any object).
 *
 * Arguments:
 * 0: Module <OBJECT>
 */
params ["_logic"];
if (!isServer) exitWith {};

// Wait a moment: attribute values and synced objects are all in place then.
[{
    params ["_logic"];
    private _fnc_pos = {
        params ["_obj"];
        private _p = getPosASL _obj;
        private _atl = _obj getVariable [QGVAR(atl), ""];
        if (_atl isEqualType "" && {_atl != ""}) then {
            _p set [2, getTerrainHeightASL _p + parseNumber _atl];
        };
        _p
    };
    private _exits = (synchronizedObjects _logic) select {typeOf _x != QGVAR(module)};
    private _exit = _exits param [(_exits findIf {typeOf _x == QGVAR(exit)}) max 0, objNull];
    if (isNull _exit) exitWith {
        ["Grav Lift: not synced to a Grav Lift Exit, so it does nothing"] call EFUNC(main,feedback);
        diag_log format ["[TrueNavMesh] Grav lift %1 has no exit synced", _logic];
    };
    private _exitPos = if (typeOf _exit == QGVAR(exit)) then {[_exit] call _fnc_pos} else {getPosASL _exit};
    diag_log format ["[TrueNavMesh] Grav lift module %1: stored height %2 (now ATL %3), exit %4: stored height %5 (now ATL %6)",
        _logic, str (_logic getVariable [QGVAR(atl), ""]), round ((getPosATL _logic) select 2),
        _exit, str (_exit getVariable [QGVAR(atl), ""]), round ((getPosATL _exit) select 2)];
    [
        [_logic] call _fnc_pos, _exitPos, getDir _exit,
        (_logic getVariable [QGVAR(radius), 2]) max 0.5 min 10,
        (_logic getVariable [QGVAR(time), 3]) max 0.5 min 20,
        _logic getVariable [QGVAR(vehicles), false],
        _logic getVariable [QGVAR(ai), true],
        _logic,
        [
            _logic getVariable [QGVAR(haze), true],
            _logic getVariable [QGVAR(sparks), true],
            _logic getVariable [QGVAR(lights), true],
            _logic getVariable [QGVAR(humOn), true]
        ],
        (_logic getVariable [QGVAR(height), 0]) max 0 min 150,
        _logic getVariable [QGVAR(players), false]
    ] call FUNC(add);
}, [_logic], 1] call CBA_fnc_waitAndExecute;
true
