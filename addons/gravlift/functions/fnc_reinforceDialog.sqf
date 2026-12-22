#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Zeus: opens "Send down Reinforcements" for a grav lift. It is ZEN's own Spawn
 * Reinforcements window (needs ZEN), without the vehicle parts: pick the side, double-
 * click premade groups or single men into the current group, then what they do once
 * down, how many such groups, and their behaviour.
 *
 * Arguments:
 * 0: Lift id <NUMBER>
 */
params ["_id"];
if (!isClass (configFile >> QGVAR(RscReinforcements))) exitWith {
    [objNull, "Send down Reinforcements needs ZEN"] call BIS_fnc_showCuratorFeedbackMessage;
};
GVAR(guiLift) = _id;
createDialog QGVAR(RscReinforcements);
