#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = "TrueNavMesh - Grav Lift";
        units[] = {QGVAR(module), QGVAR(exit), QGVAR(hum)};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"sai_main", "zen_modules"};
        author = "Jacob's unit";
        VERSION_CONFIG;
    };
};

#include "CfgEventHandlers.hpp"

// "Send down Reinforcements": ZEN's Spawn Reinforcements window, set up by our own code
// (the vehicle parts are hidden; see fnc_reinforceGui).
class zen_modules_RscSpawnReinforcements;
class GVAR(RscReinforcements): zen_modules_RscSpawnReinforcements {
    onLoad = QUOTE(_this call FUNC(reinforceGui));
};

// Looping hum of a lift beam (local sound source made on each player's machine)
class CfgSFX {
    class GVAR(hum) {
        sound0[] = {QPATHTOF(sounds\hum.ogg), 1, 1, 45, 1, 0, 0, 0};
        sounds[] = {"sound0"};
        empty[] = {"", 0, 0, 0, 0, 0, 0, 0};
    };
};

// One-shot whoosh when someone is carried
class CfgSounds {
    class GVAR(whoosh) {
        name = QGVAR(whoosh);
        sound[] = {QPATHTOF(sounds\whoosh.ogg), 1.6, 1, 60};
        titles[] = {};
    };
};

class CfgVehicles {
    class GVAR(hum) {
        scope = 1;
        scopeCurator = 0;
        side = 7;
        vehicleClass = "Sounds";
        displayName = "Grav lift hum";
        sound = QGVAR(hum);
    };

    class Logic;
    class Module_F: Logic {
        class AttributesBase {
            class Edit;
            class Checkbox;
            class ModuleDescription;
        };
        class ModuleDescription;
    };
    // The lift itself: put it on the floor where the beam starts, sync it to a Grav Lift Exit.
    class GVAR(module): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Grav Lift";
        category = QEGVAR(main,category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\upload_ca.paa";
        function = QFUNC(module);
        functionPriority = 2;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        class Attributes: AttributesBase {
            class GVAR(radius): Edit {
                property = QGVAR(radius);
                displayName = "Beam radius (m)";
                tooltip = "Anyone standing inside this radius of the module is taken by the lift.";
                typeName = "NUMBER";
                defaultValue = "2";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(time): Edit {
                property = QGVAR(time);
                displayName = "Lift time (s)";
                tooltip = "How long people float in the beam before they arrive (going up), or float down at the far end (going down).";
                typeName = "NUMBER";
                defaultValue = "3";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(vehicles): Checkbox {
                property = QGVAR(vehicles);
                displayName = "Carries vehicles too";
                tooltip = "Ground vehicles driven into the beam are lifted as well (keep the exit roomy).";
                typeName = "BOOL";
                defaultValue = "false";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(ai): Checkbox {
                property = QGVAR(ai);
                displayName = "AI may use it";
                tooltip = "TrueNavMesh may route AI through this lift (into or out of a walk network) when it's the way to where they're going.";
                typeName = "BOOL";
                defaultValue = "true";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(players): Checkbox {
                property = QGVAR(players);
                displayName = "Players can use it";
                tooltip = "Off: the lift ignores players (AI still use it). Zeus can switch this in the mission with the Grav Lift: Toggle State module.";
                typeName = "BOOL";
                defaultValue = "false";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(haze): Checkbox {
                property = QGVAR(haze);
                displayName = "Effect: beam";
                tooltip = "The see-through purple tube with rings of light flowing along it, and heat shimmer inside (a purple haze for players without the mod).";
                typeName = "BOOL";
                defaultValue = "true";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(sparks): Checkbox {
                property = QGVAR(sparks);
                displayName = "Effect: sparks";
                tooltip = "Sparks moving along the beam. Good over a beam prop that is not animated.";
                typeName = "BOOL";
                defaultValue = "true";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(lights): Checkbox {
                property = QGVAR(lights);
                displayName = "Effect: lights";
                tooltip = "Purple light around the beam.";
                typeName = "BOOL";
                defaultValue = "true";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(humOn): Checkbox {
                property = QGVAR(humOn);
                displayName = "Effect: hum";
                tooltip = "Sound of the beam (heard by players with the mod).";
                typeName = "BOOL";
                defaultValue = "true";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(height): Edit {
                property = QGVAR(height);
                displayName = "Beam height (m)";
                tooltip = "How tall the effects are, to match a beam prop. 0 = up to the exit. 150 m at most.";
                typeName = "NUMBER";
                defaultValue = "0";
                expression = "_this setVariable ['%s', _value];";
            };
            class GVAR(atl): Edit {
                property = QGVAR(atl);
                displayName = "Height above ground (auto)";
                tooltip = "Filled in when the mission is saved or played, so the lift keeps its height inside a floating ship. Leave it.";
                typeName = "STRING";
                defaultValue = "''";
                expression = "_this setVariable ['%s', _value];";
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "Halo-style grav lift. Put it where the beam starts and sync it to a Grav Lift Exit where people come out. Exit above = they float up the beam, then arrive. Exit below = they step in and float down onto the exit. For both ways, place two lifts.";
            sync[] = {QGVAR(exit)};
        };
    };
    // Where the lift puts people, facing the way the module faces.
    class GVAR(exit): Module_F {
        scope = 2;
        scopeCurator = 0;
        displayName = "Grav Lift Exit";
        category = QEGVAR(main,category);
        icon = "\a3\ui_f\data\igui\cfg\simpletasks\types\download_ca.paa";
        function = QFUNC(exitModule);
        functionPriority = 1;
        isGlobal = 0;
        isTriggerActivated = 0;
        isDisposable = 0;
        is3DEN = 0;
        class Attributes: AttributesBase {
            class GVAR(atl): Edit {
                property = QGVAR(atl);
                displayName = "Height above ground (auto)";
                tooltip = "Filled in when the mission is saved or played, so the exit keeps its height inside a floating ship. Leave it.";
                typeName = "STRING";
                defaultValue = "''";
                expression = "_this setVariable ['%s', _value];";
            };
            class ModuleDescription: ModuleDescription {};
        };
        class ModuleDescription: ModuleDescription {
            description = "Where a synced Grav Lift puts people. They arrive facing the way this faces.";
        };
    };
};

// Remember the modules' heights when the mission is saved or played
class Cfg3DEN {
    class EventHandlers {
        class ADDON {
            init = QUOTE(with missionNamespace do {call FUNC(edenInit)});
            onMissionLoad = QUOTE(with missionNamespace do {call FUNC(edenInit)});
            onMissionNew = QUOTE(with missionNamespace do {call FUNC(edenInit)});
        };
    };
};
