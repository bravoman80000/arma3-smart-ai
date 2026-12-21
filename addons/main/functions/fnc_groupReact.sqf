#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * A group's reaction to contact: hunt, defend, send investigators, or take cover.
 * Called from groupTick and runs in its scope (may change its _task and _reacting).
 */
// Standing by inside a walk network, "Reach the fight" decides who goes where (intentTick).
private _fnc_byIntent = {
    !isNil {_group getVariable QGVAR(intent)} || {!isNil {_group getVariable QGVAR(intentParent)}} || {!isNil {_group getVariable QGVAR(team)}}
        || {(GVAR(reachFight) || {GVAR(squadBrain)}) && {_task == "HOLD"} && {count ([[getPosASL _leader]] call FUNC(findArea)) > 0}}
};
// Alert groups (not under a Zeus Hold, not already busy with an order) go after contacts.
if (GVAR(reactToContact) && {!_stayPut} && {_task in ["HOLD", "PATROL"]} && {_fighting isEqualTo []}
    && {!(_state get "planning")} && {_now >= (_state getOrDefault ["nextReact", 0])}
    && {_state set ["nextReact", _now + 1]; !(call _fnc_byIntent)}) then {
    ([_group, _leader] call FUNC(huntTarget)) params ["_enemy", "_epos"];
    if (!isNull _enemy) then {
        // Don't search the same spot again and again for someone who isn't there.
        (_state getOrDefault ["searched", [[0, 0, -1e6], -1e9]]) params ["_spos", "_stime"];
        if (_epos distance _spos > 6 || {_now > _stime + 60}) then {
            // Friends dying nearby, or only a rough idea where he is (gunfire heard,
            // someone else's callout): dig in facing the threat instead of charging off.
            private _losses = [side _group, getPosASL _leader] call FUNC(recentLosses);
            private _know = _leader knowsAbout _enemy;
            private _hitBy = _group getVariable [QGVAR(hitBy), [[], -1e9]];
            private _shot = _now - (_hitBy select 1) < 10;
            if (GVAR(defendReact) && {(_losses select 0) >= 2 || {_know < 2.5} || {_shot}}) then {
                if (_shot) then {_epos = _hitBy select 0};
                private _threat = [_epos, _losses select 1] select ((_losses select 1) isNotEqualTo [] && {_know < 2.5});
                private _heardOnly = (_losses select 0) < 2 && {!_shot};
                if (_heardOnly && {count _units < 3 || {!isNull (_group getVariable [QGVAR(parent), grpNull])}}) exitWith {
                    // Too few to split (or already the investigators): go and look, carefully.
                    [_group, "CLEAR", [_threat, 12], true] call FUNC(order);
                    [format ["%1: heard contact, investigating", groupId _group], 2] call FUNC(feedback);
                    _task = "CLEAR";
                };
                [_group, "DEFEND", [_threat, !_heardOnly], true] call FUNC(order);
                _task = "DEFEND";
                if (_heardOnly) then {
                    // Send one or two men to look while the rest cover the way it came from.
                    private _n = [1, 2] select (count _units >= 4);
                    private _team = (_units - [_leader]) select [count _units - 1 - _n, _n];
                    [_group, _team, _threat] call FUNC(sendInvestigators);
                    [format ["%1: heard contact, %2 going to look, the rest covering", groupId _group, count _team], 2] call FUNC(feedback);
                } else {
                    [format ["%1: %2, defending", groupId _group, ["under fire", "men down nearby"] select ((_losses select 0) >= 2)], 2] call FUNC(feedback);
                };
            } else {
                [_group, "HUNT", [], true] call FUNC(order);
                [format ["%1: contact, moving to engage", groupId _group], 2] call FUNC(feedback);
                _task = "HUNT";
            };
            _reacting = true;
        };
    };
};

// A reacting group (hunting, searching) shot at by someone it can't see: into cover.
if (GVAR(defendReact) && {_reacting} && {_task in ["HUNT", "CLEAR"]} && {_fighting isEqualTo []}) then {
    (_group getVariable [QGVAR(hitBy), [[], -1e9]]) params ["_hp", "_ht"];
    if (_now - _ht < 3 && {_ht > (_state getOrDefault ["defendedHit", -1])}) then {
        _state set ["defendedHit", _ht];
        [_group, "DEFEND", [_hp, false], true] call FUNC(order);
        [format ["%1: under fire, taking cover", groupId _group], 2] call FUNC(feedback);
        _task = "DEFEND";
    };
};
