// SPDX-License-Identifier: 0BSD
#include "player_replica.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
#include <godot_cpp/classes/os.hpp>
#include <algorithm>
#include <cmath>
#include <cstring>
namespace terraforest {
using namespace godot;using namespace replication;
void NativePlayerReplica::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","ready","water","ladders"),&NativePlayerReplica::configure,DEFVAL(nullptr));
    ClassDB::bind_method(D_METHOD("configure_presentation","spawn","retire"),&NativePlayerReplica::configure_presentation);
    ClassDB::bind_method(D_METHOD("prepare_spawn","body","origin"),&NativePlayerReplica::prepare_spawn);
    ClassDB::bind_method(D_METHOD("respawn_actor","entity","generation"),&NativePlayerReplica::respawn_actor);
    ClassDB::bind_method(D_METHOD("attach","entity","generation","body","mode","motor"),&NativePlayerReplica::attach,DEFVAL(Ref<NativePlayerMovement>()));
    ClassDB::bind_method(D_METHOD("detach","entity","generation"),&NativePlayerReplica::detach);
    ClassDB::bind_method(D_METHOD("resume_input","entity","generation"),&NativePlayerReplica::resume_input);
    ClassDB::bind_method(D_METHOD("reset_prediction","entity","generation"),&NativePlayerReplica::reset_prediction);
    ClassDB::bind_method(D_METHOD("set_view","view"),&NativePlayerReplica::set_view);
    ClassDB::bind_method(D_METHOD("resynchronization_required"),&NativePlayerReplica::resynchronization_required);
    ClassDB::bind_static_method("NativePlayerReplica",D_METHOD("make_input","sequence","direction","yaw","pitch","flags","vertical","view"),&NativePlayerReplica::make_input,DEFVAL(0.),DEFVAL(int64_t(0)));
    ClassDB::bind_method(D_METHOD("submit_input","entity","generation","packet"),&NativePlayerReplica::submit_input);
    ClassDB::bind_method(D_METHOD("input_packet","entity"),&NativePlayerReplica::input_packet);
    ClassDB::bind_method(D_METHOD("predict","entity","input","view"),&NativePlayerReplica::predict);
    ClassDB::bind_method(D_METHOD("authority_tick","tick","view"),&NativePlayerReplica::authority_tick);
    ClassDB::bind_method(D_METHOD("present","server_tick"),&NativePlayerReplica::present);
    ClassDB::bind_method(D_METHOD("presentation_offset","entity","delta"),&NativePlayerReplica::presentation_offset);
    ClassDB::bind_method(D_METHOD("actor_state","entity"),&NativePlayerReplica::actor_state);
    ClassDB::bind_method(D_METHOD("action_pose","entity","generation"),&NativePlayerReplica::action_pose);
    ClassDB::bind_method(D_METHOD("physical_positions"),&NativePlayerReplica::physical_positions);
    ClassDB::bind_method(D_METHOD("replication_description"),&NativePlayerReplica::replication_description);
    ClassDB::bind_method(D_METHOD("drain_records"),&NativePlayerReplica::drain_records);
    ClassDB::bind_method(D_METHOD("view_records","bytes","collision_ready"),&NativePlayerReplica::view_records);
    ClassDB::bind_method(D_METHOD("presentation_sample"),&NativePlayerReplica::presentation_sample);
    ClassDB::bind_method(D_METHOD("apply_records","bytes"),&NativePlayerReplica::apply_records);
    ClassDB::bind_method(D_METHOD("stats"),&NativePlayerReplica::stats);
    BIND_ENUM_CONSTANT(AUTHORITY);BIND_ENUM_CONSTANT(PREDICTED);BIND_ENUM_CONSTANT(REMOTE);
    BIND_ENUM_CONSTANT(SPRINT);BIND_ENUM_CONSTANT(JUMP);BIND_ENUM_CONSTANT(CROUCH);
    BIND_CONSTANT(INPUT_BYTES);BIND_CONSTANT(HISTORY);BIND_CONSTANT(PENDING);BIND_CONSTANT(REPLAY_STEPS);BIND_CONSTANT(RECORD_BYTES);
    BIND_CONSTANT(BODY_LAYER);BIND_CONSTANT(WORLD_MASK);
}
bool NativePlayerReplica::decode_input(const PackedByteArray &bytes,Input &input,int offset){
    if(offset<0||bytes.size()-offset<INPUT_BYTES)return false;auto *p=bytes.ptr()+offset;
    input.sequence=u32(p);input.flags=u32(p+4);input.direction=Vector3(f32(p+8),0,f32(p+12));input.yaw=f32(p+16);input.pitch=f32(p+20);input.vertical=f32(p+24);input.view=u32(p+28);
    return !(input.flags&~7u)&&input.direction.is_finite()&&input.direction.length_squared()<=1.00001&&std::isfinite(input.yaw)&&std::abs(input.yaw)<=1000000&&std::isfinite(input.pitch)&&std::abs(input.pitch)<=1.571&&std::isfinite(input.vertical)&&std::abs(input.vertical)<=1;
}
PackedByteArray NativePlayerReplica::encode_input(const Input &input){PackedByteArray bytes;bytes.resize(INPUT_BYTES);auto *p=bytes.ptrw();u32(p,input.sequence);u32(p+4,input.flags);f32(p+8,input.direction.x);f32(p+12,input.direction.z);f32(p+16,input.yaw);f32(p+20,input.pitch);f32(p+24,input.vertical);u32(p+28,input.view);return bytes;}
PackedByteArray NativePlayerReplica::make_input(int64_t sequence,Vector3 direction,double yaw,double pitch,int64_t flags,double vertical,int64_t view){
    if(sequence<0||sequence>UINT32_MAX||view<0||view>UINT32_MAX||flags<0||flags>7||!direction.is_finite()||std::abs(direction.y)>.00001||!std::isfinite(yaw)||!std::isfinite(pitch)||!std::isfinite(vertical))return {};
    if(direction.length_squared()>1)direction.normalize();Input value{uint32_t(sequence),uint32_t(flags),uint32_t(view),direction,float(yaw),float(pitch),float(vertical)};auto bytes=encode_input(value);Input check;return decode_input(bytes,check)?bytes:PackedByteArray();
}
bool NativePlayerReplica::configure(const Callable &ready,const Callable &water,Node3D *ladders){if(configured_||!ready.is_valid()||!water.is_valid())return false;ready_=ready;water_=water;ladders_=ladders?ladders->get_instance_id():ObjectID();configured_=true;return true;}
bool NativePlayerReplica::configure_presentation(const Callable &spawn,const Callable &retire){if(!spawn.is_valid()||!retire.is_valid()||spawn_.is_valid())return false;spawn_=spawn;retire_=retire;return true;}
void NativePlayerReplica::cache_presentation(Actor &actor,Node3D *root){
    if(!root)return;
    auto child=[&](const char *name)->Node3D *{
        if(!root->has_meta(name))return nullptr;
        Variant value=root->get_meta(name,Variant());if(value.get_type()!=Variant::INT)return nullptr;
        auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(ObjectID(uint64_t(int64_t(value)))));
        return node&&root->is_ancestor_of(node)?node:nullptr;
    };
    if(!ObjectDB::get_instance(actor.view_pivot)){auto *node=child("_tf_player_view");if(node)actor.view_pivot=node->get_instance_id();}
    if(!ObjectDB::get_instance(actor.visual)){auto *node=child("_tf_player_visual");if(node){actor.visual=node->get_instance_id();actor.visual_scale=node->get_scale();}}
    if(!ObjectDB::get_instance(actor.pose)){
        auto *node=child("_tf_player_pose");
        if(!node&&root->has_method("present_motion"))node=root;
        if(node&&node->has_method("present_motion"))actor.pose=node->get_instance_id();
    }
}
void NativePlayerReplica::present_pose(Actor &actor,double pitch,bool crouched,Vector3 velocity,bool grounded){
    auto *pose=ObjectDB::get_instance(actor.pose);
    if(pose){pose->call("present_motion",velocity,grounded,crouched,pitch);return;}
    auto *view=Object::cast_to<Node3D>(ObjectDB::get_instance(actor.view_pivot));
    if(view)view->set_rotation(Vector3(real_t(pitch),0,0));
    auto *visual=Object::cast_to<Node3D>(ObjectDB::get_instance(actor.visual));
    if(visual)visual->set_scale(actor.visual_scale*Vector3(1,crouched?1.1/1.8:1.,1));
}
void NativePlayerReplica::correct_visual(Actor &actor,Vector3 before,Vector3 after){
    const Vector3 correction=before-after;
    if(correction.length_squared()<1e-10)return;
    ++corrections_;largest_correction_=std::max(largest_correction_,double(correction.length()));
    // Physics is corrected immediately. Only the rendered view carries this
    // bounded residual; teleports/fresh views must never glide through geometry.
    actor.visual_offset+=correction;
    if(correction.length_squared()>4.||actor.visual_offset.length_squared()>4.)actor.visual_offset=Vector3();
}
Vector3 NativePlayerReplica::presentation_offset(int64_t entity,double delta){
    auto found=actors_.find(entity);
    if(found==actors_.end()||found->second.mode!=PREDICTED||!std::isfinite(delta)||delta<0)return {};
    auto &offset=found->second.visual_offset;
    if(delta>.25){offset=Vector3();return {};}
    const Vector3 current=offset;
    offset*=real_t(std::exp(-delta*20.));
    if(offset.length_squared()<1e-8)offset=Vector3();
    return current;
}
bool NativePlayerReplica::attach(int64_t entity,int64_t generation,Node3D *body,int64_t mode,const Ref<NativePlayerMovement> &motor){
    if(!configured_||entity<=0||generation<1||generation>UINT32_MAX||!body||!body->is_inside_tree()||mode<AUTHORITY||mode>REMOTE||(!actors_.count(entity)&&actors_.size()>=8192))return false;
    auto old=actors_.find(entity);if(old!=actors_.end()&&generation<=old->second.generation)return false;
    for(auto &entry:actors_)if(uint64_t(entry.second.node)==body->get_instance_id())return false;
    if(mode!=REMOTE&&!Object::cast_to<CharacterBody3D>(body))return false;
    PackedByteArray retained;
    if(motor.is_valid()){
        if(mode==REMOTE)return false;
        Variant driver=motor->has_meta("_tf_player_motor_owner")?motor->get_meta("_tf_player_motor_owner"):Variant();
        if(driver.get_type()==Variant::INT&&int64_t(driver)!=0&&ObjectDB::get_instance(ObjectID(uint64_t(int64_t(driver)))))return false;
        retained=motor->capture_motion(Object::cast_to<CharacterBody3D>(body));if(retained.is_empty())return false;
    }
    if(mode!=REMOTE){
        Variant driver=body->has_meta("_tf_player_integrator")?body->get_meta("_tf_player_integrator"):Variant();
        // RefCounted ObjectIDs use the high bit; their signed script form can
        // be negative. Test nonzero identity rather than a positive integer.
        if(driver.get_type()==Variant::INT&&int64_t(driver)!=0&&uint64_t(int64_t(driver))!=get_instance_id()&&ObjectDB::get_instance(ObjectID(uint64_t(int64_t(driver)))))return false;
        body->set_meta("_tf_player_integrator",int64_t(get_instance_id()));
        // Keep terrain/model/parked-vehicle collision. Network pawns use a
        // separate layer, so peer bodies cannot introduce prediction-only push.
        auto *physical=Object::cast_to<CharacterBody3D>(body);physical->set_collision_layer(BODY_LAYER);physical->set_collision_mask(WORLD_MASK);
    }
    Actor actor;actor.generation=uint32_t(generation);actor.mode=int(mode);actor.node=body->get_instance_id();actor.view=has_view_?expected_view_:0;actor.refresh_contacts=has_view_;
    cache_presentation(actor,body);
    if(mode!=REMOTE){
        if(motor.is_valid())actor.motor=motor;else actor.motor.instantiate();
        actor.motor->configure_ladders(Object::cast_to<Node3D>(ObjectDB::get_instance(ladders_)));
        if(motor.is_valid()){
            actor.motor->set_simulation_tick(0);
            if(!actor.motor->restore_motion(Object::cast_to<CharacterBody3D>(body),retained)){body->remove_meta("_tf_player_integrator");return false;}
        }else actor.motor->update_crouch(Object::cast_to<CharacterBody3D>(body),false);
        actor.motor->set_meta("_tf_player_motor_owner",int64_t(get_instance_id()));
    }
    actors_[entity]=std::move(actor);if(mode==AUTHORITY)record(entity,actors_.at(entity));return true;
}
bool NativePlayerReplica::detach(int64_t entity,int64_t generation){auto i=actors_.find(entity);if(i==actors_.end()||generation!=i->second.generation)return false;auto &actor=i->second;if(actor.mode==AUTHORITY&&actor.record.size()==RECORD_BYTES){auto *p=actor.record.ptrw();u32(p+28,0);u32(p+12,++actor.revision);dirty_.insert(entity);}auto *node=ObjectDB::get_instance(actor.node);if(node&&int64_t(node->get_meta("_tf_player_integrator",0))==int64_t(get_instance_id()))node->remove_meta("_tf_player_integrator");if(actor.motor.is_valid()&&int64_t(actor.motor->get_meta("_tf_player_motor_owner",0))==int64_t(get_instance_id()))actor.motor->remove_meta("_tf_player_motor_owner");actor.node=ObjectID();actor.pending.clear();actor.samples.clear();actor.replaying=false;return true;}
Dictionary NativePlayerReplica::prepare_spawn(CharacterBody3D *body,Vector3 origin){
    return place_on_support(body,origin,false);
}
bool NativePlayerReplica::respawn_actor(int64_t entity,int64_t generation){
    auto it=actors_.find(entity);
    if(it==actors_.end()||it->second.mode!=AUTHORITY||it->second.generation!=generation)return false;
    auto &actor=it->second;
    auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));
    if(!body||!body->has_meta("_tf_return_spawn")||body->has_meta("_tf_session_carrier"))return false;
    const Variant spawn=body->get_meta("_tf_return_spawn");
    if(spawn.get_type()!=Variant::VECTOR3||!bool(place_on_support(body,spawn,true)["ok"]))return false;
    body->set_velocity(Vector3());actor.refresh_contacts=true;
    body->remove_meta("_tf_return_spawn");
    record(entity,actor);
    return true;
}
Dictionary NativePlayerReplica::place_on_support(CharacterBody3D *body,Vector3 origin,bool returning){
    Dictionary result;result["ok"]=false;
    if(OS::get_singleton()->get_thread_caller_id()!=OS::get_singleton()->get_main_thread_id()||!configured_||!body||!body->is_inside_tree()||!origin.is_finite()||origin.length_squared()>1e14)return result;
    const int64_t integrator=body->get_meta("_tf_player_integrator",int64_t(0));
    if(!returning&&integrator&&ObjectDB::get_instance(ObjectID(uint64_t(integrator))))return result;
    CollisionShape3D *collider=nullptr;CapsuleShape3D *capsule=nullptr;
    for(int i=0;i<body->get_child_count();++i){
        auto *candidate=Object::cast_to<CollisionShape3D>(body->get_child(i));
        if(candidate&&!candidate->is_disabled()){
            auto *shape=Object::cast_to<CapsuleShape3D>(candidate->get_shape().ptr());
            if(shape){collider=candidate;capsule=shape;break;}
        }
    }
    if(!capsule||body->get_world_3d().is_null())return result;
    auto *space=body->get_world_3d()->get_direct_space_state();if(!space)return result;
    Ref<PhysicsRayQueryParameters3D> ray;ray.instantiate();ray->set_collision_mask(WORLD_MASK);
    Ref<PhysicsShapeQueryParameters3D> shape;shape.instantiate();shape->set_shape(collider->get_shape());shape->set_collision_mask(WORLD_MASK);shape->set_margin(.004);
    TypedArray<RID> excluded;excluded.push_back(body->get_rid());ray->set_exclude(excluded);shape->set_exclude(excluded);
    const double radius=capsule->get_radius(),height=capsule->get_height();
    // Admission and return use 25 bounded native candidates, no script spatial scan or
    // second physics integrator. Missing support/readiness refuses admission.
    for(int index=0;index<25;++index){
        Vector3 point=origin;
        if(index){const double angle=(index-1)%8*0.7853981633974483,distance=((index-1)/8+1)*1.5;point+=Vector3(std::cos(angle)*distance,0,std::sin(angle)*distance);}
        ray->set_from(point+Vector3(0,2,0));ray->set_to(point-Vector3(0,128,0));
        const Dictionary hit=space->intersect_ray(ray);if(hit.is_empty())continue;
        const Vector3 normal=hit["normal"];if(normal.y<std::cos(body->get_floor_max_angle()))continue;
        // A capsule needs extra vertical clearance on an inclined support
        // plane. The real shape query still validates irregular geometry.
        point=Vector3(hit["position"])+Vector3(0,.02+radius*(1.0/normal.y-1.0),0);
        const AABB bounds(point+Vector3(-radius,-.05,-radius),Vector3(radius*2,height+.05,radius*2));
        const Variant available=ready_.call(bounds);if(available.get_type()!=Variant::BOOL||!bool(available))continue;
        if(returning){
            Variant depth=water_.call(point);
            if((depth.get_type()!=Variant::FLOAT&&depth.get_type()!=Variant::INT)||!std::isfinite(double(depth))||double(depth)!=0)continue;
        }
        bool occupied=false;
        for(const auto &[id,actor]:actors_){
            if(actor.mode==REMOTE)continue;
            auto *other=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));if(!other)continue;
            if(other==body)continue;
            const auto delta=other->get_global_position()-point;
            if(delta.x*delta.x+delta.z*delta.z<(radius*2+.1)*(radius*2+.1)&&std::abs(delta.y)<height){occupied=true;break;}
        }
        if(occupied)continue;
        auto transform=body->get_global_transform();transform.origin=point;shape->set_transform(transform*collider->get_transform());
        if(!space->intersect_shape(shape,1).is_empty())continue;
        body->set_global_position(point);result["ok"]=true;result["position"]=point;result["candidates"]=index+1;return result;
    }
    return result;
}
bool NativePlayerReplica::ready(CharacterBody3D *body,double delta) const {
    if(!ready_.is_valid())return false;
    AABB bounds(body->get_global_position()+Vector3(-.34,-body->get_floor_snap_length(),-.34),Vector3(.68,1.8+body->get_floor_snap_length()+.3,.68));
    bounds=bounds.grow(std::max(2.,double(body->get_velocity().length())*delta)+.05);Variant result=ready_.call(bounds);return result.get_type()==Variant::BOOL&&bool(result);
}
bool NativePlayerReplica::resume_input(int64_t entity,int64_t generation){
    auto i=actors_.find(entity);
    if(i==actors_.end()||i->second.mode!=AUTHORITY||generation!=i->second.generation||!ObjectDB::get_instance(i->second.node))return false;
    auto &actor=i->second;actor.pending.clear();actor.has_sequence=false;actor.started=false;
    // The motor still steps while the next view's input is in flight.
    // Neutralize movement and actions without turning the pawn toward zero.
    Input idle;
    idle.yaw=actor.held.yaw;idle.pitch=actor.pitch;
    actor.missing=0;actor.held=idle;actor.ack=0;actor.next=0;
    record(entity,actor);return true;
}
bool NativePlayerReplica::reset_prediction(int64_t entity,int64_t generation){
    auto i=actors_.find(entity);
    if(i==actors_.end()||i->second.mode!=PREDICTED||generation!=i->second.generation||!ObjectDB::get_instance(i->second.node))return false;
    auto &actor=i->second;actor.has_sequence=false;actor.has_receipt=false;actor.has_snapshot=false;
    actor.replaying=false;actor.replay_state.clear();actor.visual_offset=Vector3();needs_resync_=false;
    for(auto &slot:actor.history)slot=History();
    return true;
}
bool NativePlayerReplica::set_view(int64_t view){
    if(view<1||view>UINT32_MAX||(has_view_&&uint32_t(view)<expected_view_))return false;
    if(has_view_&&uint32_t(view)==expected_view_)return true;
    has_view_=true;expected_view_=uint32_t(view);needs_resync_=false;
    for(auto &entry:actors_){auto &actor=entry.second;
        // The motion lane may already have crossed this reliable world fence.
        if(actor.mode==REMOTE&&actor.view>=expected_view_)continue;
        actor.view=expected_view_;actor.refresh_contacts=true;
        if(actor.mode==AUTHORITY){resume_input(entry.first,actor.generation);}
        else if(actor.mode==PREDICTED){reset_prediction(entry.first,actor.generation);}
        else{actor.samples.clear();actor.has_snapshot=false;}
    }
    return true;
}
bool NativePlayerReplica::step(Actor &actor,const Input &input,uint64_t tick,uint64_t view){
    auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));if(!body||actor.motor.is_null()||!water_.is_valid())return false;
    // Acknowledge inputs during defeat without moving the pawn or allowing
    // pending movement to build up behind the return to a loaded spawn.
    if(body->has_meta("_tf_return_spawn")){
        actor.motor_tick=tick;actor.view=view;actor.refresh_contacts=true;
        actor.motor->set_simulation_tick(int64_t(tick));body->set_velocity(Vector3());++steps_;return true;
    }
    // The local seat binding is installed by the admitted session only. Continue
    // consuming and acknowledging inputs, but let the vehicle own integration.
    // Never accept a vehicle transform or an occupant identity from input bytes.
    const StringName carrier_key("_tf_session_carrier");
    if(body->has_meta(carrier_key)){
        auto *carrier=Object::cast_to<Node3D>(ObjectDB::get_instance(ObjectID(uint64_t(body->get_meta(carrier_key)))));
        if(carrier && carrier->is_inside_tree()){
            actor.motor_tick=tick;actor.view=view;actor.pitch=input.pitch;actor.refresh_contacts=true;
            actor.motor->set_simulation_tick(int64_t(tick));body->set_velocity(Vector3());
            body->set_global_position(carrier->get_global_position());++steps_;return true;
        }
    }
    constexpr double delta=1./60.;auto rotation=body->get_global_rotation();rotation.y=input.yaw;body->set_global_rotation(rotation);actor.pitch=input.pitch;
    actor.motor->set_simulation_tick(int64_t(tick));actor.motor->update_crouch(body,input.flags&CROUCH);
    if(actor.refresh_contacts&&!actor.motor->refresh_contacts(body))return false;
    Variant wet=water_.call(body->get_global_position()+Vector3(0,1.1,0));if(wet.get_type()!=Variant::FLOAT&&wet.get_type()!=Variant::INT)return false;double depth=wet;if(!std::isfinite(depth)||depth<0)return false;
    Vector3 direction=body->get_global_basis().xform(input.direction);
    if(!actor.motor->prepare_movement(body,direction,delta,input.flags&SPRINT,input.flags&JUMP,depth,input.vertical))return false;
    actor.motor_tick=tick;actor.view=view;
    if(!ready(body,delta)){body->set_velocity(Vector3());return false;}
    if(!actor.motor->integrate_prepared(body,delta))return false;
    present_pose(actor,input.pitch,actor.motor->is_crouched(),body->get_velocity(),body->is_on_floor());actor.refresh_contacts=false;++steps_;return true;
}
bool NativePlayerReplica::submit_input(int64_t entity,int64_t generation,const PackedByteArray &packet){
    auto i=actors_.find(entity);if(i==actors_.end()||i->second.mode!=AUTHORITY||generation!=i->second.generation||packet.is_empty()||packet.size()%INPUT_BYTES||packet.size()>INPUT_BYTES*3){++rejected_;return false;}
    std::array<Input,3> staged;int count=packet.size()/INPUT_BYTES;
    for(int at=0;at<count;at++)if(!decode_input(packet,staged[at],at*INPUT_BYTES)||staged[at].view!=(has_view_?expected_view_:0)){++rejected_;return false;}
    for(int at=1;at<count;at++)if(staged[at-1].sequence-staged[at].sequence!=1){++rejected_;return false;}
    auto &actor=i->second;
    if(!actor.has_sequence){actor.next=staged[count-1].sequence;actor.has_sequence=true;}
    for(int at=count-1;at>=0;at--){auto &input=staged[at];if(input.sequence!=actor.next&&!newer(input.sequence,actor.next))continue;if(uint32_t(input.sequence-actor.next)>=PENDING){++rejected_;continue;}actor.pending.emplace(input.sequence,input);}
    peak_pending_=std::max(peak_pending_,uint64_t(actor.pending.size()));return true;
}
bool NativePlayerReplica::authority_tick(int64_t tick,int64_t view){
    if(!configured_||tick<0||tick>UINT32_MAX||view<0||(has_view_&&uint64_t(view)!=expected_view_)||(has_authority_tick_&&uint32_t(tick)!=authority_tick_+1))return false;
    has_authority_tick_=true;authority_tick_=uint32_t(tick);bool ok=true;
    for(auto &entry:actors_){auto &actor=entry.second;if(actor.mode!=AUTHORITY||!ObjectDB::get_instance(actor.node))continue;
        Input input=actor.held;
        if(actor.has_sequence){
            auto queued=actor.pending.find(actor.next);
            // The authority held the last input during a short gap. Match late copies
            // against those ticks instead of playing them again before a release.
            // Only retire a contiguous, identical prefix with a real successor.
            // One fresh sample still drives exactly one motor step this tick.
            constexpr uint32_t hold_ticks=6;
            for(uint32_t n=0;actor.missing<=hold_ticks && n<actor.missing && queued!=actor.pending.end();++n){
                const Input &late=queued->second;
                if(late.flags!=input.flags || late.direction!=input.direction || late.vertical!=input.vertical ||
                   late.yaw!=input.yaw || late.pitch!=input.pitch || late.view!=input.view)break;
                auto next=actor.pending.find(late.sequence+1);
                if(next==actor.pending.end())break;
                actor.pending.erase(queued);
                queued=next;
            }
            // Sequence numbers name client samples, not server ticks. Do not
            // acknowledge nonexistent future samples while the peer is late.
            // Redundancy normally fills gaps; a lost gap can skip to the nearest
            // bounded pending sample, then reconciliation corrects that motion.
            if(queued==actor.pending.end()&&!actor.pending.empty()){
                uint32_t distance=PENDING;
                for(auto candidate=actor.pending.begin();candidate!=actor.pending.end();++candidate){uint32_t gap=candidate->first-actor.next;if(gap<distance){distance=gap;queued=candidate;}}
            }
            if(queued!=actor.pending.end()){input=queued->second;actor.ack=input.sequence;actor.next=input.sequence+1;actor.pending.erase(queued);actor.missing=0;actor.started=true;}
            else{++actor.missing;++missing_;if(actor.missing>hold_ticks){input.direction=Vector3();input.flags=0;input.vertical=0;}}
            actor.held=input;
        }
        ok=step(actor,input,actor.motor_tick+1,uint64_t(view))&&ok;actor.server_tick=uint32_t(tick);record(entry.first,actor);
    }return ok;
}
void NativePlayerReplica::record(uint64_t id,Actor &actor){
    auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));if(!body)return;auto state=actor.motor->capture_motion(body);if(state.size()!=48)return;
    actor.record.resize(RECORD_BYTES);auto *p=actor.record.ptrw();header(p,id,actor.generation,++actor.revision,body->get_global_position(),ALIVE);
    u32(p+32,actor.server_tick);u32(p+36,actor.ack);u64(p+40,actor.view);f32(p+48,actor.pitch);u32(p+52,actor.started?1:0);std::memcpy(p+56,state.ptr(),48);dirty_.insert(id);
}
PackedByteArray NativePlayerReplica::input_packet(int64_t entity) const {
    PackedByteArray result;auto i=actors_.find(entity);if(i==actors_.end()||i->second.mode!=PREDICTED||!i->second.has_sequence)return result;
    for(uint32_t offset=0;offset<3;offset++){uint32_t seq=i->second.head-offset;auto &slot=i->second.history[seq%HISTORY];if(!slot.valid||slot.sequence!=seq)break;result.append_array(encode_input(slot.input));}return result;
}
bool NativePlayerReplica::restore_replay(Actor &actor,int budget){
    if(!actor.replaying)return true;auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));if(!body||!ready(body,1./60.))return false;
    auto current=actor.motor->capture_motion(body);uint64_t current_tick=actor.motor_tick;const Vector3 before=body->get_global_position();
    auto &first=actor.history[actor.replay_next%HISTORY];if(!first.valid||first.sequence!=actor.replay_next){actor.replaying=false;needs_resync_=true;return false;}
    actor.motor->set_simulation_tick(int64_t(first.tick-1));if(!actor.motor->restore_motion(body,actor.replay_state))return false;
    int count=0;bool ok=true;
    while(count<budget){auto &slot=actor.history[actor.replay_next%HISTORY];if(!slot.valid||slot.sequence!=actor.replay_next||slot.view!=actor.view){ok=false;needs_resync_=true;break;}
        if(!step(actor,slot.input,slot.tick,slot.view)){ok=false;break;}slot.state=actor.motor->capture_motion(body);actor.replay_state=slot.state;uint32_t done=actor.replay_next++;++replays_;++count;
        if(done==actor.head){actor.replaying=false;break;}
    }
    if(!ok||actor.replaying){actor.motor->set_simulation_tick(int64_t(current_tick));actor.motor->restore_motion(body,current);actor.motor_tick=current_tick;}
    else correct_visual(actor,before,body->get_global_position());
    if(!ok)actor.replaying=false;return ok;
}
bool NativePlayerReplica::predict(int64_t entity,const PackedByteArray &bytes,int64_t view){
    auto i=actors_.find(entity);Input input;if(i==actors_.end()||i->second.mode!=PREDICTED||view<0||bytes.size()!=INPUT_BYTES||!decode_input(bytes,input)||input.view!=(has_view_?expected_view_:0)||(has_view_&&uint64_t(view)!=expected_view_)){++rejected_;return false;}
    auto &actor=i->second;if(actor.has_sequence&&input.sequence!=actor.head+1){++rejected_;return false;}
    if(needs_resync_||(has_view_&&!actor.has_snapshot))return false;
    if(actor.replaying&&!restore_replay(actor,REPLAY_STEPS))return false;
    if(!step(actor,input,actor.motor_tick+1,uint64_t(view)))return false;
    actor.head=input.sequence;actor.has_sequence=true;auto &slot=actor.history[input.sequence%HISTORY];slot={true,input.sequence,actor.motor_tick,uint64_t(view),input,actor.motor->capture_motion(Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node)))};return true;
}
bool NativePlayerReplica::reconcile(Actor &actor,const uint8_t *p){
    uint32_t ack=u32(p+36);uint64_t view=u64(p+40);
    if(!actor.has_sequence){
        PackedByteArray initial;initial.resize(48);std::memcpy(initial.ptrw(),p+56,48);
        NativePlayerMovement::Motion motion;if(!NativePlayerMovement::decode_motion(initial,motion))return false;
        const AABB target(motion.position+Vector3(-2.39,-2.4,-2.39),Vector3(4.78,6.6,4.78));
        Variant available=ready_.call(target);
        auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));
        if(!body||available.get_type()!=Variant::BOOL||!bool(available))return false;
        actor.motor->set_simulation_tick(u32(p+32));
        if(!actor.motor->restore_motion(body,initial))return false;
        actor.view=view;actor.server_tick=u32(p+32);actor.motor_tick=actor.server_tick;
        actor.ack=ack;actor.pitch=f32(p+48);actor.replaying=false;actor.visual_offset=Vector3();return true;
    }
    if(!u32(p+52))return true;
    if(newer(ack,actor.head)||view!=actor.view)return false;
    if(actor.has_receipt&&ack!=actor.ack&&!newer(ack,actor.ack))return true;
    auto &slot=actor.history[ack%HISTORY];if(!slot.valid||slot.sequence!=ack||slot.view!=view){needs_resync_=true;return false;}
    PackedByteArray state;state.resize(48);std::memcpy(state.ptrw(),p+56,48);
    actor.ack=ack;actor.has_receipt=true;actor.server_tick=u32(p+32);
    if(state==slot.state)return true;
    if(ack==actor.head){auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));if(!body||!ready(body,1./60.))return false;const Vector3 before=body->get_global_position();actor.motor->set_simulation_tick(int64_t(slot.tick));if(!actor.motor->restore_motion(body,state))return false;correct_visual(actor,before,body->get_global_position());slot.state=state;actor.replaying=false;return true;}
    actor.replay_state=state;actor.replay_next=ack+1;actor.replaying=true;return true;
}
bool NativePlayerReplica::valid_records(const PackedByteArray &bytes){
    if(bytes.is_empty()||bytes.size()%RECORD_BYTES||bytes.size()>MAX_PACKET)return false;std::set<uint64_t> batch;
    for(int at=0;at<bytes.size();at+=RECORD_BYTES){auto *p=bytes.ptr()+at;PackedByteArray state=bytes.slice(at+56,at+104);NativePlayerMovement::Motion motion;
        if(!header_valid(p)||u32(p+28)==3||!batch.insert(u64(p)).second||!NativePlayerMovement::decode_motion(state,motion)||vector(p+16).distance_squared_to(motion.position)>.000001||!std::isfinite(f32(p+48))||std::abs(f32(p+48))>1.571||u32(p+52)>1||u64(p+40)>INT64_MAX)return false;
    }
    return true;
}
bool NativePlayerReplica::existing_remote(const uint8_t *p) const {
    auto i=actors_.find(u64(p));
    return i!=actors_.end()&&i->second.mode==REMOTE&&i->second.generation==u32(p+8)&&ObjectDB::get_instance(i->second.node);
}
PackedByteArray NativePlayerReplica::view_records(const PackedByteArray &bytes,bool collision_ready) const {
    if(!has_view_||bytes.is_empty()||bytes.size()%RECORD_BYTES||bytes.size()>MAX_PACKET)return {};
    bool filter=!collision_ready;
    for(int at=0;at<bytes.size();at+=RECORD_BYTES){
        const auto *p=bytes.ptr()+at;
        if(!(u32(p+28)&ALIVE))continue;
        const auto view=u64(p+40);
        if(view<expected_view_||view>UINT32_MAX)return {};
        if(view>expected_view_)filter=true;
    }
    if(!filter)return bytes;
    // Validate the entire packet before selecting any part. Let the ordinary
    // registry sequence and acknowledge only the rows actually delivered.
    if(!valid_records(bytes))return {};
    PackedByteArray result;
    for(int at=0;at<bytes.size();at+=RECORD_BYTES){
        if(existing_remote(bytes.ptr()+at))result.append_array(bytes.slice(at,at+RECORD_BYTES));
    }
    return result;
}
bool NativePlayerReplica::apply_records(const PackedByteArray &bytes){
    if(!valid_records(bytes))return false;
    if(has_view_)for(int at=0;at<bytes.size();at+=RECORD_BYTES){
        const auto *p=bytes.ptr()+at;
        if(!(u32(p+28)&ALIVE))continue;
        const auto view=u64(p+40);
        if(view<expected_view_||view>UINT32_MAX||(view!=expected_view_&&!existing_remote(p)))return false;
    }
    bool ok=true;
    for(int at=0;at<bytes.size();at+=RECORD_BYTES){auto *p=bytes.ptr()+at;uint64_t id=u64(p);uint32_t generation=u32(p+8),revision=u32(p+12),flags=u32(p+28);auto i=actors_.find(id);
        if(i!=actors_.end()&&(generation<i->second.generation||(generation==i->second.generation&&i->second.has_snapshot&&revision!=i->second.received_revision&&!newer(revision,i->second.received_revision))))continue;
        if(!(flags&ALIVE)){
            if(i==actors_.end()){if(actors_.size()>=8192)return false;Actor tombstone;tombstone.generation=generation;tombstone.mode=REMOTE;actors_[id]=std::move(tombstone);i=actors_.find(id);}
            auto &actor=i->second;if(actor.mode==AUTHORITY)return false;if(ObjectDB::get_instance(actor.node)&&retire_.is_valid())retire_.call(int64_t(id),int64_t(actor.generation),flags==HIDDEN);actor.node=ObjectID();actor.samples.clear();actor.replaying=false;actor.received_revision=revision;actor.has_snapshot=true;actor.retired=flags==0;continue;
        }
        if(i!=actors_.end()&&generation==i->second.generation&&i->second.retired)continue;
        if(i==actors_.end()||generation>i->second.generation||!ObjectDB::get_instance(i->second.node)){
            if(i!=actors_.end()&&generation>i->second.generation&&ObjectDB::get_instance(i->second.node)&&retire_.is_valid())retire_.call(int64_t(id),int64_t(i->second.generation),false);
            if(!spawn_.is_valid())return false;Variant made=spawn_.call(int64_t(id),int64_t(generation));Object *object=made;auto *node=Object::cast_to<Node3D>(object);if(!node)return false;
            if(i!=actors_.end()&&generation==i->second.generation){i->second.node=node->get_instance_id();i->second.mode=REMOTE;i->second.samples.clear();i->second.view_pivot=ObjectID();i->second.visual=ObjectID();i->second.pose=ObjectID();}
            else if(!attach(int64_t(id),generation,node,REMOTE))return false;i=actors_.find(id);
        }
        auto &actor=i->second;if(actor.mode==AUTHORITY)return false;
        if(actor.mode==PREDICTED){if(!reconcile(actor,p)){ok=false;continue;}}
        else {
            auto *root=Object::cast_to<Node3D>(ObjectDB::get_instance(actor.node));
            cache_presentation(actor,root);
            if(u64(p+40)<actor.view||(actor.has_snapshot&&revision==actor.received_revision&&!actor.samples.empty()))continue;
            PackedByteArray state=bytes.slice(at+56,at+104);uint32_t tick=u32(p+32);
            if(!actor.samples.empty()&&!newer(tick,actor.samples.back().tick))continue;
            if(actor.view!=u64(p+40))actor.samples.clear();
            actor.samples.push_back({tick,state,f32(p+48)});while(actor.samples.size()>32)actor.samples.pop_front();actor.server_tick=tick;actor.view=u64(p+40);
        }
        const auto sample=u32(p+32);
        if(presentation_sample_<0||newer(sample,uint32_t(presentation_sample_)))presentation_sample_=sample;
        actor.received_revision=revision;actor.has_snapshot=true;
    }return ok;
}
void NativePlayerReplica::present(double server_tick){
    if(!std::isfinite(server_tick)||server_tick<0||server_tick>UINT32_MAX)return;
    const uint32_t now=uint32_t(server_tick);const double fraction=server_tick-double(now);
    auto distance=[&](uint32_t tick){uint32_t bits=tick-now;int64_t signed_ticks=bits<0x80000000u?int64_t(bits):int64_t(bits)-0x100000000ll;return double(signed_ticks)-fraction;};
    constexpr double stale_ticks=12.;
    for(auto &entry:actors_){auto &actor=entry.second;if(actor.mode!=REMOTE||!uint64_t(actor.node))continue;auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(actor.node));if(!node)continue;
        // Between views hold only the last rendered transform. No old samples
        // cross the edit, and another edit cannot extend the stale deadline.
        if(actor.samples.empty()){
            if(distance(actor.server_tick)<-stale_ticks)node->hide();
            continue;
        }
        while(actor.samples.size()>2&&distance(actor.samples[1].tick)<=0)actor.samples.pop_front();auto &a=actor.samples.front();auto &b=actor.samples.size()>1?actor.samples[1]:actor.samples.front();
        NativePlayerMovement::Motion left,right;if(!NativePlayerMovement::decode_motion(a.state,left)||!NativePlayerMovement::decode_motion(b.state,right))continue;Vector3 position=left.position;double yaw=left.yaw,pitch=a.pitch;
        if(b.tick!=a.tick&&distance(a.tick)<0){double alpha=std::clamp(-distance(a.tick)/double(uint32_t(b.tick-a.tick)),0.,1.);position=position.lerp(right.position,real_t(alpha));yaw=Math::lerp_angle(yaw,double(right.yaw),alpha);pitch=Math::lerp(double(a.pitch),double(b.pitch),alpha);}
        if(distance(b.tick)<0){position=right.position+right.velocity*real_t(std::min(3.,-distance(b.tick))/60.);yaw=right.yaw;pitch=b.pitch;}
        node->set_global_position(position);auto rotation=node->get_global_rotation();rotation.y=yaw;node->set_global_rotation(rotation);node->set_visible(distance(b.tick)>=-stale_ticks);
        present_pose(actor,pitch,(right.flags&1)!=0,right.velocity,(right.flags&2)!=0);
    }
}
Dictionary NativePlayerReplica::action_pose(int64_t entity,int64_t generation) const {
    Dictionary result;result["ok"]=false;
    auto found=actors_.find(entity);if(found==actors_.end()||generation!=found->second.generation||found->second.mode!=AUTHORITY)return result;
    const auto &actor=found->second;auto *body=Object::cast_to<CharacterBody3D>(ObjectDB::get_instance(actor.node));
    if(!body||!body->is_inside_tree()||actor.motor.is_null())return result;
    // Same physical standing/crouch eye heights as the normal R11 controller.
    // Cosmetic avatar transforms and client-provided rays have no authority.
    const auto origin=body->get_global_position()+Vector3(0,actor.motor->is_crouched()?1.0:1.68,0);
    const auto direction=(body->get_global_basis()*Basis(Vector3(1,0,0),actor.pitch)).xform(Vector3(0,0,-1)).normalized();
    result["ok"]=true;result["origin"]=origin;result["direction"]=direction;
    result["input_ready"]=actor.started;result["ack"]=int64_t(actor.ack);result["view"]=int64_t(actor.view);return result;
}
Dictionary NativePlayerReplica::actor_state(int64_t entity) const {
    Dictionary d;auto i=actors_.find(entity);d["ok"]=i!=actors_.end()&&ObjectDB::get_instance(i->second.node);
    if(!bool(d["ok"]))return d;auto &actor=i->second;
    d["generation"]=int64_t(actor.generation);d["mode"]=actor.mode;d["ack"]=int64_t(actor.ack);
    d["server_tick"]=int64_t(actor.server_tick);d["view"]=int64_t(actor.view);
    d["pending"]=int64_t(actor.pending.size());d["replaying"]=actor.replaying;
    d["samples"]=int64_t(actor.samples.size());d["baseline"]=actor.has_snapshot;
    d["input_ready"]=actor.mode==AUTHORITY?actor.started:(actor.mode==PREDICTED&&actor.has_snapshot&&actor.has_receipt&&!actor.replaying&&!needs_resync_);
    d["has_input"]=actor.has_sequence;d["head"]=int64_t(actor.head);
    if(actor.mode==AUTHORITY){d["control_direction"]=actor.held.direction;d["control_flags"]=int64_t(actor.held.flags);}
    d["position"]=Object::cast_to<Node3D>(ObjectDB::get_instance(actor.node))->get_global_position();return d;
}
PackedVector3Array NativePlayerReplica::physical_positions() const {
    PackedVector3Array points;
    for(const auto &entry:actors_)if(entry.second.mode!=REMOTE){
        auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(entry.second.node));if(!node)continue;
        const Variant spawn=node->get_meta("_tf_return_spawn",false);
        points.push_back(spawn.get_type()==Variant::VECTOR3?Vector3(spawn):node->get_global_position());
    }
    return points;
}
Dictionary NativePlayerReplica::replication_description() const {Dictionary d=NativePlayerMovement::motion_description();d["codec"]="terraforest.player";d["version"]=2;d["record_bytes"]=RECORD_BYTES;d["record_header_bytes"]=HEADER;d["input_bytes"]=INPUT_BYTES;d["history"]=HISTORY;d["pending"]=PENDING;d["replay_steps"]=REPLAY_STEPS;d["physics_hz"]=60;d["motion_hz"]=20;d["body_layer"]=BODY_LAYER;d["world_mask"]=WORLD_MASK;return d;}
PackedByteArray NativePlayerReplica::drain_records(){PackedByteArray bytes;for(auto id:dirty_)bytes.append_array(actors_.at(id).record);dirty_.clear();return bytes;}
Dictionary NativePlayerReplica::stats() const {Dictionary d;d["actors"]=int64_t(actors_.size());d["steps"]=int64_t(steps_);d["replays"]=int64_t(replays_);d["rejected"]=int64_t(rejected_);d["missing_inputs"]=int64_t(missing_);d["peak_pending"]=int64_t(peak_pending_);d["resync_required"]=needs_resync_;d["corrections"]=int64_t(corrections_);d["largest_correction"]=largest_correction_;return d;}
}
