// SPDX-License-Identifier: 0BSD
#include "authoring_document.hpp"
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <algorithm>
#include <limits>

namespace terraforest {
namespace {
constexpr uint8_t MAGIC[]={84,70,65,67,1,0,0,0};
void write_le(uint8_t *p,uint64_t value,int n){for(int i=0;i<n;++i)p[i]=uint8_t(value>>(i*8));}
uint64_t read_le(const uint8_t *p,int n){uint64_t value=0;for(int i=0;i<n;++i)value|=uint64_t(p[i])<<(i*8);return value;}
uint32_t checksum(const uint8_t *p,int64_t n){uint32_t h=2166136261u;for(int64_t i=0;i<n;++i)h=(h^p[i])*16777619u;return h;}
}
PackedByteArray NativeAuthoringDocument::source_anchor(const Dictionary &source) {
    Dictionary identity=source.duplicate(true);identity.erase("model_bounds");
    Ref<HashingContext> hash;hash.instantiate();
    hash->start(HashingContext::HASH_SHA256);hash->update(UtilityFunctions::var_to_bytes(identity));return hash->finish();
}
bool NativeAuthoringDocument::configure_changes(int64_t limit) {
    if(projected_||pending_.is_valid()||limit<0||limit>STATE_LIMIT||(limit&&limit<CHANGE_HEADER+256))return false;
    change_limit_=int(limit);last_change_.clear();
    source_anchor_=limit&&asset_.is_valid()?source_anchor(source_):PackedByteArray();return true;
}
bool NativeAuthoringDocument::configure_state_budget(int64_t limit) {
    if(projected_||pending_.is_valid()||limit<256||limit>STATE_LIMIT)return false;
    if(asset_.is_valid()&&capture_state().size()>limit)return false;
    state_budget_=int(limit);return true;
}
PackedByteArray NativeAuthoringDocument::capture_change(int64_t previous) const {
    if(!change_limit_||projected_||previous<0||uint64_t(previous)!=last_from_||revision_!=last_from_+1||last_change_.is_empty()||source_anchor_.size()!=32)return {};
    PackedByteArray out;out.resize(CHANGE_HEADER+last_change_.size());auto *p=out.ptrw();
    std::copy(MAGIC,MAGIC+8,p);write_le(p+8,last_from_,8);write_le(p+16,revision_,8);
    write_le(p+24,cursor_,4);write_le(p+28,history_.size()-cursor_,4);write_le(p+32,history_bytes(),4);
    write_le(p+36,last_change_.size(),4);write_le(p+40,checksum(last_change_.ptr(),last_change_.size()),4);write_le(p+44,last_backwards_?1:0,4);
    std::copy(source_anchor_.ptr(),source_anchor_.ptr()+32,p+48);
    std::copy(last_change_.ptr(),last_change_.ptr()+last_change_.size(),p+CHANGE_HEADER);return out;
}
bool NativeAuthoringDocument::restore_projection(const PackedByteArray &bytes,int64_t revision,int64_t undo_steps,int64_t redo_steps,int64_t retained_bytes) {
    if(pending_.is_valid()||revision<0||undo_steps<0||redo_steps<0||undo_steps>STEPS||redo_steps>STEPS||undo_steps+redo_steps>STEPS||retained_bytes<0||retained_bytes>HISTORY_LIMIT)return false;
    Ref<NativeBlockPrefab> candidate;Dictionary source;PackedByteArray blocks;
    if(!decode(bytes,candidate,source)||!block_snapshot(candidate,blocks))return false;
    PackedByteArray anchor=source_anchor(source);
    asset_=candidate;source_=source;blocks_=blocks;revision_=uint64_t(revision);
    projected_=true;projected_undo_=int(undo_steps);projected_redo_=int(redo_steps);projected_history_bytes_=uint64_t(retained_bytes);
    history_.clear();cursor_=0;last_change_.clear();selection_=AABB();selected_models_.clear();source_anchor_=anchor;return true;
}
Dictionary NativeAuthoringDocument::apply_change(const PackedByteArray &bytes,int64_t expected) {
    if(!projected_||asset_.is_null()||pending_.is_valid())return result(false,"projection_required");
    if(expected>=0&&uint64_t(expected)!=revision_)return result(false,"stale_revision");
    if(bytes.size()<CHANGE_HEADER+1||bytes.size()>(change_limit_?change_limit_:STATE_LIMIT))return result(false,"invalid_change");
    const auto *p=bytes.ptr();const uint64_t before=read_le(p+8,8),after=read_le(p+16,8),undo_steps=read_le(p+24,4),redo_steps=read_le(p+28,4),retained_bytes=read_le(p+32,4),direction=read_le(p+44,4);
    if(!std::equal(MAGIC,MAGIC+8,p)||before!=revision_||before>=uint64_t(std::numeric_limits<int64_t>::max())||after!=before+1||undo_steps+redo_steps>STEPS||retained_bytes>HISTORY_LIMIT||direction>1||read_le(p+36,4)!=uint64_t(bytes.size()-CHANGE_HEADER)||read_le(p+40,4)!=checksum(p+CHANGE_HEADER,bytes.size()-CHANGE_HEADER)||source_anchor_.size()!=32||!std::equal(source_anchor_.ptr(),source_anchor_.ptr()+32,p+48))return result(false,"invalid_or_gapped_change");
    Variant value=UtilityFunctions::bytes_to_var(bytes.slice(CHANGE_HEADER));
    if(value.get_type()!=Variant::DICTIONARY||!valid_change(value))return result(false,"invalid_change_values");
    Dictionary out=replay_delta(value,direction!=0);
    if(out["ok"]==Variant(true)){projected_undo_=int(undo_steps);projected_redo_=int(redo_steps);projected_history_bytes_=retained_bytes;}
    return out;
}
}
