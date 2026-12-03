// SPDX-License-Identifier: 0BSD
#pragma once
#include "block_world.hpp"
#include "static_batch.hpp"
#include <memory>
namespace terraforest {
// One bounded native candidate across blocks and all model owners. Preparation
// changes no live records; publication exposes no partially installed member.
class NativeStructurePatchTransaction : public RefCounted {
    GDCLASS(NativeStructurePatchTransaction,RefCounted)
    struct Pending;
    std::unique_ptr<Pending> pending_,published_;
    bool busy_=false;
    bool current() const;
    void publish_changes(const Pending &work);
protected:
    static void _bind_methods();
public:
    NativeStructurePatchTransaction();
    ~NativeStructurePatchTransaction();
    Dictionary begin(NativeBlockWorld *blocks,const PackedByteArray &cells,int64_t block_revision,int64_t block_epoch,const Dictionary &collections,const Dictionary &models,const Dictionary &model_states);
    Dictionary commit(bool defer_notifications=false,const Callable &guard=Callable());
    bool publish();
    bool cancel();
};
}
