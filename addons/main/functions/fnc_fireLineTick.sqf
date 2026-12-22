#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Ten times a second, a third of the walked men each time: a man with someone to shoot at
 * holds his fire while a friendly is in the way, on the line to his target or on the line
 * his gun points along. Webknight's units are left alone (their own scripts fire).
 */
GVAR(fireSlice) = (GVAR(fireSlice) + 1) % 3;
private _now = CBA_missionTime;
{
    if (_forEachIndex % 3 != GVAR(fireSlice)) then {continue};
    private _unit = _x;
    private _u = _unit getVariable QGVAR(state);
    if (isNil "_u" || {!local _unit} || {!alive _unit} || {isPlayer _unit}) then {continue};
    if (!isNil {_unit getVariable "WBK_AI_AttachedHandlers"} || {!isNil {_unit getVariable "WBK_CovieAI"}}) then {continue};
    // What he's shooting at: our target, covering fire, or his own AI's target.
    private _t = _u getOrDefault ["target", objNull];
    if (isNull _t || {!alive _t}) then {_t = getAttackTarget _unit};
    private _aim = [];
    if (!isNull _t && {alive _t}) then {_aim = aimPos _t} else {
        if (_now < (_u getOrDefault ["coverUntil", -1])) then {_aim = _u get "coverP"};
    };
    private _held = !isNil {_unit getVariable QGVAR(fireHeld)};
    private _friend = objNull;
    if (GVAR(checkFire) && {_aim isNotEqualTo []}) then {
        private _eye = eyePos _unit;
        // (A bit past him too: misses fly on.)
        _friend = [_unit, _aim vectorAdd ((_eye vectorFromTo _aim) vectorMultiply 3), 0.45] call FUNC(friendsOnLine);
        if (isNull _friend) then {
            private _gun = _unit weaponDirection currentWeapon _unit;
            if (vectorMagnitude _gun > 0.5 && {(_gun vectorCos (_eye vectorFromTo _aim)) < 0.9986}) then {
                _friend = [_unit, _eye vectorAdd (_gun vectorMultiply ((_eye distance _aim) min 60)), 0.45] call FUNC(friendsOnLine);
            };
        };
    };
    if (!isNull _friend) then {
        _u set ["lineClear", -1];
        [_unit, true, _friend] call FUNC(holdFire);
        // Blocked for a while: another enemy if there is one, else carry on moving.
        private _since = (_unit getVariable [QGVAR(fireHeld), [_now]]) select 0;
        // Standing there blocked: a step to the side, if he can shoot from there.
        if (_now - _since > 1 && {!isNull _t} && {(_u getOrDefault ["mode", ""]) == "STAND"} && {!("aside" in _u)} && {_now >= (_u getOrDefault ["nextSide", 0])}
            && {_now >= (_u getOrDefault ["throwUntil", -1])} && {!("entry" in (group _unit getVariable [QGVAR(state), createHashMap]))}
        ) then {
            _u set ["nextSide", _now + 8];
            private _p = getPosASL _unit;
            private _to = _aim vectorDiff _p;
            private _cross = vectorNormalized [_to select 1, -(_to select 0), 0];
            private _eyeUp = ((eyePos _unit) select 2) - (_p select 2);
            private _spot = [];
            {
                private _q = _p vectorAdd (_cross vectorMultiply _x);
                private _f = [_q vectorAdd [0, 0, 0.8], _q vectorAdd [0, 0, -0.8], 1] call FUNC(rayHits);
                if (_f isEqualTo []) then {continue};
                _q = (_f select 0) select 0;
                private _eye = _q vectorAdd [0, 0, _eyeUp];
                private _dirTo = _eye vectorFromTo _aim;
                private _len = _eye distance _aim;
                // (No wall between, no friendly near the new line, nobody standing there.)
                if (([_eye, _aim, 1] call FUNC(rayHits)) isEqualTo []
                    && {((_unit nearEntities ["CAManBase", _len min 60]) findIf {
                        _x != _unit && {alive _x} && {(side group _unit getFriend side group _x) >= 0.6} && {
                            private _rel = (aimPos _x) vectorDiff _eye;
                            private _along = _rel vectorDotProduct _dirTo;
                            (_x distance (ASLToAGL _q)) < 0.8 || {_along > 0.3 && {_along < _len} && {vectorMagnitude (_rel vectorDiff (_dirTo vectorMultiply _along)) < 0.55 + 0.008 * _along}}
                        }
                    }) == -1}
                    && {[_p, _q] call FUNC(canWalk)}
                ) exitWith {_spot = _q};
            } forEach [0.9, -0.9, 1.4, -1.4];
            if (_spot isNotEqualTo []) then {
                _u set ["aside", ["OUT", _spot, _p, group _unit, _now + 3, false]];
                ["aside", ["%1 (%2) steps %3 m to the side: %4 is in his line of fire", _unit, groupId group _unit, (_p distance _spot) toFixed 1, _friend]] call FUNC(debugLog);
            };
        };
        if (_now - _since > 1.5 && {!isNull _t}) then {
            _u set ["avoid", [_t, _now + 3]];
            if ((_u getOrDefault ["target", objNull]) == _t) then {_u set ["target", objNull]};
        };
    } else {
        if (_held) then {
            // Clear for a moment, not just between two men passing.
            if ((_u getOrDefault ["lineClear", -1]) < 0) then {_u set ["lineClear", _now]} else {
                if (_now - (_u get "lineClear") >= 0.25) then {[_unit, false] call FUNC(holdFire)};
            };
        };
    };
} forEach allUnits;
