#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Where a unit's group last saw or heard an enemy, not where he really is.
 *
 * The game's own answer (targetKnowledge) can't be used as it is: once he's out of sight it
 * keeps moving the spot on the way he was going, through walls and out of the ship. So its
 * answer only counts at the moment there's news of him (seen, or shooting at us, in the last
 * second and a half), and is written down (noteEnemy); until there's more news he's where
 * that note says. With no note yet, another group of the side that knew of him at the same
 * time helps out, else the game's guess, moved onto the walk network.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Enemy <OBJECT>
 *
 * Return Value:
 * Position ASL, [] if it has no idea <ARRAY>
 */
params ["_unit", "_enemy"];

private _group = group _unit;
private _key = str _group;
(_unit targetKnowledge _enemy) params ["_byGroup", "", ["_lastSeen", -1e9], ["_lastFired", -1e9], "", "", ["_pos", []]];
if (!_byGroup || {count _pos < 3} || {(_pos distance [0, 0, 0]) < 1}) exitWith {
    // (Only TrueNavMesh's own look at him so far.)
    ((_enemy getVariable [QGVAR(notes), createHashMap]) getOrDefault [_key, []]) param [0, []]
};
// The height format isn't documented: take whichever reading matches his level.
private _realZ = (getPosASL _enemy) select 2;
private _asAGL = AGLToASL _pos;
if (abs ((_asAGL select 2) - _realZ) < abs ((_pos select 2) - _realZ)) then {_pos = _asAGL};

private _news = _lastSeen max _lastFired;
private _notes = _enemy getVariable [QGVAR(notes), createHashMap];
private _note = _notes getOrDefault [_key, []];

// The guess goes onto the walk network: nobody stands inside a wall or outside the hull.
private _fnc_onFloor = {
    params ["_p"];
    private _area = [[_p]] call FUNC(findArea);
    if (count _area == 0) exitWith {_p};
    if ([_p] call FUNC(onMesh) && {([_area, _p, 2] call FUNC(nearestNode)) >= 0}) exitWith {_p};
    private _best = _p;
    private _bd = 25;
    {
        // (His own deck first.)
        private _d = (_x distance2D _p) + 3 * abs ((_x select 2) - (_p select 2));
        if (_d < _bd) then {_bd = _d; _best = _x};
    } forEach (_area get "pos");
    _best
};

if (time - _news < 1.5) exitWith {
    // (Seen by us a moment ago: that's exact already.)
    if (_note isNotEqualTo [] && {time - (_note select 1) < 0.5}) exitWith {_note select 0};
    [_group, _enemy, _pos, time - _lastSeen < 1.5] call FUNC(noteEnemy);
    _pos
};
if (_note isNotEqualTo [] && {(_note select 1) >= _news - 1}) exitWith {_note select 0};

// Nothing written down when that news came in: by another group of ours, at about that time?
private _side = side _group;
private _other = [];
private _gap = 4;
{
    if ((_y select 3) == _side && {abs ((_y select 1) - _news) < _gap}) then {_gap = abs ((_y select 1) - _news); _other = _y};
} forEach _notes;
_pos = if (_other isNotEqualTo []) then {_other select 0} else {[_pos] call _fnc_onFloor};
_enemy setVariable [QGVAR(notes), _notes];
_notes set [_key, [+_pos, _news, _lastSeen, _side]];
_pos
