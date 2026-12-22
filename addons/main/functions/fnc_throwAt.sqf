#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A checked, scripted grenade throw. Any hand grenade of any mod the man carries will do
 * (see nadeTick): TrueNavMesh plays the throw, takes the grenade out of his gear and sends it
 * on its way itself, so it goes where it was checked to go. Only thrown if:
 *  - there's a clear path through the air to the spot. A flat, direct toss if at all possible,
 *    a higher one only if something low is in the way. Beside a doorway it goes round the
 *    door frame and into the room;
 *  - no friendly is close to that path;
 *  - no friendly (nor he himself) is in the blast at the spot, stands about to walk into it,
 *    or belongs to a team on its way there (see nadeSafe). Checked again as it leaves his hand.
 * Until it goes off, friendlies TrueNavMesh walks don't go near it (nadeAhead).
 * Refused because of a friendly: who it was is left in his state ("noThrow").
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Unit state <HASHMAP>
 * 2: Spots on the floor ASL, best first <ARRAY>
 * 3: What for (debug log) <STRING>
 * 4: Points in a doorway to throw through ASL, any of them <ARRAY> (default: [])
 * 5: Frags too, not only flashbangs <BOOL> (default: true)
 *
 * Return Value:
 * Throwing <BOOL>
 */
params ["_unit", "_u", "_spots", "_what", ["_gates", []], ["_lethal", true]];

private _now = CBA_missionTime;
_u deleteAt "noThrow";
if (isNil QGVAR(nadeMags) || {!isNull objectParent _unit} || {(_u getOrDefault ["act", []]) isNotEqualTo []} || {_now < (_u getOrDefault ["throwUntil", -1])}) exitWith {false};
private _held = _unit getVariable [QGVAR(nadesHeld), []];
private _all = (_held + magazines _unit) select {(toLowerANSI _x) in GVAR(nadeMags)};
if (_all isEqualTo []) exitWith {false};
// A flashbang first, else a frag.
private _flashes = _all select {(GVAR(nadeMags) get toLowerANSI _x) select 0};
private _frags = if (_lethal) then {_all - _flashes} else {[]};

private _side = side group _unit;
private _hand = (getPosASL _unit) vectorAdd [0, 0, [1.6, 1.1] select (stance _unit == "CROUCH")];
private _why = ["no clear path through the air", "only frags on him, and it's too soon for another"] select (_flashes isEqualTo [] && {!_lethal});
private _blocker = grpNull;
private _plan = [];

// A throw from one point to another at a speed: [velocity, seconds], or [] if something is in
// the way.
private _fnc_arc = {
    params ["_a", "_b", "_speed", ["_end", 0]];
    private _time = ((_a distance2D _b) / _speed) max ([0.35, 0.12] select (_end == 0));
    private _v = ((_b vectorDiff _a) vectorMultiply (1 / _time)) vectorAdd [0, 0, 4.9 * _time];
    private _from = _a;
    private _clear = true;
    for "_k" from 1 to 6 do {
        if (_clear) then {
            private _tt = _time * _k / 6;
            private _to = (_a vectorAdd (_v vectorMultiply _tt)) vectorAdd [0, 0, (-4.9 * _tt * _tt) + ([0, _end] select (_k == 6))];
            if (([_from, _to] call FUNC(rayHits)) isNotEqualTo []) then {_clear = false};
            _from = _to;
        };
    };
    [[], [_v, _time]] select _clear
};

{
    private _mag = _x;
    (GVAR(nadeMags) get toLowerANSI _mag) params ["_flash", "", "_range"];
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
        // 1. The way through the air, flattest first. It's aimed short: it bounces on.
        // (In the air for 0.7 s or less it rises about half a metre; 22 m/s is a hard throw.)
        private _legs = []; // [from, velocity, seconds] each
        private _speed = 0;
        private _hard = ((_hand distance2D _spot) / 0.7) max 8 min 22;
        {
            _x params ["_via", "_sp"];
            if (_legs isNotEqualTo []) exitWith {};
            private _start = [_hand, _via] select (_via isNotEqualTo []);
            private _flat = _start distance2D _spot;
            private _short = (_sp * 0.12) min (_flat * 0.2);
            private _land = (_spot vectorAdd [0, 0, 0.1]) vectorAdd ((vectorNormalized [(_start select 0) - (_spot select 0), (_start select 1) - (_spot select 1), 0]) vectorMultiply _short);
            private _first = if (_via isEqualTo []) then {[[0, 0, 0], 0]} else {[_hand, _via, 7] call _fnc_arc};
            if (_first isEqualTo []) then {continue};
            private _second = [_start, _land, _sp, 0.2] call _fnc_arc;
            if (_second isEqualTo []) then {continue};
            _speed = _sp;
            _legs = [[_start] + _second];
            if (_via isNotEqualTo []) then {_legs = [[_hand] + _first] + _legs};
        } forEach ([[[], _hard], [[], _hard * 0.75], [[], _hard * 0.5]] + (_gates apply {[_x, 9]}) + (_gates apply {[_x, 6]}));
        if (_legs isEqualTo []) then {_why = "no clear path through the air"; continue};
        // 2. Friendlies in the blast, or about to be.
        private _friend = [_unit, _spot, _radius] call FUNC(nadeSafe);
        if (!isNull _friend) then {
            _why = format ["%1 is too close to the spot", [_friend, "he himself"] select (_friend == _unit)];
            if (group _friend != group _unit) then {_blocker = group _friend};
            continue;
        };
        private _team = GVAR(teams) findIf {
            !isNull _x && {side _x == _side} && {_x != group _unit} && {
                private _to = (_x getVariable [QGVAR(team), createHashMap]) getOrDefault ["sent", []];
                _to isNotEqualTo [] && {(_to distance _spot) < _radius} && {((getPosASL leader _x) distance _spot) < _radius + 20}
                    && {((_x getVariable [QGVAR(state), createHashMap]) getOrDefault ["task", ""]) == "MOVE"}
            }
        };
        if (_team != -1) then {
            _blocker = GVAR(teams) select _team;
            _why = format ["%1 is on its way there", groupId _blocker];
            continue;
        };
        // 3. Friendlies along the way.
        private _to = if (count _legs == 1) then {_spot} else {(_legs select 1) select 0};
        if (!isNull ([_unit, _to vectorAdd [0, 0, [0, 1.2] select (count _legs == 1)], [0.35, 1.2] select (count _legs == 1)] call FUNC(friendsOnLine))) then {_why = "friendlies in the way"; continue};
        _plan = [_mag, _flash, _radius, _spot, _legs, _speed];
    } forEach _spots;
} forEach ((_flashes select [0, 1]) + (_frags select [0, 1]));

if (_plan isEqualTo []) exitWith {
    _u set ["noThrow", [_why, _blocker, _spots param [0, []]]];
    if (_now >= (_u getOrDefault ["nextNoThrow", 0])) then {
        _u set ["nextNoThrow", _now + 5];
        ["nade", ["%1 doesn't throw (%2): %3", _unit, _what, _why]] call FUNC(debugLog);
    };
    false
};
_plan params ["_mag", "_flash", "_radius", "_spot", "_legs", "_speed"];

[_unit, _u] call FUNC(stand);
// Out of a lean first: its pose would cut the throw off.
private _pk = _u getOrDefault ["peek", []];
if (_pk isNotEqualTo []) then {
    _u set ["peek", []];
    _unit playMoveNow (_pk select 1);
};
_u set ["edge", []];
_u set ["nextPeek", _now + 3];
// (Counted from now: nobody else in the team or at this contact starts one meanwhile.)
group _unit setVariable [QGVAR(nadeT), _now];
if (!_flash) then {group _unit setVariable [QGVAR(fragT), _now]};
GVAR(sideNades) pushBack [_side, getPosASL _unit, _now, !_flash];
private _live = [_side, _spot, _radius, _now + 3, objNull, false]; // (nadeAhead)
GVAR(liveNades) pushBack _live;
_u set ["liveNade", _live];
_u set ["throwUntil", _now + 2];
_u set ["pauseUntil", (_u getOrDefault ["pauseUntil", 0]) max (_now + 1.8)];
_unit setVariable [QGVAR(lastThrow), [_spot, _now]];
// Turned to where it goes first: the doorway, or the spot.
private _face = if (count _legs == 1) then {_spot} else {(_legs select 1) select 0};
_unit setDir (_unit getDir _face);
_unit doWatch (ASLToAGL (_face vectorAdd [0, 0, 0.5]));
_unit enableAI "ANIM";
// A moment to turn, the throwing move, and it leaves his hand as his arm comes round.
[{
    params ["_unit", "_u"];
    if (alive _unit && {!([_unit] call FUNC(handsOff))}) then {_unit playActionNow "ThrowGrenade"};
}, [_unit, _u], 0.35] call CBA_fnc_waitAndExecute;
[{_this call FUNC(handThrow)}, [_unit, _mag, _spot, _radius, _legs, _live], 1.05] call CBA_fnc_waitAndExecute;
["nade", ["%1 (%2) throws a %3 (%4), %5%6: at %7, %8 m away, %9 m/s, keeping %10 m clear", _unit, groupId group _unit, ["frag", "flashbang"] select _flash, _mag, _what,
    ["", ", round the door frame"] select (count _legs > 1), _spot apply {round _x}, round (_unit distance (ASLToAGL _spot)), round _speed, _radius]] call FUNC(debugLog);
true
