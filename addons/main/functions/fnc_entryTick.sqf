#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * One frame of a breaching squad's door entry:
 * GATHER (everyone to his stack slot) -> GO (entrants through one by one to their
 * points of domination) -> LOOK (sweep the room) -> done (the rest fold in, the group
 * carries on). A man lost inside is replaced by one from the hallway.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Leader <OBJECT>
 * 3: Fighting men <ARRAY>
 * 4: Frame time <NUMBER>
 *
 * Return Value:
 * Status <STRING>
 */
params ["_group", "_state", "_leader", "_fighting", "_dt"];

private _e = _state get "entry";
private _now = CBA_missionTime;
private _door = _e get "door";
private _phase = _e get "phase";
private _order = (_e get "order") select {alive _x};
private _entrants = _e get "entrants";
private _pace = "WALK";

private _fnc_walk = {
    params ["_unit", ["_pace", "WALK"]];
    private _u = _unit getVariable QGVAR(state);
    if (isNil "_u") exitWith {"DONE"};
    if (_u getOrDefault ["planning", false]) exitWith {[_unit, _u] call FUNC(stand); "PLAN"};
    if ((_u get "path") isEqualTo []) exitWith {[_unit, _u] call FUNC(stand); "DONE"};
    private _res = [_unit, _u, _u, _pace, _dt] call FUNC(walkPath);
    if (_res == "DONE") then {_u set ["path", []]};
    _res
};
private _fnc_watch = {
    params ["_unit", "_pos"];
    private _u = _unit getVariable QGVAR(state);
    if (!isNil "_u" && {!(_u getOrDefault ["watching", false])}) then {
        _u set ["watching", true];
        _unit doWatch (ASLToAGL (_pos vectorAdd [0, 0, 1.3]));
    };
};
private _fnc_finish = {
    params ["_why"];
    ["breach", ["%1: entry over in phase %2 after %3 s (%4)", groupId _group, _phase, (_now - (_e getOrDefault ["began", _now])) toFixed 1, [_why, "regrouping"] select (_why == "")]] call FUNC(debugLog);
    private _done = _state getOrDefault ["doorsDone", createHashMap];
    _done set [str (_e get "doorKey"), _now];
    _state set ["doorsDone", _done];
    _state deleteAt "entry";
    {
        private _u = _x getVariable QGVAR(state);
        if (!isNil "_u") then {_u set ["path", []]; _u set ["watching", false]; _u set ["planId", (_u getOrDefault ["planId", 0]) + 1]; _u set ["planning", false]};
    } forEach units _group;
    _state set ["path", []];
    _state set ["wp", 0];
    _state set ["needPlan", true];
    _state set ["huntPos", []];
    _state set ["nextHunt", 0];
    _state set ["trailId", (_state get "trailId") + 1];
    _state set ["trail", [[getPosASL _leader, EDGE_WALK, [], -1, -1]]];
    if (_why != "") then {[format ["%1: %2", groupId _group, _why], 2] call FUNC(feedback)};
};

// Everyone dead or nobody left to go in: give up on this door.
if (_order isEqualTo [] || {_entrants findIf {alive _x} == -1 && {(_e get "holders") findIf {alive _x} == -1}}) exitWith {
    [""] call _fnc_finish;
    "Regrouping"
};

// A man lost inside: one from the hallway takes his place (one per man lost).
if (_phase in ["GO", "LOOK"]) then {
    {
        if (!alive _x) then {
            private _i = _forEachIndex;
            private _holders = (_e get "holders") select {alive _x};
            if (_holders isNotEqualTo []) then {
                private _h = _holders select 0;
                _e set ["holders", (_e get "holders") - [_h]];
                _entrants set [_i, _h];
                private _u = _h getVariable QGVAR(state);
                if (!isNil "_u") then {
                    _u set ["watching", false];
                    [_u, getPosASL _h, (_e get "pods") select _i, _state get "skip"] call FUNC(planPath);
                };
                if (_phase == "LOOK") then {_e set ["phase", "GO"]; _e set ["t", _now]};
            };
        };
    } forEach +_entrants;
};

switch (_phase) do {
    case "GATHER": {
        private _ready = 0;
        private _there = [];
        // Men of other teams standing at the door make room for the stack.
        if (_now >= (_e getOrDefault ["nextAsk", 0])) then {
            _e set ["nextAsk", _now + 1];
            {
                private _slot = (_e get "slots") param [(_e get "order") find _x, []];
                if (_slot isNotEqualTo [] && {(_x distance (ASLToAGL _slot)) > 0.8} && {(_x distance (ASLToAGL _slot)) < 8}) then {[_x, [getPosASL _x, _slot], 8] call FUNC(askAside)};
            } forEach _order;
        };
        {
            if !(_x in _fighting) then {
                private _res = [_x, "RUN"] call _fnc_walk;
                if (_res == "DONE") then {
                    _ready = _ready + 1;
                    [_x, _door] call _fnc_watch;
                };
                if (_res in ["STUCK", "BLOCKED"]) then {
                    // He goes from where he is.
                    (_x getVariable QGVAR(state)) set ["path", []];
                    _ready = _ready + 1;
                };
                if (_res in ["DONE", "STUCK", "BLOCKED"]) then {_there pushBack _x};
            };
        } forEach _order;
        // Go once everyone's in place; after 4 s half of them is enough, with one who goes in
        // among them, and after 7 s they go anyway.
        private _need = count _order - count (_order arrayIntersect _fighting);
        private _waited = _now - (_e get "t");
        if (_ready >= _need || {_waited > 4 && {_ready >= ceil (_need / 2)} && {_entrants findIf {_x in _there} != -1}} || {_waited > 7}) then {
            ["breach", ["%1: going in after %2 s, %3 of %4 in place, %5 fighting", groupId _group, _waited toFixed 1, _ready, _need, count (_order arrayIntersect _fighting)]] call FUNC(debugLog);
            // Those in place go first, latecomers after them.
            _entrants = (_entrants select {_x in _there}) + (_entrants select {!(_x in _there)});
            _e set ["entrants", _entrants];
            _e set ["phase", "GO"];
            _e set ["t", _now];
            _e set ["nextSend", _now + 0.8];
            // A grenade first, if an enemy is known inside and one of them has one: the door is
            // opened, and it's thrown in from beside it a second later.
            private _throwers = _entrants select {
                private _fu = _x getVariable QGVAR(state);
                !isNil "_fu" && {!(_x in _fighting)} && {[_x, _fu, _door, _e get "dir", true] call FUNC(throwGrenade)}
            };
            if (_throwers isNotEqualTo [] && {(_e get "doorKey") call FUNC(openDoor)}) then {_e set ["nadeTry", [_throwers, _now + 1, _now + 3]]};
        };
        "Stacking up"
    };
    case "GO": {
        private _try = _e getOrDefault ["nadeTry", []];
        if (_try isNotEqualTo []) then {
            _try params ["_throwers", "_from", "_till"];
            // (The door is opening: nobody in yet.)
            _e set ["t", _now];
            _e set ["nextSend", _now + 0.3];
            if (_now < _from) exitWith {};
            _try set [1, _now + 0.5];
            private _i = _throwers findIf {
                private _fu = _x getVariable QGVAR(state);
                alive _x && {!isNil "_fu"} && {[_x, _fu, _door, _e get "dir"] call FUNC(throwGrenade)}
            };
            if (_i != -1) exitWith {
                // Nobody goes in until it has gone off (9 s at most).
                _e set ["nade", (((_throwers select _i) getVariable QGVAR(state)) getOrDefault ["liveNade", []])];
                _e set ["nadeEnd", _now + 9];
                _e set ["nadeTry", []];
            };
            if (_now > _till) then {
                _e set ["nadeTry", []];
                ["breach", ["%1: no safe throw through the door, going in without", groupId _group]] call FUNC(debugLog);
            };
        };
        private _nade = _e getOrDefault ["nade", []];
        if (_nade isNotEqualTo []) then {
            // (Gone off, or never left his hand.)
            private _gone = _now > (_nade select 3) || {_nade select 5 && {isNull (_nade select 4)}};
            if (!_gone && {_now < (_e get "nadeEnd")}) then {
                _e set ["t", _now];
                _e set ["nextSend", _now + 0.3];
            } else {
                _e set ["nade", []];
                ["breach", ["%1: grenade %2, going in", groupId _group, ["never left his hand", "has gone off"] select (_nade select 5)]] call FUNC(debugLog);
            };
        };
        // Send the next man in
        private _sent = _e get "sent";
        if (_sent < count _entrants && {_now >= (_e get "nextSend")}) then {
            private _m = _entrants select _sent;
            if (alive _m) then {
                private _u = _m getVariable QGVAR(state);
                if (!isNil "_u") then {
                    _u set ["watching", false];
                    [_u, getPosASL _m, (_e get "pods") select _sent, _state get "skip"] call FUNC(planPath);
                };
            };
            _e set ["sent", _sent + 1];
            _e set ["nextSend", _now + 0.7];
        };
        private _inPlace = 0;
        {
            private _i = _forEachIndex;
            if (_i < (_e get "sent") && {alive _x} && {!(_x in _fighting)}) then {
                private _res = [_x, "RUN"] call _fnc_walk;
                if (_res == "BLOCKED" && {(_x distance2D _door) < 3}) exitWith {
                    // The door wouldn't open (locked or stuck): this way is shut.
                    _e set ["phase", "LOCKED"];
                };
                if (_res in ["DONE", "STUCK", "BLOCKED"]) then {
                    (_x getVariable [QGVAR(state), createHashMap]) set ["path", []];
                    _inPlace = _inPlace + 1;
                    // Cover the room: away from the door
                    private _pod = (_e get "pods") select _i;
                    [_x, _pod vectorAdd ((_pod vectorDiff _door) vectorMultiply 3)] call _fnc_watch;
                };
            };
        } forEach _entrants;
        // Those still outside keep the hallway: facing back the way they came.
        {
            if !(_x in _fighting) then {
                [_x] call _fnc_walk;
                [_x, _door vectorAdd ([sin ((_e get "dir") + 180), cos ((_e get "dir") + 180), 0] vectorMultiply 15)] call _fnc_watch;
            };
        } forEach ((_e get "holders") + [_leader]);
        if ((_e get "phase") == "LOCKED") exitWith {
            ["door won't open, finding another way"] call _fnc_finish;
            "Door locked"
        };
        if (((_e get "sent") >= count _entrants && {_inPlace >= (count (_entrants select {alive _x}))})
            || {_now > (_e get "t") + 20}) then {
            _e set ["phase", "LOOK"];
            _e set ["t", _now];
        };
        "Entering"
    };
    case "LOOK": {
        {
            if (alive _x && {!(_x in _fighting)}) then {[_x] call _fnc_walk};
        } forEach _entrants;
        if (_now > (_e get "t") + 2.5 && {_fighting isEqualTo []}) then {
            // Everything the entrants can see in there counts as searched.
            if ("pending" in _state) then {
                {if (alive _x) then {[_x, _state, 80] call FUNC(markSeen)}} forEach _entrants;
            };
            ["room clear"] call _fnc_finish;
        };
        "Clearing room"
    };
    default {
        [""] call _fnc_finish;
        "Regrouping"
    };
}
