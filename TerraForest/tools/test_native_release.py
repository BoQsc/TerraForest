"""Load the release DLL in a clean Godot project and run the native API checks."""
from pathlib import Path
import argparse
import json
import hashlib
import os
import re
import shutil
import godot_process
import subprocess
import tempfile
from bootstrap_native import ROOT

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--godot',default=os.environ.get('GODOT_EXE') or shutil.which('godot'))
parser.add_argument('--addon',choices=['player_runtime','vehicle_runtime','world_runtime','volumetric_water','volumetric_terrain','structures','vegetation_runtime'],default='world_runtime')
parser.add_argument('--region-storage',action='store_true',help='Exercise structure_persistence through the native region archive')
parser.add_argument('--baseline-native-ref',help='Use the selected addon DLL from this commit only in the isolated test project')
parser.add_argument('--test',choices=['owner_bounds','frame_trace','render_partitions','block_occlusion','structures_capture','model_horizon','door_content','door_animation','model_render_pages','vehicle_prototype','vehicle_horizon','boulder_horizon_native','structure_exclusion_paging','structure_exclusion_pressure','harvest_hit_native','terrain_contact_mining','vegetation_page_retirement','generation_contact_policy','connected_road_native','world_recipe_native','zombie_population','paving_blocks','terrain_placement_target','buildable_terrain','vegetation_edit_continuity','zombie_anatomy','zombie_geometry_cache','zombie_geometry_bake','zombie_awareness','actor_crossing','cave_generator_identity','water_lowering','water_raised_refill','water_structure_cache','block_solid_samples','water_refill_bank','water_return_nearby','water_pool_topology','water_static_editing','terrain_material_field','terrain_material_units','water_surface_topology','water_contact_clip','water_contact_volume','water_transfer_volume','water_inventory','water_volume_scale','water_ground_coherence','water_flow_clock','water_cut_cells','water_bucket','water_publication_scale','water_material_surface','water_shore_clipping','water_surface_continuity','regional_water_connectivity','water_single_runtime','container_store','container_drag','model_removal_protection','inventory_transfer','ladder_traversal','ground_support_surface','cache_eviction','entity_gait','road_editor_settings','vehicle_parked_renderer','vehicle_fleet','vehicle_fleet_storage','entity_renderer','actor_orders','entity_activation','entity_actor','entity_position','entity_sleeping','road_profile','road_surface_profile','terrain_locality_probe','terrain_region_cache','terrain_mesh_pressure','native_runtime','world_archive','world_persistence','terrain_planner','terrain_collision','block_lattice','block_worker','block_texture_sets','building_collision_profile','building_collision_stream','building_readiness','block_regions','block_region_store','block_region_io','block_region_checkpoints','block_region_bootstrap','partial_region_storage','region_world_archive','region_archive_reads','region_checkpoint_retention','model_transfer_scheduler','model_scheduler_pressure','model_world_bootstrap','model_focus_paging','model_focus_discovery','block_pager','block_pager_stress','region_metadata','structures','static_placements','static_model_regions','model_region_store','model_region_metadata','model_admission_pressure','model_incremental_admission','model_admission_history','model_incremental_retirement','structure_persistence','model_paging_lifecycle','settlement_network','prefab_model_attachments','prefab_transaction','prefab_staged','ground_scatter','ground_cover_state','ground_cover_picker','static_shadow_policy'])
parser.add_argument('--curved-road',action='store_true')
args=parser.parse_args()
if args.region_storage and args.test!='structure_persistence':parser.error('--region-storage requires --test structure_persistence')
if not args.godot:parser.error('Specify --godot PATH')
engine=Path(args.godot)
direct=engine.parent/'godot.windows.opt.tools.64.exe'
if direct.exists():engine=direct
build=ROOT/'.build'
build.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(prefix='release_smoke_',dir=build) as temporary:
    project=Path(temporary).resolve()
    assert build.resolve() in project.parents
    addon=project/'addons'/args.addon
    (addon/'bin').mkdir(parents=True)
    source=ROOT/'addons'/args.addon
    module='terrain_core' if args.addon=='volumetric_terrain' else args.addon
    library=f'{module}.windows.template_release.x86_64.dll'
    shutil.copy2(source/'bin'/library,addon/'bin'/library)
    baseline_commit=None
    if args.baseline_native_ref:
        baseline_commit=subprocess.check_output(['git','rev-parse','--verify',args.baseline_native_ref+'^{commit}'],cwd=ROOT,text=True).strip()
        git_root=Path(subprocess.check_output(['git','rev-parse','--show-toplevel'],cwd=ROOT,text=True).strip())
        relative=(source/'bin'/library).relative_to(git_root).as_posix()
        (addon/'bin'/library).write_bytes(subprocess.check_output(['git','show',baseline_commit+':'+relative],cwd=ROOT))
    descriptor=(source/(module+'.gdextension')).read_text().replace('template_debug','template_release')
    if args.addon=='volumetric_terrain':descriptor=descriptor.replace('terrain_core.windows.x86_64.dll',library)
    (addon/(module+'.gdextension')).write_text(descriptor)
    (project/'project.godot').write_text('config_version=5\n[application]\nconfig/name="TerraForest Native Release Test"\n')
    (project/'tests').mkdir()
    test=args.test or {'volumetric_water':'water_single_runtime','volumetric_terrain':'terrain_planner','structures':'structures'}.get(args.addon,'native_runtime')
    if test in ('frame_trace','door_animation'):
        if args.addon!='structures':parser.error(test+' requires structures')
        runtime=project/'addons/world_runtime';(runtime/'bin').mkdir(parents=True)
        if test=='frame_trace':
            for name in ('frame_trace.gd','render_trace.gd'):
                shutil.copy2(ROOT/'addons/world_runtime'/name,runtime/name)
        descriptor=ROOT/'addons/world_runtime/world_runtime.gdextension'
        (runtime/descriptor.name).write_text(descriptor.read_text().replace('template_debug','template_release'))
        shutil.copy2(ROOT/'addons/world_runtime/bin/world_runtime.windows.template_release.x86_64.dll',runtime/'bin/world_runtime.windows.template_release.x86_64.dll')
    if test in ('zombie_geometry_cache','zombie_geometry_bake'):
        if args.addon!='world_runtime':parser.error('zombie geometry checks require world_runtime')
        runtime=project/'addons/characters/runtime'
        (runtime/'assets').mkdir(parents=True)
        for name in ('zombie.gd','zombie_sleeper.gd','zombie_geometry_data.gd'):
            shutil.copy2(ROOT/'addons/characters/runtime'/name,runtime/name)
        for source_asset in (ROOT/'addons/characters/runtime/assets').glob('Zombie.*'):
            if source_asset.is_file():shutil.copy2(source_asset,runtime/'assets'/source_asset.name)
        remap=ROOT/'addons/characters/runtime/assets/Zombie.r4.glb.import'
        imported_path=re.search(r'^path="res://([^"\n]+)"',remap.read_text(),re.M).group(1)
        if not imported_path.startswith('.godot/imported/'):raise RuntimeError('Unexpected zombie import path')
        destination=project/imported_path;destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/imported_path,destination)
        if test=='zombie_geometry_bake':
            shutil.copy2(ROOT/'tests/zombie_geometry_cache.gd',project/'tests/zombie_geometry_cache.gd')
    if test=='boulder_horizon_native':
        for relative in ['woodland_mesh.gd','woodland.gdshader','boulder_fracture.gdshader','art/stone_color.trtex','art/stone_normal.trtex']:
            destination=project/'addons/world_ecosystem'/relative
            destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(ROOT/'addons/world_ecosystem'/relative,destination)
    if test=='generation_contact_policy':
        if args.addon!='volumetric_terrain':parser.error('generation_contact_policy requires volumetric_terrain')
        shutil.copy2(source/'mesh_codec.gd',addon/'mesh_codec.gd')
        baseline=project/'docs/evidence/generation_contact_native'
        baseline.mkdir(parents=True)
        shutil.copy2(ROOT/'docs/evidence/generation_contact_native/legacy_heights.bin',baseline/'legacy_heights.bin')
    if test=='cave_generator_identity':
        shutil.copy2(source/'mesh_codec.gd',addon/'mesh_codec.gd')
        baseline=project/'docs/evidence/cave_generator_v6'
        baseline.mkdir(parents=True)
        shutil.copy2(ROOT/'docs/evidence/cave_generator_v6/legacy.bin',baseline/'legacy.bin')
    if test=='world_recipe_native':
        if args.addon!='world_runtime':parser.error('world_recipe_native requires world_runtime')
        for dependency,module_name,filename in [('volumetric_terrain','terrain_core','terrain_core.windows.template_release.x86_64.dll'),('vegetation_runtime','vegetation_runtime','vegetation_runtime.windows.template_release.x86_64.dll')]:
            destination=project/'addons'/dependency
            (destination/'bin').mkdir(parents=True)
            shutil.copy2(ROOT/'addons'/dependency/'bin'/filename,destination/'bin')
            descriptor=(ROOT/'addons'/dependency/(module_name+'.gdextension')).read_text().replace('template_debug','template_release').replace('terrain_core.windows.x86_64.dll','terrain_core.windows.template_release.x86_64.dll')
            (destination/(module_name+'.gdextension')).write_text(descriptor)
        shutil.copy2(ROOT/'addons/volumetric_terrain/mesh_codec.gd',project/'addons/volumetric_terrain/mesh_codec.gd')
    if test in ['buildable_terrain','terrain_placement_target','connected_road_native','terrain_contact_mining']:
        shutil.copy2(source/'mesh_codec.gd',addon/'mesh_codec.gd')
    if test=='water_lowering':
        shutil.copy2(ROOT/'tests/water_raised_refill.gd',project/'tests/water_raised_refill.gd')
    if test=='water_refill_bank':
        shutil.copy2(ROOT/'tests/water_return_nearby.gd',project/'tests/water_return_nearby.gd')
    if test=='water_pool_topology':
        shutil.copytree(ROOT/'tests/fixtures/water_pool_topology',project/'tests/fixtures/water_pool_topology')
    if test in ('water_contact_clip','water_surface_topology'):
        shutil.copytree(ROOT/'tests/fixtures/water_contact_clip',project/'tests/fixtures/water_contact_clip')
    if test=='water_ground_coherence':
        shutil.copy2(ROOT/'tests/water_coherence_probe.gd',project/'tests/water_coherence_probe.gd')
        shutil.copytree(ROOT/'tests/fixtures/water_ground_coherence',project/'tests/fixtures/water_ground_coherence')
    if test=='water_publication_scale':
        shutil.copy2(source/'publication_budget.gd',addon/'publication_budget.gd')
    if test in ['water_lowering','water_raised_refill','water_refill_bank','water_return_nearby','water_transfer_volume','water_shore_clipping','water_bucket','water_material_surface']:
        player=project/'addons/player_runtime';(player/'bin').mkdir(parents=True)
        shutil.copy2(ROOT/'addons/player_runtime/bin/player_runtime.windows.template_release.x86_64.dll',player/'bin')
        (player/'player_runtime.gdextension').write_text((ROOT/'addons/player_runtime/player_runtime.gdextension').read_text().replace('template_debug','template_release'))
    if test=='ladder_traversal':
        if args.addon!='player_runtime':parser.error('ladder_traversal requires player_runtime')
        structure=project/'addons/structures'
        (structure/'bin').mkdir(parents=True)
        shutil.copy2(ROOT/'addons/structures/bin/structures.windows.template_release.x86_64.dll',structure/'bin')
        (structure/'structures.gdextension').write_text((ROOT/'addons/structures/structures.gdextension').read_text().replace('template_debug','template_release'))
        for relative in ['prefabs/ladder_model.tres','textures/terraforest/wood_albedo.png']:
            dest=structure/relative;dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(ROOT/'addons/structures'/relative,dest)
        # Reuse the authored texture's imported resource; no editor boot is
        # needed for this release-DLL physics test.
        remap=ROOT/'addons/structures/textures/terraforest/wood_albedo.png.import'
        shutil.copy2(remap,structure/'textures/terraforest/wood_albedo.png.import')
        imported_path=re.search(r'^path="res://([^"\n]+)"',remap.read_text(),re.M).group(1)
        if not imported_path.startswith('.godot/imported/'):raise RuntimeError('Unexpected texture import path')
        destination=project/imported_path;destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/imported_path,destination)
    if test=='model_removal_protection':
        for name in ['structures_world.gd','material_startup.gd']:
            shutil.copy2(ROOT/'addons/structures'/name,addon/name)
    if test=='water_structure_cache':
        fixture=Path('docs/evidence/water_structure_replacement/cached_water.bin.gz')
        (project/fixture).parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/fixture,project/fixture)
    if test=='cache_eviction':
        terrain=project/'addons/volumetric_terrain';terrain.mkdir(parents=True)
        for name in ['derived_cache.gd','mesh_codec.gd']:
            shutil.copy2(ROOT/'addons/volumetric_terrain'/name,terrain/name)
    if test=='entity_gait':
        for name in ['actor_mesh.gd','actor_gait.gdshader']:
            shutil.copy2(source/name,addon/name)
    if test=='terrain_planner':
        shutil.copy2(ROOT/'tests/reference_terrain_planner.gd',project/'tests/reference_terrain_planner.gd')
        for name in ['terrain_stream.gd','terrain_backend.gd','mesh_codec.gd','derived_cache.gd','generated_lakes.gd']:
            shutil.copy2(ROOT/'addons/volumetric_terrain'/name,addon/name)
        destination=project/'addons/world_runtime'
        destination.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/'addons/world_runtime/generation_mesh_handoff.gd',destination/'generation_mesh_handoff.gd')
    if test in ['terrain_material_field','terrain_material_units','terrain_locality_probe','road_surface_profile','ground_support_surface']:
        shutil.copy2(source/'mesh_codec.gd',addon/'mesh_codec.gd')
    if test in ['terrain_mesh_pressure','terrain_region_cache']:
        shutil.copy2(source/'mesh_codec.gd',addon/'mesh_codec.gd')
        fixture=Path('docs/evidence/foundation_mining/scale_16/foundation_mining.json.gz')
        (project/fixture).parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/fixture,project/fixture)
    if test=='terrain_collision':
        for name in ['mesh_codec.gd','collision_reuse.gd']:
            shutil.copy2(source/name,addon/name)
    if test in ('prefab_transaction','prefab_staged'):
        for name in ['structures_world.gd','material_startup.gd','furniture_catalog.gd','building_lod.gd']:
            shutil.copy2(source/name,addon/name)
        presentation=project/'addons/presentation'
        presentation.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/'addons/presentation/fullscreen_policy.gd',presentation/'fullscreen_policy.gd')
        destination=project/'addons/player_runtime'
        shutil.copytree(ROOT/'addons/player_runtime',destination)
        descriptor=destination/'player_runtime.gdextension'
        descriptor.write_text(descriptor.read_text().replace('template_debug','template_release'))
    if test=='prefab_model_attachments':
        shutil.copy2(source/'prefab_library.gd',addon/'prefab_library.gd')
    if args.addon=='structures':
        shutil.copytree(source/'prefabs',addon/'prefabs')
        shutil.copytree(source/'props',addon/'props')
        shutil.copytree(source/'textures',addon/'textures')
        if test in ('door_content','door_animation'):
            for path in source.glob('*.gd'):
                shutil.copy2(path,addon/path.name)
            shutil.copytree(source/'objects',addon/'objects')
            for relative in ['addons/world_runtime/world_persistence.gd','addons/world_runtime/location_capture.gd','addons/volumetric_terrain/mesh_codec.gd','addons/exploration/coal_resource.gd','addons/player_runtime/durability_catalog.gd','addons/presentation/fullscreen_policy.gd']:
                destination=project/relative;destination.parent.mkdir(parents=True,exist_ok=True)
                shutil.copy2(ROOT/relative,destination)
            shutil.copytree(ROOT/'mods/example_doors',project/'mods/example_doors')
            shutil.copytree(ROOT/'tests/fixtures/door_legacy',project/'tests/fixtures/door_legacy')
        if test in ['region_world_archive','model_world_bootstrap','model_focus_paging','model_focus_discovery']:
            for name in ['structures_world.gd','material_startup.gd']:
                shutil.copy2(source/name,addon/name)
    if test in ['block_lattice','block_texture_sets']:
        shutil.copytree(ROOT/'tests/fixtures',project/'tests/fixtures')
    if test in ['model_horizon','model_render_pages','structure_exclusion_paging','structure_exclusion_pressure','region_world_archive','region_archive_reads','region_checkpoint_retention','model_transfer_scheduler','model_scheduler_pressure','model_world_bootstrap','model_focus_paging','model_focus_discovery','block_pager','block_pager_stress']:
        destination=project/'addons/world_runtime'
        shutil.copytree(ROOT/'addons/world_runtime',destination,dirs_exist_ok=True)
        descriptor=destination/'world_runtime.gdextension'
        descriptor.write_text(descriptor.read_text().replace('template_debug','template_release'))
    if test in ['world_archive','world_persistence','structure_persistence','model_paging_lifecycle','settlement_network','region_metadata']:
        for name in (['world_runtime','volumetric_water','structures'] if test in ['structure_persistence','model_paging_lifecycle','settlement_network','region_metadata'] else ['world_runtime','volumetric_water']):
            destination=project/'addons'/name
            shutil.copytree(ROOT/'addons'/name,destination,dirs_exist_ok=True)
            descriptor=destination/(name+'.gdextension')
            descriptor.write_text(descriptor.read_text().replace('template_debug','template_release'))
    if test in ['world_persistence','structure_persistence','model_paging_lifecycle','settlement_network','region_metadata']:
        terrain=project/'addons/volumetric_terrain'
        if test in ['world_persistence','structure_persistence','model_paging_lifecycle','settlement_network','region_metadata']:
            shutil.copytree(ROOT/'addons/volumetric_terrain',terrain)
            descriptor=terrain/'terrain_core.gdextension'
            descriptor.write_text(descriptor.read_text().replace('terrain_core.windows.x86_64.dll','terrain_core.windows.template_release.x86_64.dll'))
        else:
            terrain.mkdir()
            for name in ['terrain_core.gdextension','mesh_codec.gd']:
                shutil.copy2(ROOT/'addons/volumetric_terrain'/name,terrain/name)
            shutil.copytree(ROOT/'addons/volumetric_terrain/bin',terrain/'bin')
    if test in ('prefab_transaction','prefab_staged','door_content','door_animation'):
        imported=godot_process.run([str(engine),'--headless','--editor','--path',str(project),'--import'],capture_output=True,text=True,timeout=60)
        if imported.returncode:raise RuntimeError(imported.stdout+'\n'+imported.stderr)
    test_source=ROOT/'tests'/(test+'.gd')
    shutil.copy2(test_source,project/'tests'/(test+'.gd'))
    if b'res://addons/world_runtime/check_process.gd' in test_source.read_bytes():
        runtime=project/'addons/world_runtime'
        runtime.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/'addons/world_runtime/check_process.gd',runtime/'check_process.gd')
    if test=='structure_persistence':
        presentation=project/'addons/presentation'
        presentation.mkdir(parents=True,exist_ok=True)
        shutil.copy2(ROOT/'addons/presentation/fullscreen_policy.gd',presentation/'fullscreen_policy.gd')
    if test in ('world_persistence','structure_persistence'):
        if test=='world_persistence':shutil.copy2(ROOT/'tests/terrain_storage_support.gd',project/'tests/terrain_storage_support.gd')
        remap=ROOT/'addons/volumetric_water/textures/water_ripples_normal.png.import'
        imported_paths=re.findall(r'^path(?:\.[^=]+)?="res://([^"\n]+)"',remap.read_text(),re.M)
        if not imported_paths:raise RuntimeError('Missing water texture import path')
        for imported_path in imported_paths:
            if not imported_path.startswith('.godot/imported/'):raise RuntimeError('Unexpected water texture import path')
            destination=project/imported_path
            destination.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(ROOT/imported_path,destination)
    display=['--windowed','--resolution','960x540','--rendering-method','forward_plus'] if test in {'block_texture_sets', 'vegetation_page_retirement'} else ['--headless']
    if test in ('entity_renderer','vehicle_parked_renderer','entity_gait','vegetation_edit_continuity'):display=['--fullscreen','--resolution','1920x1080','--rendering-method','forward_plus']
    command=[str(engine),*display,'--path',str(project),'--script',f'res://tests/{test}.gd']
    if test=='owner_bounds':command+=['--','--owner-bounds-native-only']
    if args.curved_road and (args.region_storage or test!='road_surface_profile'):raise SystemExit('--curved-road requires road_surface_profile without region storage')
    if args.region_storage:command+=['--','--region-storage']
    elif args.curved_road:command+=['--','--curved']
    if test in ('vehicle_horizon', 'vehicle_prototype', 'model_render_pages', 'model_horizon', 'render_partitions'):
        command.remove('--headless')
        command[1:1] = ['--windowed', '--resolution', '960x540', '--max-fps', '60', '--rendering-method', 'forward_plus']
        if test == 'vehicle_prototype':command += ['--', '--native-only']
    run=godot_process.run(command,capture_output=True,text=True,timeout=180 if args.region_storage else 120)
    log=run.stdout+'\n'+run.stderr
    print(log)
    result_test='structure_region_persistence' if args.region_storage else test
    report_name={'water':'water_release','native_runtime':'native_release'}.get(result_test,result_test+'_release')
    if args.curved_road:report_name='road_surface_profile_curved_release'
    (ROOT/'reports'/(report_name+'.log')).write_text(log,encoding='utf-8')
    report_path=project/'reports'/(result_test+'.json')
    if test in ('render_partitions','model_horizon','model_render_pages','structure_exclusion_paging','structure_exclusion_pressure','vehicle_prototype','zombie_geometry_cache','zombie_geometry_bake'):
        report_path=project/'reports'/test/'result.json'
    report=json.loads(report_path.read_text())
    report['library']=library
    report['library_sha256']=hashlib.sha256((addon/'bin'/library).read_bytes()).hexdigest()
    report['baseline_native_commit']=baseline_commit
    (ROOT/'reports'/(report_name+'.json')).write_text(json.dumps(report,indent=2))
    errors=re.search(r'(?m)^(?:SCRIPT ERROR|ERROR:|FAIL |WARNING: (?:[0-9]+ )?ObjectDB instances? (?:(?:was|were) )?leaked)',log)
    raise SystemExit(1 if run.returncode or report['failures'] or errors else 0)
