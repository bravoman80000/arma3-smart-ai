#include "..\script_component.hpp"
/*
 * Author: TrueNavMesh
 * Whether Webknight's scripted AI (Covenant, Zombies & Creatures...) drives this group:
 * its units carry WBK_ variables.
 *
 * Arguments:
 * 0: Group <GROUP>
 *
 * Return Value:
 * <BOOL>
 */
params ["_group"];
// Only men Webknight's own AI drives. (Other Webknight mods, like IMS and AVS, put
// WBK_ variables on every unit: those are normal AI.)
(units _group) findIf {
    !isNil {_x getVariable "WBK_AI_AttachedHandlers"} || {!isNil {_x getVariable "WBK_CovieAI"}}
} != -1
