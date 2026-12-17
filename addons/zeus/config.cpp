#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = "TrueNavMesh - Zeus";
        units[] = {};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"sai_main", "zen_context_menu", "zen_custom_modules", "zen_dialog"};
        skipWhenMissingDependencies = 1; // Zeus Enhanced is needed for the Zeus controls
        author = "Jacob's unit";
        VERSION_CONFIG;
    };
};

#include "CfgEventHandlers.hpp"
