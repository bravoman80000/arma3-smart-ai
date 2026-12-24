#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server: makes a grav lift. Its beam shows on every player's machine (also those
 * without the mod), and the AI may route through it.
 *
 * Arguments:
 * 0: Pad (where the beam starts) ASL <ARRAY>
 * 1: Exit ASL <ARRAY>
 * 2: Facing at the exit <NUMBER>
 * 3: Beam radius <NUMBER> (default: 2)
 * 4: Lift time <NUMBER> (default: 3)
 * 5: Carries vehicles <BOOL> (default: false)
 * 6: AI may use it <BOOL> (default: true)
 * 7: Object the lift belongs to: when it's deleted, the lift goes too <OBJECT> (default: objNull)
 * 8: Effects shown: [haze, sparks, lights, hum] <ARRAY> (default: all)
 * 9: Beam height (m), 0 = up to the exit <NUMBER> (default: 0)
 * 10: Players can use it <BOOL> (default: false)
 *
 * Return Value:
 * Lift id <NUMBER>
 */
params ["_pad", "_exit", ["_dir", 0], ["_radius", 2], ["_time", 3], ["_vehicles", false], ["_ai", true], ["_owner", objNull], ["_fx", [true, true, true, true]], ["_height", 0], ["_players", false]];
if (!isServer) exitWith {-1};

// Onto the real surface there (a pad prop, a deck), not the terrain or air near it
private _fnc_snap = {
    params ["_p"];
    private _hits = lineIntersectsSurfaces [_p vectorAdd [0, 0, 2.5], _p vectorAdd [0, 0, -3], objNull, objNull, true, 1, "GEOM", "VIEW"];
    if (_hits isEqualTo []) then {_p} else {
        private _z = ((_hits select 0) select 0) select 2;
        [_p select 0, _p select 1, _z max ((getTerrainHeightASL _p) min _z)]
    }
};
_pad = [_pad] call _fnc_snap;
_exit = [_exit] call _fnc_snap;

private _id = GVAR(nextId);
GVAR(nextId) = _id + 1;
// The AI's routes need an object that lives as long as the lift.
if (isNull _owner) then {
    private _grp = createGroup [sideLogic, true];
    _owner = _grp createUnit ["Logic", ASLToAGL _pad, [], 0, "CAN_COLLIDE"];
    _owner setPosASL _pad;
    _owner setVariable [QGVAR(made), true];
};
private _lift = createHashMapFromArray [
    ["id", _id], ["pad", _pad], ["exit", _exit], ["dir", _dir], ["radius", _radius], ["time", _time],
    ["vehicles", _vehicles], ["ai", _ai], ["on", true], ["owner", _owner], ["fx", _fx], ["height", _height], ["players", _players]
];
GVAR(lifts) set [_id, _lift];
[_id] call FUNC(refresh);

if (GVAR(pfh) < 0) then {GVAR(pfh) = [LINKFUNC(tick), 0.2] call CBA_fnc_addPerFrameHandler};
diag_log format ["[TrueNavMesh] Grav lift %1: pad ASL %2 -> exit ASL %3 (%4)", _id, _pad, _exit, ["down", "up"] select ((_exit select 2) > (_pad select 2))];
_id
