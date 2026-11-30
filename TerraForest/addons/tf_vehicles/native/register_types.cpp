// SPDX-License-Identifier: 0BSD
#include "driving.hpp"
#include "suspension.hpp"
#include "buoyancy.hpp"
#include "damage.hpp"
#include "accessories.hpp"
#include "camera.hpp"
#include "storage.hpp"
#include "fleet.hpp"
#include "parked_renderer.hpp"
#include "vehicle_horizon.hpp"
#include "vehicle_prototype.hpp"
#include "road_journey.hpp"
#include "trader_ride_state.hpp"
#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>
using namespace godot;
static void initialize(ModuleInitializationLevel level) {
    if(level==MODULE_INITIALIZATION_LEVEL_SCENE){
        GDREGISTER_CLASS(terraforest::NativeDrivingPolicy);
        GDREGISTER_CLASS(terraforest::NativeVehicleSuspension);
        GDREGISTER_CLASS(terraforest::NativeVehicleBuoyancy);
        GDREGISTER_CLASS(terraforest::NativeVehicleDamage);
        GDREGISTER_CLASS(terraforest::NativeVehicleAccessories);
        GDREGISTER_CLASS(terraforest::NativeVehicleCamera);
        GDREGISTER_CLASS(terraforest::NativeVehicleStorage);
        GDREGISTER_CLASS(terraforest::NativeVehicleFleet);
        GDREGISTER_CLASS(terraforest::NativeParkedVehicleRenderer);
        GDREGISTER_CLASS(terraforest::NativeVehicleHorizon);
        GDREGISTER_CLASS(terraforest::NativeVehiclePrototype);
        GDREGISTER_CLASS(terraforest::NativeRoadJourney);
        GDREGISTER_CLASS(terraforest::NativeTraderRideState);
    }
}
static void terminate(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT terraforest_vehicle_init(GDExtensionInterfaceGetProcAddress proc,GDExtensionClassLibraryPtr library,GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(proc,library,initialization);
    init.register_initializer(initialize);init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);return init.init();
}
