// SPDX-License-Identifier: 0BSD
#include "world_replay.hpp"
#include "session_journal.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/os.hpp>
namespace terraforest {
using namespace godot;
namespace {
bool native(const Ref<RefCounted> &value,const char *name){return value.is_valid()&&value->is_class(name)&&value->get_script().get_type()==Variant::NIL;}
}
void NativeWorldReplay::_bind_methods(){
    BIND_CONSTANT(VERSION);
    ClassDB::bind_method(D_METHOD("configure","terrain","water","archive"),&NativeWorldReplay::configure);
    ClassDB::bind_method(D_METHOD("pack","terrain","water"),&NativeWorldReplay::pack);
    ClassDB::bind_method(D_METHOD("inspect","product"),&NativeWorldReplay::inspect);
    ClassDB::bind_method(D_METHOD("apply","product"),&NativeWorldReplay::apply);
    ClassDB::bind_method(D_METHOD("close"),&NativeWorldReplay::close);
}
bool NativeWorldReplay::configure(const Ref<RefCounted> &terrain,const Ref<RefCounted> &water,const Ref<RefCounted> &archive){
    if(terrain_.is_valid()||!native(terrain,"TerrainCore")||!native(water,"NativeRegionalWater")||!native(archive,"NativeWorldArchive"))return false;
    terrain_=terrain;water_=water;archive_=archive;return true;
}
PackedByteArray NativeWorldReplay::pack(const PackedByteArray &terrain,const PackedByteArray &water) const{
    if(archive_.is_null()||terrain.is_empty()||water.is_empty()||terrain.size()+water.size()>NativeSessionJournal::MAX_PAYLOAD||!bool(terrain_->call("validate_replay_delta",terrain)))return {};
    Dictionary sections;sections["terrain"]=terrain;sections["volumetric_water"]=water;
    const PackedByteArray result=archive_->call("encode",sections);return result.size()<=NativeSessionJournal::MAX_PAYLOAD?result:PackedByteArray();
}
Dictionary NativeWorldReplay::inspect(const PackedByteArray &product) const{
    Dictionary failed;failed["ok"]=false;
    if(archive_.is_null()||product.is_empty()||product.size()>NativeSessionJournal::MAX_PAYLOAD)return failed;
    const Dictionary decoded=archive_->call("decode",product);if(!bool(decoded.get("ok",false)))return failed;
    const Dictionary sections=decoded["sections"];
    if(sections.size()!=2||sections.get("terrain",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY||sections.get("volumetric_water",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY)return failed;
    return terrain_->call("inspect_replay_delta",sections["terrain"]);
}
Dictionary NativeWorldReplay::apply(const PackedByteArray &product){
    Dictionary failed;failed["ok"]=false;failed["reason"]="invalid_or_unavailable";
    if(archive_.is_null()||OS::get_singleton()->get_thread_caller_id()!=OS::get_singleton()->get_main_thread_id()||product.is_empty()||product.size()>NativeSessionJournal::MAX_PAYLOAD)return failed;
    const Dictionary decoded=archive_->call("decode",product);if(!bool(decoded.get("ok",false)))return failed;
    const Dictionary sections=decoded["sections"];
    if(sections.size()!=2||sections.get("terrain",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY||sections.get("volumetric_water",Variant()).get_type()!=Variant::PACKED_BYTE_ARRAY)return failed;
    const PackedByteArray field=sections["terrain"],water=sections["volumetric_water"];
    if(!bool(terrain_->call("validate_replay_delta",field)))return failed;
    Ref<RefCounted> prepared=water_->call("prepare_replay_delta",water);
    if(prepared.is_null()||!prepared->is_class("NativeWaterReplay")||!bool(prepared->call("can_commit")))return failed;
    const Dictionary state=terrain_->call("field_patch_state");
    Dictionary installed=terrain_->call("apply_replay_delta",field,state.get("epoch",0));
    if(!bool(installed.get("ok",false)))return failed;
    const Dictionary wet=prepared->call("commit");
    if(!bool(wet.get("ok",false))){failed["reason"]="owner_thread_contract_violated";return failed;}
    installed["water"]=wet;return installed;
}
void NativeWorldReplay::close(){terrain_.unref();water_.unref();archive_.unref();}
}
