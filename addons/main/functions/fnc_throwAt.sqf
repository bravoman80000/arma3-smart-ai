#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A checked grenade throw. Only thrown if:
 *  - there's a clear path through the air to the spot (three speeds are tried);
 *  - no friendly is close to that path;
 *  - no friendly (nor he himself) is in the blast at the spot, stands about to walk into it,
 *    or belongs to a team on its way there. Behind a wall from it, more than 4 m off, is fine.
 * Until it goes off, friendlies TrueNavMesh walks don't go near it (nadeAhead).
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Spots on the floor ASL, best first <ARRAY>
 * 3: What for (debug log) <STRING>
 *
 * Return Value:
 * Throwing <BOOL>
 */
params ["_unit", "_u", "_spots", "_what"];

private _now = CBA_missionTime;
if (isNil QGVAR(nadeMags) || {!isNull objectParent _unit} || {(_u getOrDefault ["act", []]) isNotEqualTo []} || {_now < (_u getOrDefault ["throwUntil", -1])}) exitWith {false};
private _held = _unit getVariable [QGVAR(nadesHeld), []];
private _all = (_held + magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
if (_all isEqualTo []) exitWith {false};
// A flashbang first, else a frag.
private _flashes = _all select {(GVAR(nadeMags) get toLowerANSI _x) select 0};
private _frags = _all - _flashes;

private _side = side group _unit;
private _hand = (getPosASL _unit) vectorAdd [0, 0, [1.6, 1.1] select (stance _unit == "CROUCH")];
private _why = "no clear path through the air";
private _plan = [];
{
    private _mag = _x;
    (GVAR(nadeMags) get toLowerANSI _mag) params ["_flash", "_muzzle", "_range"];
    // (Frags wound well past the blast itself, more so with ACE's fragments. A flashbang only
    // has to land away from them.)
    private _radius = if (_flash) then {4} else {(_range * 2) max 12 min 18};
    {
        if (_plan isNotEqualTo []) exitWith {};
        private _spot = _x;
        // (Down to the floor: where he's thought to be can be chest high.)
        private _floor = [_spot vectorAdd [0, 0, 0.8], _spot vectorAdd [0, 0, -2], 1] call FUNC(rayHits);
        if (_floor isNotEqualTo []) then {_spot = (_floor select 0) select 0};
        private _d = _hand distance _spot;
        if (_d > 32 || {_d < 3}) then {_why = "too near or too far"; continue};
        // 1. Friendlies in the blast, or about to be.
        private _chest = _spot vectorAdd [0, 0, 0.4];
        private _friend = objNull;
        {
            if (isNull _friend && {alive _x} && {(_side getFriend side group _x) >= 0.6}) then {
                private _p = getPosASL _x;
                private _near = _p distance _spot;
                private _soon = (_p vectorAdd ((velocity _x) vectorMultiply 3)) distance _spot;
                if ((_near min _soon) < 4 || {(_near min _soon) < _radius && {([_chest, aimPos _x] call FUNC(rayHits)) isEqualTo []}}) then {_friend = _x};
            };
        } forEach ((ASLToAGL _spot) nearEntities ["CAManBase", _radius + 15]);
        if (!isNull _friend) then {_why = format ["%1 is too close to the spot", [_friend, "he himself"] select (_friend == _unit)]; continue};
        private _team = GVAR(teams) findIf {
            !isNull _x && {side _x == _side} && {_x != group _unit} && {
                private _to = (_x getVariable [QGVAR(team), createHashMap]) getOrDefault ["sent", []];
                _to isNotEqualTo [] && {(_to distance _spot) < _radius} && {((getPosASL leader _x) distance _spot) < _radius + 20}
                    && {((_x getVariable [QGVAR(state), createHashMap]) getOrDefault ["task", ""]) == "MOVE"}
            }
        };
        if (_team != -1) then {_why = format ["%1 is on its way there", groupId (GVAR(teams) select _team)]; continue};
        // 2. The way through the air. It's aimed short: it bounces on.
        {
            if (_plan isNotEqualTo []) exitWith {};
            private _speed = _x;
            private _flat = _hand distance2D _spot;
            private _short = (_speed * 0.12) min (_flat * 0.2);
            private _land = (_spot vectorAdd [0, 0, 0.1]) vectorAdd ((vectorNormalized [(_hand select 0) - (_spot select 0), (_hand select 1) - (_spot select 1), 0]) vectorMultiply _short);
            private _time = ((_flat - _short) / _speed) max 0.35;
            private _v = ((_land vectorDiff _hand) vectorMultiply (1 / _time)) vectorAdd [0, 0, 4.9 * _time];
            private _from = _hand;
            private _clear = true;
            for "_k" from 1 to 6 do {
                if (_clear) then {
                    private _tt = _time * _k / 6;
                    private _to = (_hand vectorAdd (_v vectorMultiply _tt)) vectorAdd [0, 0, (-4.9 * _tt * _tt) + ([0, 0.2] select (_k == 6))];
                    if (([_from, _to] call FUNC(rayHits)) isNotEqualTo []) then {_clear = false};
                    _from = _to;
                };
            };
            if (_clear) then {
                if ([_unit, _land vectorAdd [0, 0, 1.2], 1.2] call FUNC(friendsOnLine)) exitWith {_why = "friendlies in the way"};
                _plan = [_mag, _muzzle, _flash, _radius, _spot, _land, _time];
            };
        } forEach [10, 14, 18];
    } forEach _spots;
} forEach ((_flashes select [0, 1]) + (_frags select [0, 1]));

if (_plan isEqualTo []) exitWith {
    if (_now >= (_u getOrDefault ["nextNoThrow", 0])) then {
        _u set ["nextNoThrow", _now + 5];
        ["nade", ["%1 doesn't throw (%2): %3", _unit, _what, _why]] call FUNC(debugLog);
    };
    false
};
_plan params ["_mag", "_muzzle", "_flash", "_radius", "_spot", "_land", "_time"];

[_unit, _u] call FUNC(stand);
// Out of a lean first: its pose would cut the throw off.
private _pk = _u getOrDefault ["peek", []];
if (_pk isNotEqualTo []) then {
    _u set ["peek", []];
    _unit playMoveNow (_pk select 1);
    ["lean", ["%1 comes out of his lean to throw", _unit]] call FUNC(debugLog);
};
_u set ["edge", []];
_u set ["nextPeek", _now + 3];
// This one comes out of the held-back ones.
private _i = _held find _mag;
if (_i != -1) then {
    _held = +_held;
    _held deleteAt _i;
    _unit setVariable [QGVAR(nadesHeld), _held];
    _unit addMagazine _mag;
};
// (Counted from now: nobody else in the team or at this contact starts one meanwhile.)
group _unit setVariable [QGVAR(nadeT), _now];
GVAR(sideNades) pushBack [_side, getPosASL _unit, _now];
private _live = [_side, _spot, _radius, _now + 3.5, objNull, false];
GVAR(liveNades) pushBack _live;
_u set ["throwUntil", _now + 3];
_u set ["throwPlan", [_land, _time, _live]];
_u set ["pauseUntil", (_u getOrDefault ["pauseUntil", 0]) max (_now + 2.2)];
_unit setDir (_unit getDir _spot);
_unit doWatch (ASLToAGL (_spot vectorAdd [0, 0, 0.5]));
_unit enableAI "ANIM";
// A moment to turn, then throw (the game's own throw: mods' grenade scripts, like ACE's
// flashbang, see it as a normal throw).
[{
    params ["_unit", "_muzzle"];
    if (alive _unit) then {_unit forceWeaponFire [_muzzle, _muzzle]};
}, [_unit, _muzzle], 0.4] call CBA_fnc_waitAndExecute;
["nade", ["%1 (%2) throws a %3 (%4), %5: at %6, %7 m away, keeping %8 m clear", _unit, groupId group _unit, ["frag", "flashbang"] select _flash, _mag, _what, _spot apply {round _x}, round (_unit distance (ASLToAGL _spot)), _radius]] call FUNC(debugLog);
[{
    params ["_unit", "_live"];
    if !(_live select 5) then {["nade", ["%1: the planned grenade never left his hand", _unit]] call FUNC(debugLog)};
}, [_unit, _live], 3.6] call CBA_fnc_waitAndExecute;
true
