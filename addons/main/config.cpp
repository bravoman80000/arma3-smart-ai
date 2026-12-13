#include "script_component.hpp"

class CfgPatches {
    class ADDON {
        name = "Smart AI - Main";
        units[] = {};
        weapons[] = {};
        requiredVersion = REQUIRED_VERSION;
        requiredAddons[] = {"cba_main", "cba_xeh", "cba_settings"};
        author = "Jacob's unit";
        VERSION_CONFIG;
    };
};

class CfgMods {
    class PREFIX {
        dir = "@smart_ai";
        name = "Smart AI";
        author = "Jacob's unit";
        hideName = 1;
        hidePicture = 1;
    };
};

#include "CfgEventHandlers.hpp"
