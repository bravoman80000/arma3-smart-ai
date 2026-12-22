#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A checked grenade throw. Only thrown if:
 *  - there's a clear path through the air to the spot. A flat, direct toss if at all possible,
 *    a higher one only if something low is in the way;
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
        // (A flat toss skids on: up to 4 m further counts as well, or up to the wall there.)
        private _chest = _spot vectorAdd [0, 0, 0.4];
        private _on = _chest vectorAdd ((vectorNormalized [(_spot select 0) - (_hand select 0), (_spot select 1) - (_hand select 1), 0]) vectorMultiply 4);
        private _wall = [_chest, _on, 1] call FUNC(rayHits);
        if (_wall isNotEqualTo []) then {_on = _chest vectorAdd (((((_wall select 0) select 0) vectorDiff _chest)) vectorMultiply 0.8)};
        private _friend = objNull;
        {
            if (isNull _friend && {alive _x} && {(_side getFriend side group _x) >= 0.6}) then {
                private _p = getPosASL _x;
                private _then = _p vectorAdd ((velocity _x) vectorMultiply 3);
                private _aim = aimPos _x;
                if ([_chest, _on] findIf {
                    private _near = (_p distance _x) min (_then distance _x);
                    _near < 4 || {_near < _radius && {([_x, _aim] call FUNC(rayHits)) isEqualTo []}}
                } != -1) then {_friend = _x};
            };
        } forEach ((ASLToAGL _spot) nearEntities ["CAManBase", _radius + 19]);
        if (!isNull _friend) then {_why = format ["%1 is too close to the spot", [_friend, "he himself"] select (_friend == _unit)]; continue};
        private _team = GVAR(teams) findIf {
            !isNull _x && {side _x == _side} && {_x != group _unit} && {
                private _to = (_x getVariable [QGVAR(team), createHashMap]) getOrDefault ["sent", []];
                _to isNotEqualTo [] && {(_to distance _spot) < _radius} && {((getPosASL leader _x) distance _spot) < _radius + 20}
                    && {((_x getVariable [QGVAR(state), createHashMap]) getOrDefault ["task", ""]) == "MOVE"}
            }
        };
        if (_team != -1) then {_why = format ["%1 is on its way there", groupId (GVAR(teams) select _team)]; continue};
        // 2. The way through the air, flattest first. It's aimed short: it bounces on.
        // (In the air for 0.7 s or less it rises about half a metre; 22 m/s is a hard throw.)
        private _hard = ((_hand distance2D _spot) / 0.7) max 8 min 22;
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
                if (!isNull ([_unit, _land vectorAdd [0, 0, 1.2], 1.2] call FUNC(friendsOnLine))) exitWith {_why = "friendlies in the way"};
                _plan = [_mag, _muzzle, _flash, _radius, _spot, _land, _time, _speed];
            };
        } forEach [_hard, _hard * 0.75, _hard * 0.5];
    } forEach _spots;
} forEach ((_flashes select [0, 1]) + (_frags select [0, 1]));

if (_plan isEqualTo []) exitWith {
    if (_now >= (_u getOrDefault ["nextNoThrow", 0])) then {
        _u set ["nextNoThrow", _now + 5];
        ["nade", ["%1 doesn't throw (%2): %3", _unit, _what, _why]] call FUNC(debugLog);
    };
    false
};
_plan params ["_mag", "_muzzle", "_flash", "_radius", "_spot", "_land", "_time", "_speed"];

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
private _live = [_side, _spot, _radius, _now + 4.5, objNull, false]; // (nadeAhead)
GVAR(liveNades) pushBack _live;
_u set ["throwUntil", _now + 4];
_unit setVariable [QGVAR(lastThrow), [_spot, _now]];
_u set ["throwPlan", [_land, _time, _live]];
_u set ["pauseUntil", (_u getOrDefault ["pauseUntil", 0]) max (_now + 3)];
_unit setDir (_unit getDir _spot);
_unit doWatch (ASLToAGL (_spot vectorAdd [0, 0, 0.5]));
_unit enableAI "ANIM";
// A moment to turn, then throw (the game's own throw: mods' grenade scripts, like ACE's
// flashbang, see it as a normal throw). It doesn't always happen: one more try with every
// muzzle that takes this grenade, then it's thrown for him.
[{
    params ["_unit", "_muzzle"];
    if (alive _unit && {!([_unit] call FUNC(handsOff))}) then {_unit forceWeaponFire [_muzzle, _muzzle]};
}, [_unit, _muzzle], 0.4] call CBA_fnc_waitAndExecute;
[{
    params ["_unit", "_live", "_mag"];
    if (_live select 5 || {!alive _unit} || {[_unit] call FUNC(handsOff)}) exitWith {};
    private _muzzles = (GVAR(nadeMags) get toLowerANSI _mag) select 3;
    ["nade", ["%1: not thrown yet, trying again (%2 of them on him, ready to throw %3, muzzles %4, pose %5)", _unit, {_x == _mag} count magazines _unit, currentThrowable _unit, _muzzles, animationState _unit]] call FUNC(debugLog);
    {_unit forceWeaponFire [_x, _x]} forEach _muzzles;
}, [_unit, _live, _mag], 1.5] call CBA_fnc_waitAndExecute;
[{
    params ["_unit", "_live", "_mag"];
    if !(_live select 5) then {[_unit, _mag] call FUNC(handThrow)};
}, [_unit, _live, _mag], 2.5] call CBA_fnc_waitAndExecute;
["nade", ["%1 (%2) throws a %3 (%4), %5: at %6, %7 m away, %9 m/s, about %10 m of arc, keeping %8 m clear", _unit, groupId group _unit, ["frag", "flashbang"] select _flash, _mag, _what, _spot apply {round _x}, round (_unit distance (ASLToAGL _spot)), _radius, round _speed, (1.23 * _time * _time) toFixed 1]] call FUNC(debugLog);
[{
    params ["_unit", "_live"];
    if !(_live select 5) then {["nade", ["%1: the planned grenade never left his hand", _unit]] call FUNC(debugLog)};
}, [_unit, _live], 4.2] call CBA_fnc_waitAndExecute;
true
