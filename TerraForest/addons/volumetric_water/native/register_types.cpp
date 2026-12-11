#include "regional_water.hpp"
#include "implicit_water_surface.hpp"
#include "water_basin_equilibrium.hpp"
#include "lake_catalog.hpp"
#include "generated_lake_bake.hpp"
#include "water_region_store.hpp"
#include "water_region_io.hpp"
#include "water_render_pages.hpp"
#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>
using namespace godot;
static void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(terraforest::NativeLakeCatalog);
        GDREGISTER_CLASS(terraforest::NativeGeneratedLakeBake);
        GDREGISTER_CLASS(terraforest::NativeWaterTerrainPatch);
        GDREGISTER_CLASS(terraforest::NativeWaterTerrainBatch);
        GDREGISTER_CLASS(terraforest::NativeWaterMapIdentity);
        GDREGISTER_CLASS(terraforest::NativeWaterRegionRequest);
        GDREGISTER_CLASS(terraforest::NativeWaterRegionBatch);
        GDREGISTER_CLASS(terraforest::NativeWaterRegionReceipt);
        GDREGISTER_CLASS(terraforest::NativeRegionalWater);
        GDREGISTER_CLASS(terraforest::NativeImplicitWaterSurface);
        GDREGISTER_CLASS(terraforest::NativeWaterBasinEquilibrium);
        GDREGISTER_CLASS(terraforest::NativeWaterMeshJob);
        GDREGISTER_CLASS(terraforest::NativeWaterEquilibriumJob);
        GDREGISTER_CLASS(terraforest::NativeWaterLocalEdit);
        GDREGISTER_CLASS(terraforest::NativeWaterReplay);
        GDREGISTER_CLASS(terraforest::NativeWaterSnapshot);
        GDREGISTER_CLASS(terraforest::NativeWaterRegionStore);
        GDREGISTER_CLASS(terraforest::NativeWaterRegionIO);
        GDREGISTER_CLASS(terraforest::NativeWaterRenderPages);
    }
}
static void terminate(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT terraforest_water_init(
    GDExtensionInterfaceGetProcAddress get_proc_address, GDExtensionClassLibraryPtr library,
    GDExtensionInitialization *initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize);
    init.register_terminator(terminate);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
