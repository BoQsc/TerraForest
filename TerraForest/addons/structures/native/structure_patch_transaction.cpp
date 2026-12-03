// SPDX-License-Identifier: 0BSD
#include "structure_patch_transaction.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <climits>
namespace terraforest {
namespace {
Dictionary fail(const char *reason){Dictionary out;out["ok"]=false;out["reason"]=reason;return out;}
bool plain(Node3D *node,const StringName &type){return node&&node->get_class()==type&&node->get_script().get_type()==Variant::NIL&&(node->is_inside_tree()?node->get_global_transform():node->get_transform())==Transform3D();}
}
struct NativeStructurePatchTransaction::Pending {
    uint64_t block_id=0,block_revision=0,block_epoch=0,block_mutation=0;
    NativeBlockWorld::CellPatchPlan cells;
    struct Model {
        uint64_t id=0,revision=0;
        PackedByteArray prototype;
        NativeStaticBatch::PlacementPatchPlan plan;
    };
    std::vector<Model> models;
};
NativeStructurePatchTransaction::NativeStructurePatchTransaction()=default;
NativeStructurePatchTransaction::~NativeStructurePatchTransaction()=default;
void NativeStructurePatchTransaction::_bind_methods(){
    ClassDB::bind_method(D_METHOD("begin","blocks","cells","block_revision","block_epoch","collections","models","model_states"),&NativeStructurePatchTransaction::begin);
    ClassDB::bind_method(D_METHOD("commit","defer_notifications","guard"),&NativeStructurePatchTransaction::commit,DEFVAL(false),DEFVAL(Callable()));
    ClassDB::bind_method(D_METHOD("publish"),&NativeStructurePatchTransaction::publish);
    ClassDB::bind_method(D_METHOD("cancel"),&NativeStructurePatchTransaction::cancel);
}
bool NativeStructurePatchTransaction::current() const {
    if(!pending_)return false;
    const auto &p=*pending_;auto *blocks=Object::cast_to<NativeBlockWorld>(ObjectDB::get_instance(p.block_id));
    if(!plain(blocks,"NativeBlockWorld")||blocks->storage_epoch!=p.block_epoch||blocks->content_revision!=p.block_revision||blocks->mutation_revision!=p.block_mutation||blocks->unavailable_region(p.cells.bounds))return false;
    for(const auto &stage:p.models){
        auto *batch=Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(stage.id));
        if(!plain(batch,"NativeStaticBatch")||batch->edit_revision!=stage.revision||batch->admission||batch->collection_retirement||batch->defer_change_signal||batch->placement_patch_prototype()!=stage.prototype)return false;
        // A runtime owner can protect an identity without editing geometry.
        for(auto id:stage.plan.changed)if(batch->removal_protected.count(id)||batch->visual_hidden.count(id))return false;
    }
    return true;
}
Dictionary NativeStructurePatchTransaction::begin(NativeBlockWorld *blocks,const PackedByteArray &cells,int64_t revision,int64_t epoch,const Dictionary &collections,const Dictionary &models,const Dictionary &states){
    if(busy_||pending_||published_)return fail("transaction_busy");
    if(!plain(blocks,"NativeBlockWorld")||revision<0||epoch<0||uint64_t(revision)!=blocks->content_revision||uint64_t(epoch)!=blocks->storage_epoch||blocks->content_revision>=uint64_t(INT64_MAX)||collections.size()>16||collections.size()!=models.size()||models.size()!=states.size())return fail("invalid_or_stale_owners");
    int64_t bytes=cells.size();Array keys=models.keys();
    for(int i=0;i<keys.size();++i){
        if(keys[i].get_type()!=Variant::STRING||!collections.has(keys[i])||!states.has(keys[i])||models[keys[i]].get_type()!=Variant::PACKED_BYTE_ARRAY)return fail("invalid_model_members");
        bytes+=PackedByteArray(models[keys[i]]).size();
    }
    if(bytes>1024*1024)return fail("aggregate_byte_limit");
    auto next=std::make_unique<Pending>();auto &p=*next;
    p.block_id=blocks->get_instance_id();p.block_revision=uint64_t(revision);p.block_epoch=uint64_t(epoch);p.block_mutation=blocks->mutation_revision;
    if(!blocks->prepare_cell_patch(cells,p.cells))return fail("invalid_or_unavailable_cells");
    size_t desired=0,existing=0;
    for(int i=0;i<keys.size();++i){
        auto *batch=Object::cast_to<NativeStaticBatch>(collections[keys[i]]);
        if(!plain(batch,"NativeStaticBatch")||batch->asset_id!=String(keys[i])||states[keys[i]].get_type()!=Variant::DICTIONARY)return fail("invalid_model_owner");
        Dictionary state=states[keys[i]];
        if(state.size()!=2||state.get("owner",Variant()).get_type()!=Variant::INT||state.get("revision",Variant()).get_type()!=Variant::INT)return fail("invalid_model_state");
        Pending::Model stage;stage.id=batch->get_instance_id();stage.revision=batch->edit_revision;stage.prototype=batch->placement_patch_prototype();
        Dictionary result=batch->prepare_placement_patch(models[keys[i]],state["revision"],state["owner"],stage.plan);
        if(result["ok"]!=Variant(true)||stage.plan.bounds!=p.cells.bounds)return fail("invalid_or_stale_model_patch");
        desired+=stage.plan.desired_count;existing+=stage.plan.current_count;
        if(desired>128||existing>128)return fail("site_instance_limit");
        p.models.push_back(std::move(stage));
    }
    pending_=std::move(next);Dictionary out;out["ok"]=true;out["status"]="ready";return out;
}
Dictionary NativeStructurePatchTransaction::commit(bool defer_notifications,const Callable &guard){
    if(busy_||!pending_)return fail("transaction_unavailable");
    busy_=true;struct Release{bool &value;~Release(){value=false;}}release{busy_};
    auto refuse=[&](){pending_.reset();return fail("owners_or_admission_changed");};
    if(!current())return refuse();
    auto *blocks=Object::cast_to<NativeBlockWorld>(ObjectDB::get_instance(pending_->block_id));
    if(pending_->cells.changes&&!blocks->admits_edit(pending_->cells.changed_bounds))return refuse();
    if(guard.is_valid()){
        const Variant accepted=guard.call();
        if(accepted.get_type()!=Variant::BOOL||!bool(accepted))return refuse();
    }
    if(!current())return refuse();
    // Admission may execute arbitrary scene code. All owners are re-resolved
    // and validated afterwards; no scripts occur during record installation.
    auto work=std::move(pending_);auto &p=*work;
    blocks=Object::cast_to<NativeBlockWorld>(ObjectDB::get_instance(p.block_id));
    blocks->install_cell_patch(p.cells);
    int model_changes=0;
    for(auto &stage:p.models){
        auto *batch=Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(stage.id));
        batch->install_placement_patch(stage.plan);model_changes+=int(stage.plan.changed.size());
        if(!stage.plan.changed.empty()){
            ++batch->edit_revision;batch->survey_saved_identity=String();batch->invalidate_collision_readiness();
            batch->pending_obstacles=true;batch->pending_obstacles_global=true;
            for(auto id:stage.plan.changed)batch->change_world_render(id);
        }
    }
    // Query bounds of every member agree before renderer/tree notifications.
    for(auto &stage:p.models)if(!stage.plan.changed.empty())Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(stage.id))->refresh_collision_bounds(stage.plan.touched);
    Dictionary out;out["ok"]=true;out["status"]="committed";out["changes"]=p.cells.changes;out["model_changes"]=model_changes;out["bounds"]=p.cells.bounds;
    if(defer_notifications)published_=std::move(work);else publish_changes(p);
    return out;
}
void NativeStructurePatchTransaction::publish_changes(const Pending &p){
    for(const auto &stage:p.models)if(!stage.plan.changed.empty())if(auto *batch=Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(stage.id)))batch->rebuild(stage.plan.touched,true);
    if(p.cells.changes){
        if(auto *node=ObjectDB::get_instance(p.block_id))node->emit_signal("cells_changed",p.cells.changed_bounds);
        if(auto *node=ObjectDB::get_instance(p.block_id))node->emit_signal("changed");
    }
    for(const auto &stage:p.models)if(!stage.plan.changed.empty()){
        if(auto *node=Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(stage.id)))node->publish_notifications(true);
    }
}
bool NativeStructurePatchTransaction::publish(){
    if(busy_||!published_)return false;
    busy_=true;struct Release{bool &value;~Release(){value=false;}}release{busy_};
    auto work=std::move(published_);publish_changes(*work);return true;
}
bool NativeStructurePatchTransaction::cancel(){if(busy_||published_)return false;pending_.reset();return true;}
}
