#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Server: sends reinforcements down a grav lift. They appear at the top of the beam one
 * after another, float down it, and the moment each one lands he's switched on: he learns
 * every enemy his side already knows about (so he can engage far targets straight away),
 * steps off the pad, and is normal AI from then on (vanilla, LAMBS, Webknight...; guided
 * through walk networks by TrueNavMesh like anyone else). Once the whole group is down it
 * gets its order: hold by the beam, seek and destroy nearby, or move to a spot.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 * 1: Side number (0 east, 1 west, 2 independent, 3 civilian) <NUMBER>
 * 2: Groups: an array of class name arrays, one per group <ARRAY>
 * 3: Order: "HOLD", "SAD" or "MOVE" <STRING>
 * 4: Move to (ASL, for "MOVE") <ARRAY> (default: [])
 * 5: Behaviour once down: 0 as they are, 1 relaxed, 2 cautious, 3 combat <NUMBER> (default: 0)
 */
params ["_id", "_sideNum", "_groups", ["_order", "HOLD"], ["_movePos", []], ["_behaviour", 0]];
if (!isServer) exitWith {};

private _lift = GVAR(lifts) getOrDefault [_id, createHashMap];
if (count _lift == 0) exitWith {["Grav lift: that lift is gone"] call EFUNC(main,feedback)};
private _side = [east, west, independent, civilian] select (_sideNum max 0 min 3);
private _pad = _lift get "pad";
private _exit = _lift get "exit";
private _radius = _lift get "radius";
// They come down the beam to its low end
private _low = [_exit, _pad] select ((_pad select 2) < (_exit select 2));
private _high = [_pad, _exit] select ((_pad select 2) < (_exit select 2));
private _tall = _lift get "height";
if (_tall <= 0) then {_tall = (_high select 2) - (_low select 2)};
_tall = _tall max 4 min 150;
// Out of the beam: the way the exit faces when they land at the exit, else away from the exit
private _outDir = if (_low isEqualTo _exit) then {_lift get "dir"} else {_exit getDir _pad};
if ((_exit distance2D _pad) < 1 && {_low isNotEqualTo _exit}) then {_outDir = random 360};

private _delay = 0;
{
    private _classes = _x select {isClass (configFile >> "CfgVehicles" >> _x)};
    if (_classes isEqualTo []) then {continue};
    private _grp = createGroup [_side, true];
    _grp setVariable [QGVAR(pending), count _classes];
    _grp setVariable [QGVAR(liftId), _id];
    {
        private _n = _forEachIndex;
        [{
            params ["_grp", "_class", "_n", "_count", "_low", "_tall", "_radius", "_outDir", "_order", "_movePos", "_behaviour"];
            // A little spread so they don't land on each other's heads
            private _a = _n * 137.5;
            private _land = _low vectorAdd [sin _a * _radius * 0.45 * (sqrt ((_n + 1) / (_count max 1))), cos _a * _radius * 0.45 * (sqrt ((_n + 1) / (_count max 1))), 0];
            // Onto the pad's real surface (a prop or deck), whatever is right there
            private _hits = lineIntersectsSurfaces [_land vectorAdd [0, 0, 2.5], _land vectorAdd [0, 0, -3], objNull, objNull, true, 1, "GEOM", "VIEW"];
            if (_hits isNotEqualTo []) then {_land set [2, ((_hits select 0) select 0) select 2]};
            private _top = _land vectorAdd [0, 0, _tall];
            private _unit = _grp createUnit [_class, ASLToAGL _top, [], 0, "CAN_COLLIDE"];
            _unit setPosASL _top;
            _unit setDir _outDir;
            _unit disableAI "MOVE";
            _unit disableAI "PATH";
            private _time = (_tall / 8) max 2 min 10;
            _unit setVariable [QGVAR(busy), CBA_missionTime + _time + 6];
            // The lift leaves him alone until he has stepped off its pad (or 60 s)
            _unit setVariable [QGVAR(skipLift), _grp getVariable QGVAR(liftId)];
            _unit setVariable [QGVAR(skipUntil), CBA_missionTime + _time + 60];
            _unit setVariable [QEGVAR(main,teleportUntil), CBA_missionTime + _time + 3, true];
            {_x addCuratorEditableObjects [[_unit], true]} forEach allCurators;
            [[_unit, _time, false], FUNC(carryFx)] remoteExec ["call", 0];

            // Float down the beam
            [{
                params ["_args", "_handle"];
                _args params ["_unit", "_top", "_land", "_time", "_t0", "_grp", "_n", "_outDir", "_order", "_movePos", "_low", "_radius", "_behaviour"];
                if (!alive _unit) exitWith {[_handle] call CBA_fnc_removePerFrameHandler};
                private _k = ((CBA_missionTime - _t0) / _time) min 1;
                _unit setVelocity [0, 0, 0];
                _unit setPosASL (_land vectorAdd [0, 0, ((_top select 2) - (_land select 2)) * (1 - _k * _k * (3 - 2 * _k)) + 0.05]);
                if (_k < 1) exitWith {};
                [_handle] call CBA_fnc_removePerFrameHandler;

                // Landed: switch on, learn what his side knows, step off the pad.
                _unit enableAI "MOVE";
                _unit enableAI "PATH";
                private _side = side _grp;
                private _known = [];
                {
                    if (alive _x && {[_side, side group _x] call BIS_fnc_sideIsEnemy} && {(_side knowsAbout _x) > 0.5}) then {_known pushBack _x};
                } forEach (allUnits select {(_x distance _unit) < 1200});
                {_grp reveal [_x, 2.5 min ((_side knowsAbout _x) max 1.5)]} forEach _known;
                if (_known isNotEqualTo []) then {_grp setBehaviourStrong "COMBAT"; _grp setCombatMode "RED"};
                private _out = _low getPos [_radius + 2.5 + (_n % 3), _outDir + (_n % 5 - 2) * 25];
                _out set [2, _low select 2];
                _unit doMove (ASLToAGL _out);

                // Whole group down: its order
                private _left = (_grp getVariable [QGVAR(pending), 1]) - 1;
                _grp setVariable [QGVAR(pending), _left];
                if (_left > 0) exitWith {};
                [{
                    params ["_grp", "_order", "_movePos", "_low", "_outDir", "_radius", "_behaviour"];
                    if ((units _grp) findIf {alive _x} == -1) exitWith {};
                    {deleteWaypoint [_grp, 0]} forEach (waypoints _grp);
                    private _ldr = leader _grp;
                    // On the beam's own floor (it may be the deck of a ship, not the terrain)
                    private _fnc_floor = {private _p = _low getPos _this; _p set [2, _low select 2]; ASLToAGL _p};
                    private _wpPos = switch (_order) do {
                        case "MOVE": {ASLToAGL _movePos};
                        case "SAD": {
                            private _en = _ldr findNearestEnemy _ldr;
                            if (isNull _en || {(_en distance _ldr) > 400}) then {[40, _outDir] call _fnc_floor} else {ASLToAGL getPosASL _en}
                        };
                        default {[_radius + 6, _outDir] call _fnc_floor};
                    };
                    private _wp = _grp addWaypoint [_wpPos, 0];
                    _wp setWaypointType (["HOLD", "SAD", "MOVE"] select ((["HOLD", "SAD", "MOVE"] find _order) max 0));
                    if (_order == "MOVE") then {_wp setWaypointSpeed "FULL"};
                    // Already fighting: they stay in combat whatever was asked
                    if (_behaviour > 0 && {behaviour _ldr != "COMBAT"}) then {_wp setWaypointBehaviour (["SAFE", "AWARE", "COMBAT"] select (_behaviour - 1))};
                    _grp setCurrentWaypoint _wp;
                    {_x doFollow leader _grp} forEach units _grp;
                }, [_grp, _order, _movePos, _low, _outDir, _radius, _behaviour], 1] call CBA_fnc_waitAndExecute;
            }, 0, [_unit, _top, _land, _time, CBA_missionTime, _grp, _n, _outDir, _order, _movePos, _low, _radius, _behaviour]] call CBA_fnc_addPerFrameHandler;
        }, [_grp, _x, _n, count _classes, _low, _tall, _radius, _outDir, _order, _movePos, _behaviour], _delay] call CBA_fnc_waitAndExecute;
        _delay = _delay + 0.7;
    } forEach _classes;
    _delay = _delay + 1;
} forEach _groups;
[format ["Grav lift: sending down %1 men in %2 group(s)", count flatten _groups, count _groups]] call EFUNC(main,feedback);
