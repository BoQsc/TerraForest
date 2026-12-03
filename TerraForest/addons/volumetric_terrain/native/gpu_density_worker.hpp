// SPDX-License-Identifier: 0BSD
#pragma once
#include "density_compute.hpp"
#include "density_compute_shader.hpp"
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/classes/rendering_device.hpp>
#include <godot_cpp/classes/rd_shader_source.hpp>
#include <godot_cpp/classes/rd_shader_spirv.hpp>
#include <godot_cpp/classes/rd_uniform.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/core/memory.hpp>
#include <thread>
#include <atomic>
#include <mutex>
#include <condition_variable>
#include <deque>
#include <array>
#include <chrono>
#include <cmath>

// One local device, owned and destroyed on one dedicated thread. Geometry lanes
// submit bounded immutable batches and wait privately; scene/GPU publication
// remains on its existing owner. No rendering thread mode change is required.
class GpuDensityWorker final:public DensityCompute {
 using Clock=std::chrono::steady_clock;
 static int64_t us(Clock::time_point from){return std::chrono::duration_cast<std::chrono::microseconds>(Clock::now()-from).count();}
 struct Job {const DensityComputeCell *cells;int count;DensityComputeResult *out;bool done=false,ok=false;};
 std::mutex mutex_;std::condition_variable changed_;std::deque<Job*> queue_;
 bool stop_=false;std::thread thread_;
 godot::RenderingDevice *rd_=nullptr;godot::RID shader_,pipeline_,input_,output_,uniforms_;
 bool attempted_=false;godot::String error_;std::atomic<int64_t> validation_failures_{0};
 struct Stats {int64_t boot_us=0,upload_us=0,submit_sync_us=0,readback_us=0,calls=0,dispatches=0,cells=0,failures=0,transfer_bytes=0;} stats_;
 bool initialize(){
  if(attempted_)return rd_&&uniforms_.is_valid();attempted_=true;auto began=Clock::now();
  if(godot::OS::get_singleton()->has_feature("headless")){error_="Headless renderer: native CPU fallback";return false;}
  rd_=godot::RenderingServer::get_singleton()->create_local_rendering_device();
  if(!rd_){error_="Local RenderingDevice unavailable: native CPU fallback";return false;}
  godot::Ref<godot::RDShaderSource> source;source.instantiate();source->set_stage_source(godot::RenderingDevice::SHADER_STAGE_COMPUTE,density_compute_shader);
  auto spirv=rd_->shader_compile_spirv_from_source(source);
  error_=spirv->get_stage_compile_error(godot::RenderingDevice::SHADER_STAGE_COMPUTE);
  if(error_.is_empty()){shader_=rd_->shader_create_from_spirv(spirv,"TerraForest density reconstruction");if(shader_.is_valid())pipeline_=rd_->compute_pipeline_create(shader_);}
  if(pipeline_.is_valid()){
   using namespace godot;
   input_=rd_->storage_buffer_create(65536*sizeof(DensityComputeCell));output_=rd_->storage_buffer_create(65536*sizeof(DensityComputeResult));
   if(input_.is_valid()&&output_.is_valid()){
    TypedArray<RDUniform> uniforms;
    for(int binding=0;binding<2;binding++){Ref<RDUniform> uniform;uniform.instantiate();uniform->set_uniform_type(RenderingDevice::UNIFORM_TYPE_STORAGE_BUFFER);uniform->set_binding(binding);uniform->add_id(binding?output_:input_);uniforms.push_back(uniform);}
    uniforms_=rd_->uniform_set_create(uniforms,shader_,0);
   }
   if(!uniforms_.is_valid())error_="Compute buffer/uniform allocation refused";
  }
  stats_.boot_us+=us(began);return uniforms_.is_valid();
 }
 bool dispatch(const std::array<Job*,4> &jobs,int job_count,int cells){
  if(!initialize())return false;
  using namespace godot;auto began=Clock::now();PackedByteArray input;input.resize(int64_t(cells)*sizeof(DensityComputeCell));int64_t offset=0;
  for(int i=0;i<job_count;i++){auto *job=jobs[i];int64_t bytes=int64_t(job->count)*sizeof(DensityComputeCell);copy_bytes(input.ptrw()+offset,job->cells,bytes);offset+=bytes;}
  if(rd_->buffer_update(input_,0,input.size(),input)!=godot::OK){error_="Compute upload refused";return false;}
  stats_.upload_us+=us(began);began=Clock::now();
  PackedByteArray push;push.resize(4);push.encode_u32(0,cells);
  auto list=rd_->compute_list_begin();rd_->compute_list_bind_compute_pipeline(list,pipeline_);rd_->compute_list_bind_uniform_set(list,uniforms_,0);
  rd_->compute_list_set_push_constant(list,push,push.size());rd_->compute_list_dispatch(list,(cells+63)/64,1,1);rd_->compute_list_end();rd_->submit();rd_->sync();stats_.dispatches++;
  stats_.submit_sync_us+=us(began);began=Clock::now();auto result=rd_->buffer_get_data(output_,0,int64_t(cells)*sizeof(DensityComputeResult));
  bool good=result.size()==int64_t(cells)*sizeof(DensityComputeResult);
  if(good){offset=0;for(int i=0;i<job_count;i++){auto *job=jobs[i];int64_t bytes=int64_t(job->count)*sizeof(DensityComputeResult);copy_bytes(job->out,result.ptr()+offset,bytes);offset+=bytes;}}
  stats_.readback_us+=us(began);
  stats_.transfer_bytes+=input.size()+result.size();return good;
 }
 void run(){
  for(;;){std::array<Job*,4> jobs{};int count=0,cells=0;
   {std::unique_lock<std::mutex> lock(mutex_);changed_.wait(lock,[&]{return stop_||!queue_.empty();});if(queue_.empty()&&stop_)break;
    // Merge only already-ready columns. No extra collection delay, no larger
    // buffer and no change to the original per-column publication order.
    while(!queue_.empty()&&count<4&&cells+queue_.front()->count<=65536){jobs[count]=queue_.front();queue_.pop_front();cells+=jobs[count++]->count;}
   }
   bool ok=dispatch(jobs,count,cells);
   {std::lock_guard<std::mutex> lock(mutex_);stats_.calls+=count;stats_.cells+=cells;stats_.failures+=ok?0:count;for(int i=0;i<count;i++){jobs[i]->ok=ok;jobs[i]->done=true;}}changed_.notify_all();
  }
  if(rd_){if(uniforms_.is_valid())rd_->free_rid(uniforms_);if(output_.is_valid())rd_->free_rid(output_);if(input_.is_valid())rd_->free_rid(input_);if(pipeline_.is_valid())rd_->free_rid(pipeline_);if(shader_.is_valid())rd_->free_rid(shader_);memdelete(rd_);rd_=nullptr;}
 }
public:
 GpuDensityWorker():thread_([this]{run();}){}
 ~GpuDensityWorker(){ {std::lock_guard<std::mutex> lock(mutex_);stop_=true;}changed_.notify_all();thread_.join(); }
 bool reconstruct(const DensityComputeCell *cells,int count,DensityComputeResult *out)override{
  if(count==0)return true;if(count<0||count>65536)return false;
  Job job{cells,count,out};std::unique_lock<std::mutex> lock(mutex_);if(stop_||queue_.size()>=4)return false;
  queue_.push_back(&job);changed_.notify_all();changed_.wait(lock,[&]{return job.done;});lock.unlock();
  if(!job.ok)return false;
  auto invalid=[&]{validation_failures_++;return false;};
  for(int i=0;i<count;i++){
   const auto &r=out[i];if(r.count<1||r.count>4)return invalid();u32 covered=0;
   for(u32 j=0;j<r.count;j++){
    const auto &v=r.vertices[j];u32 edges=v.mask>>8;
    if((v.mask&255)!=cells[i].signs||!edges||(edges&covered)||(edges&~4095u))return invalid();covered|=edges;
    const auto p=v.position,n=v.normal;
    if(!std::isfinite(p.x+p.y+p.z+n.x+n.y+n.z)||p.x<0||p.y<0||p.z<0||p.x>1||p.y>1||p.z>1||ab(dot(n,n)-1)>1e-4f)return invalid();
   }
   static constexpr int ends[12][2]={{0,1},{2,3},{4,5},{6,7},{0,2},{1,3},{4,6},{5,7},{0,4},{1,5},{2,6},{3,7}};
   u32 crossing=0;for(int e=0;e<12;e++)if(((cells[i].signs>>ends[e][0])&1)!=((cells[i].signs>>ends[e][1])&1))crossing|=1u<<e;
   if(covered!=crossing)return invalid();
  }
  return true;
 }
 godot::Dictionary profile(){
  // Called only after all geometry lanes have joined. The device thread is idle.
  std::lock_guard<std::mutex> lock(mutex_);godot::Dictionary d;
  d["calls"]=stats_.calls;d["dispatches"]=stats_.dispatches;d["cells"]=stats_.cells;d["failures"]=stats_.failures+validation_failures_.load();d["validation_failures"]=validation_failures_.load();d["boot_us"]=stats_.boot_us;
  d["upload_us"]=stats_.upload_us;d["submit_sync_us"]=stats_.submit_sync_us;d["readback_us"]=stats_.readback_us;
  d["transfer_bytes"]=stats_.transfer_bytes;d["error"]=error_;d["scope"]="Cumulative local-device wall clocks, including transfer/sync; not GPU timestamp queries";return d;
 }
};
