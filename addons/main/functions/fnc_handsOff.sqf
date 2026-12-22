#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Is a man run by a person right now: a player, or an AI a Zeus is remote controlling (the
 * game's own module and ZEN both note the controlling Zeus on the unit)? TrueNavMesh leaves
 * him alone then.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 *
 * Return Value:
 * Hands off <BOOL>
 */
params ["_unit"];
isPlayer _unit || {!isNull (_unit getVariable ["bis_fnc_moduleRemoteControl_owner", objNull])}
