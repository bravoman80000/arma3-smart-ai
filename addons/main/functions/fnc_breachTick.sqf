#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * One frame of a breach: the breacher goes up and plants the charge, everyone falls
 * back along the way they came, and when it has blown the area is scanned afresh and
 * the group carries on with what it was doing.
 *
 * Arguments:
 * 0: Group <GROUP>
 * 1: Group state <HASHMAP>
 * 2: Leader <OBJECT>
 * 3: Frame time <NUMBER>
 *
 * Return Value:
 * Status text <STRING>
 */
params ["_group", "_state", "_leader", "_dt"];

private _b = _state get "breach";
private _now = CBA_missionTime;
private _breacher = _b get "breacher";
private _lu = _leader getVariable QGVAR(state);

private _fnc_resume = {
    params ["_ok"];
    (_b get "resume") params ["_task", "_reacting"];
    _state deleteAt "breach";
    if (_b getOrDefault ["ran", false]) then {
        {
            if (!isNil {_x getVariable QGVAR(state)}) then {_x disableAI "PATH"; doStop _x};
        } forEach units _group;
    };
    _state set ["path", []];
    _state set ["wp", 0];
    if (_ok) then {
        // Scanned networks there are redone; a baked one gets a link through the breach instead.
        [_b get "hit"] call FUNC(forgetAt);
        private _baked = [[_b get "spot"]] call FUNC(findArea);
        if (_baked getOrDefault ["baked", false]) then {
            private _spot = _b get "spot";
            private _hit = _b get "hit";
            private _beyond = _hit vectorAdd ((vectorNormalized ((_hit vectorDiff _spot) vectorMultiply 1)) vectorMultiply 1.5);
            _beyond set [2, _spot select 2];
            private _na = [_baked, _spot] call FUNC(nearestNode);
            private _nb = [_baked, _beyond] call FUNC(nearestNode);
            if (_na >= 0 && {_nb >= 0} && {_na != _nb}) then {
                private _pos = _baked get "pos";
                private _cost = ((_pos select _na) distance _spot) + (_spot distance _beyond) + (_beyond distance (_pos select _nb));
                ((_baked get "edges") select _na) pushBack [_nb, _cost, EDGE_WALK, [], [_spot, _beyond]];
                ((_baked get "edges") select _nb) pushBack [_na, _cost, EDGE_WALK, [], [_beyond, _spot]];
            };
        };
        _state set ["task", _task];
        _state set ["needPlan", true];
        _state set ["huntPos", []];
        _state set ["nextHunt", 0];
        _state set ["trailId", (_state get "trailId") + 1];
        _state set ["trail", [[getPosASL _leader, EDGE_WALK, [], -1, -1]]];
        if (_task in ["CLEAR", "PATROL"]) then {_state set ["needSetup", true]};
    } else {
        if (_reacting) then {[_group] call FUNC(returnToBase)} else {_state set ["task", "HOLD"]};
    };
};

// The charge: set it off without ACE, then see what happened.
private _fnc_wait = {
    params ["_b", "_charge", "_now"];
    // Without ACE, Smart AI sets the charge off itself.
    if (!(_b get "ace") && {_now >= (_b get "blowAt")} && {!isNull _charge}) then {_charge setDamage 1};
    if (isNull _charge || {_now > (_b get "blowAt") + 10}) then {
        if (!isNull _charge && {!(_b get "ace")}) then {deleteVehicle _charge};
        // Gone well before its time: someone disarmed it.
        if (isNull _charge && {_now < (_b get "blowAt") - 0.5}) exitWith {
            [format ["%1: the charge was disarmed", groupId _group]] call FUNC(feedback);
            [false] call _fnc_resume;
        };
        private _obj = _b get "obj";
        if (!isNull _obj && {alive _obj}) then {_obj setDamage 1};
        // Props that can't be destroyed: marked ones are removed outright.
        if (!isNull _obj && {_obj getVariable [QGVAR(breachable), false]} && {(_obj distance2D ASLToAGL (_b get "hit")) < 15}) then {
            if (!isObjectHidden _obj) then {_obj hideObjectGlobal true};
        };
        [format ["%1: breached", groupId _group]] call FUNC(feedback);
        _b set ["phase", "SETTLE"];
        _b set ["t", _now + 1.5];
    };
};

if (!alive _breacher || {isNil {_breacher getVariable QGVAR(state)}}) exitWith {
    if ((_b get "phase") in ["GO", "PLANT"]) then {[false] call _fnc_resume; "Breach failed"} else {"Breaching"};
};
private _bu = _breacher getVariable QGVAR(state);

switch (_b get "phase") do {
    case "GO": {
        private _res = if (_breacher == _leader) then {"DONE"} else {
            if (_bu getOrDefault ["planning", false]) then {"WAIT"} else {[_breacher, _bu, _bu, "RUN", _dt] call FUNC(walkPath)}
        };
        if (_res == "DONE" || {_breacher distance (_b get "spot") < 1.5}) then {
            [_breacher, _bu] call FUNC(stand);
            _breacher setDir (_breacher getDir ASLToAGL (_b get "hit"));
            _breacher playActionNow "PutDown";
            _b set ["phase", "PLANT"];
            _b set ["t", _now + 1.5];
        };
        if (_res in ["STUCK", "BLOCKED"] || {_now > (_b get "t") + 60}) then {[false] call _fnc_resume};
        if (_breacher != _leader) then {[_leader, _lu] call FUNC(stand)};
        "Breaching: moving up"
    };
    case "PLANT": {
        if (_now < (_b get "t")) exitWith {"Breaching: planting"};
        private _mag = _b get "mag";
        private _at = _b get "plantAt";
        private _dir = (_b get "spot") getDir (_b get "hit");
        private _timer = GVAR(breachTimer);
        private _charge = objNull;
        private _ace = !isNil "ace_explosives_fnc_placeExplosive";
        if (_ace) then {
            _charge = [_breacher, ASLToATL _at, _dir, ["DemoCharge_Remote_Mag", _mag] select (_mag != ""), "Timer", [_timer]] call ace_explosives_fnc_placeExplosive;
        };
        if (isNull _charge) then {
            _ace = false;
            _charge = createVehicle ["DemoCharge_Remote_Ammo_Scripted", [0, 0, 0], [], 0, "CAN_COLLIDE"];
            _charge setPosASL _at;
            _charge setDir _dir;
        };
        if (_mag != "") then {_breacher removeMagazine _mag};
        _b set ["charge", _charge];
        _b set ["ace", _ace];
        _b set ["blowAt", _now + _timer];
        _b set ["phase", "COVER"];
        // Everyone back down the way they came.
        [_state, getPosASL _leader, _b get "safe", _state getOrDefault ["skip", []]] call FUNC(planPath);
        if (_breacher != _leader) then {[_bu, getPosASL _breacher, _b get "safe", _state getOrDefault ["skip", []]] call FUNC(planPath)};
        [format ["%1: charge set, %2 s", groupId _group, round _timer]] call FUNC(feedback);
        "Breaching: charge set"
    };
    case "COVER": {
        private _charge = _b get "charge";
        // No way back worked out (or the trail is too short): everyone just runs from it.
        if (!(_b getOrDefault ["ran", false]) && {!(_state get "planning")}
            && {(_state get "planFail") != "" || {(_state get "path") isEqualTo []} || {((_state get "path") select -1 select 0) distance (_b get "hit") < 20}}) then {
            _b set ["ran", true];
            _state set ["planFail", ""];
            private _hit = _b get "hit";
            {
                private _u = _x getVariable QGVAR(state);
                if (!isNil "_u" && {alive _x}) then {
                    [_x, _u] call FUNC(stand);
                    private _dir = _hit getDir _x;
                    _x enableAI "PATH";
                    _x forceSpeed -1;
                    _x doMove ((ASLToAGL _hit) vectorAdd [30 * sin _dir, 30 * cos _dir, 0]);
                };
            } forEach units _group;
        };
        if (_b getOrDefault ["ran", false]) exitWith {
            [_b, _charge, _now] call _fnc_wait;
            "Breaching: taking cover"
        };
        if (!(_state get "planning") && {(_state get "wp") < count (_state get "path")}) then {
            [_leader, _lu, _state, "RUN", _dt] call FUNC(walkPath);
        } else {
            if !(_state get "planning") then {[_leader, _lu] call FUNC(stand)};
        };
        if (_breacher != _leader && {!(_bu getOrDefault ["planning", false])}) then {
            if ((_bu get "wp") < count (_bu get "path")) then {[_breacher, _bu, _bu, "RUN", _dt] call FUNC(walkPath)} else {[_breacher, _bu] call FUNC(stand)};
        };
        [_b, _charge, _now] call _fnc_wait;
        "Breaching: taking cover"
    };
    case "SETTLE": {
        if (_now >= (_b get "t")) then {[true] call _fnc_resume};
        "Breaching"
    };
    default {"Breaching"};
}
