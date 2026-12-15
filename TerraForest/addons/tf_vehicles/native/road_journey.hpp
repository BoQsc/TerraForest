// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <vector>
namespace terraforest {
// Published roads are a planning graph, never authority to bypass live collision.
// This planner supplies controls only; NativeDrivingPolicy remains the sole
// chassis integrator. Walking to/from the car uses NativeActorNavigator.
class NativeRoadJourney : public godot::RefCounted {
    GDCLASS(NativeRoadJourney, godot::RefCounted)
    struct Edge {int to; double cost,width;};
    struct Road {godot::Vector3 a,b; double width; std::vector<double> cuts;};
    std::vector<Road> roads;
    std::vector<godot::Vector3> nodes;
    std::vector<std::vector<Edge>> edges;
    godot::PackedVector3Array path;
    godot::Dictionary solve(godot::Vector3 start,godot::Vector3 destination,double maximum_snap,godot::Vector3 heading,const godot::Vector3 *closure)const;
    int cursor=0;
    double stalled=0;
    godot::Vector3 last_position;
    bool observed=false;
    godot::String state="unavailable";
protected:
    static void _bind_methods();
public:
    godot::Dictionary configure(const godot::Array &published_roads,double stop_spacing=0);
    godot::Dictionary configure_service(const godot::Array &published_roads);
    godot::PackedVector3Array get_stops()const;
    godot::PackedVector3Array connected_stops(godot::Vector3 start,double maximum_snap)const;
    godot::Dictionary round_trip_stops(godot::Vector3 start,double maximum_snap)const;
    godot::Dictionary route(godot::Vector3 start,godot::Vector3 destination,double maximum_snap,godot::Vector3 heading=godot::Vector3()) const;
    godot::PackedVector3Array service_stops(godot::Vector3 home,godot::Vector3 target,double limit)const;
    godot::PackedVector3Array pickup_stops(godot::Vector3 frontage,godot::Vector3 counter)const;
    godot::Dictionary diversion(godot::Vector3 start,godot::Vector3 destination,godot::Vector3 heading,godot::Vector3 closure)const;
    bool follow(const godot::PackedVector3Array &points);
    bool resume(const godot::PackedVector3Array &points,int waypoint);
    godot::Dictionary advance(godot::Transform3D pose,godot::Vector3 velocity,double delta,bool ready,bool clear);
    godot::String get_state()const{return state;}
    godot::PackedVector3Array get_path()const{return path;}
};
}
