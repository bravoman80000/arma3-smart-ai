#include "..\script_component.hpp"
/*
 * Author: Smart AI
 * Opens a building door. Locked doors (as set by Zeus or the mission) stay shut.
 *
 * Arguments:
 * 0: Building <OBJECT>
 * 1: Door number <NUMBER>
 *
 * Return Value:
 * Door can be passed <BOOL>
 */
params ["_bld", "_n"];

if (isNull _bld) exitWith {true};
if ((_bld getVariable [format ["bis_disabled_Door_%1", _n], 0]) == 1) exitWith {false};
if (!GVAR(openDoors)) exitWith {false};

_bld animateSource [format ["Door_%1_source", _n], 1];
_bld animate [format ["Door_%1_rot", _n], 1];
true
