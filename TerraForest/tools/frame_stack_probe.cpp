// SPDX-License-Identifier: 0BSD
// Original bounded Windows diagnostic. No injection, system trace or policy change.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>
#include <dbghelp.h>
#include <cstdio>
#include <cstdint>
#include <cstring>
#include <algorithm>
#include <vector>
#include <set>
#include <atomic>

namespace {
constexpr unsigned LIMIT=8192, DEPTH=24, STACK_BYTES=65536;
struct Sample {uint64_t qpc, cycles, pc[DEPTH]; uint32_t hold_us, unwind_us, depth, error;};
struct Snapshot {Sample sample;CONTEXT context;uint64_t base;SIZE_T bytes;unsigned char data[STACK_BYTES];};
constexpr unsigned SNAPSHOT_LIMIT=4096; // At most 262 MiB; never written to disk.
LARGE_INTEGER frequency;
uint64_t clock_now(){LARGE_INTEGER t;QueryPerformanceCounter(&t);return t.QuadPart;}
uint32_t elapsed_us(uint64_t a){return uint32_t((clock_now()-a)*1000000/frequency.QuadPart);}
HANDLE target;
uint64_t stack_base;
SIZE_T stack_size;
unsigned char stack_copy[STACK_BYTES];

// StackWalk sees only the captured stack and image sections, never a live,
// changing stack or heap. Unwinding and symbol loading happen AFTER resuming.
BOOL CALLBACK read_snapshot(HANDLE process,DWORD64 address,PVOID data,DWORD size,LPDWORD read){
    *read=0;
    if(address>=stack_base && address-stack_base<=stack_size && size<=stack_size-(address-stack_base)){
        memcpy(data,stack_copy+address-stack_base,size);*read=size;return TRUE;
    }
    MEMORY_BASIC_INFORMATION memory{};
    if(!VirtualQueryEx(process,reinterpret_cast<void*>(address),&memory,sizeof(memory)) || memory.Type!=MEM_IMAGE)return FALSE;
    SIZE_T count=0;BOOL ok=ReadProcessMemory(process,reinterpret_cast<void*>(address),data,size,&count);*read=DWORD(count);return ok;
}
DWORD parent_of(DWORD pid){
    HANDLE snapshot=CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS,0);if(snapshot==INVALID_HANDLE_VALUE)return 0;
    PROCESSENTRY32 entry{};entry.dwSize=sizeof(entry);DWORD parent=0;
    for(BOOL ok=Process32First(snapshot,&entry);ok;ok=Process32Next(snapshot,&entry))if(entry.th32ProcessID==pid){parent=entry.th32ParentProcessID;break;}
    CloseHandle(snapshot);return parent;
}
HANDLE main_thread(DWORD pid,DWORD &id){
    HANDLE snapshot=CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD,0);if(snapshot==INVALID_HANDLE_VALUE)return nullptr;
    THREADENTRY32 entry{};entry.dwSize=sizeof(entry);HANDLE best=nullptr;uint64_t earliest=UINT64_MAX;
    for(BOOL ok=Thread32First(snapshot,&entry);ok;ok=Thread32Next(snapshot,&entry)){
        if(entry.th32OwnerProcessID!=pid)continue;
        HANDLE thread=OpenThread(THREAD_SUSPEND_RESUME|THREAD_GET_CONTEXT|THREAD_QUERY_INFORMATION,FALSE,entry.th32ThreadID);
        FILETIME created,exit,kernel,user;
        if(thread && GetThreadTimes(thread,&created,&exit,&kernel,&user)){
            uint64_t stamp=(uint64_t(created.dwHighDateTime)<<32)|created.dwLowDateTime;
            if(stamp<earliest){if(best)CloseHandle(best);best=thread;earliest=stamp;id=entry.th32ThreadID;continue;}
        }
        if(thread)CloseHandle(thread);
    }
    CloseHandle(snapshot);return best;
}
void unwind(HANDLE thread,CONTEXT context,Sample &sample){
    if(sample.error || !context.Rip)return;
    uint64_t began=clock_now();
    sample.pc[sample.depth++]=context.Rip;
    STACKFRAME64 frame{};frame.AddrPC.Offset=context.Rip;frame.AddrPC.Mode=AddrModeFlat;
    frame.AddrStack.Offset=context.Rsp;frame.AddrStack.Mode=AddrModeFlat;
    frame.AddrFrame.Offset=context.Rbp;frame.AddrFrame.Mode=AddrModeFlat;
    for(unsigned n=0;n<DEPTH*2 && sample.depth<DEPTH;++n){
        if(!StackWalk64(IMAGE_FILE_MACHINE_AMD64,target,thread,&frame,&context,read_snapshot,SymFunctionTableAccess64,SymGetModuleBase64,nullptr) || !frame.AddrPC.Offset)break;
        if(frame.AddrPC.Offset==sample.pc[sample.depth-1])continue;
        sample.pc[sample.depth++]=frame.AddrPC.Offset;
    }
    sample.unwind_us=elapsed_us(began);
}
Sample capture(HANDLE thread,Snapshot *snapshot=nullptr){
    Sample sample{};CONTEXT context{};context.ContextFlags=CONTEXT_FULL;
    MEMORY_BASIC_INFORMATION memory{};SIZE_T copied=0;stack_size=0;
    uint64_t began=clock_now();sample.qpc=began;
    DWORD previous=SuspendThread(thread);
    if(previous==DWORD(-1)){sample.error=GetLastError();if(snapshot)snapshot->sample=sample;return sample;}
    // Nothing here allocates, symbolizes, prints, unwinds or acquires a game lock.
    if(previous==0 && GetThreadContext(thread,&context)){
        sample.qpc=clock_now();
        stack_base=context.Rsp;
        if(VirtualQueryEx(target,reinterpret_cast<void*>(stack_base),&memory,sizeof(memory)) && memory.State==MEM_COMMIT){
            SIZE_T available=reinterpret_cast<uint64_t>(memory.BaseAddress)+memory.RegionSize-stack_base;
            SIZE_T amount=std::min<SIZE_T>(STACK_BYTES,available);
            if(ReadProcessMemory(target,reinterpret_cast<void*>(stack_base),stack_copy,amount,&copied))stack_size=copied;
        }
        QueryThreadCycleTime(thread,&sample.cycles);
    }else sample.error=previous?ERROR_BUSY:GetLastError();
    DWORD resumed=ResumeThread(thread); // Undo exactly our one suspension.
    sample.hold_us=elapsed_us(began);
    if(resumed==DWORD(-1)){sample.error=GetLastError();if(snapshot)snapshot->sample=sample;return sample;}
    if(snapshot){
        snapshot->context=context;snapshot->base=stack_base;snapshot->bytes=stack_size;
        memcpy(snapshot->data,stack_copy,stack_size);snapshot->sample=sample;
    }else{
        unwind(thread,context,sample);
    }
    return sample;
}
std::vector<Sample> decode(HANDLE thread,const std::vector<Snapshot>&snapshots){
    std::vector<Sample> samples;samples.reserve(snapshots.size());
    for(const auto &snapshot:snapshots){
        stack_base=snapshot.base;stack_size=snapshot.bytes;memcpy(stack_copy,snapshot.data,stack_size);
        Sample sample=snapshot.sample;unwind(thread,snapshot.context,sample);samples.push_back(sample);
    }
    return samples;
}
bool exists(const wchar_t *path){return GetFileAttributesW(path)!=INVALID_FILE_ATTRIBUTES;}
void quote(FILE *file,const char *s){
    fputc('"',file);for(;*s;++s){unsigned char c=*s;if(c=='"'||c=='\\')fputc('\\',file);if(c>=32)fputc(c,file);}
    fputc('"',file);
}
int save(const wchar_t *output,const std::vector<Sample>&samples,DWORD pid,DWORD tid,bool overflow){
    FILE *file=_wfopen(output,L"wb");if(!file)return 20;
    fprintf(file,"{\"kind\":\"header\",\"schema\":1,\"pid\":%lu,\"thread\":%lu,\"frequency\":%lld,\"overflow\":%s,\"symbol_scope\":\"Local image/export symbols only; missing private symbols remain unresolved. Nearest symbol displacement is retained.\"}\n",pid,tid,frequency.QuadPart,overflow?"true":"false");
    std::set<uint64_t> addresses;
    for(const auto &s:samples){
        fprintf(file,"{\"kind\":\"sample\",\"qpc\":%llu,\"cycles\":%llu,\"hold_us\":%u,\"unwind_us\":%u,\"error\":%u,\"pc\":[",s.qpc,s.cycles,s.hold_us,s.unwind_us,s.error);
        for(unsigned n=0;n<s.depth;++n){fprintf(file,"%s\"%llx\"",n?",":"",s.pc[n]);addresses.insert(s.pc[n]);}fprintf(file,"]}\n");
    }
    for(uint64_t address:addresses){
        if(ftell(file)>8*1024*1024-2048){fclose(file);return 21;}
        IMAGEHLP_MODULE64 module{};module.SizeOfStruct=sizeof(module);
        bool mapped=SymGetModuleInfo64(target,address,&module);
        alignas(SYMBOL_INFO) char storage[sizeof(SYMBOL_INFO)+512]{};
        auto symbol=reinterpret_cast<SYMBOL_INFO*>(storage);symbol->SizeOfStruct=sizeof(SYMBOL_INFO);symbol->MaxNameLen=511;
        DWORD64 displacement=0;bool named=SymFromAddr(target,address,&displacement,symbol);
        fprintf(file,"{\"kind\":\"symbol\",\"pc\":\"%llx\",\"module\":",address);quote(file,mapped?module.ModuleName:"");
        fprintf(file,",\"module_base\":\"%llx\",\"rva\":\"%llx\",\"symbol\":",mapped?module.BaseOfImage:0,mapped?address-module.BaseOfImage:0);quote(file,named?symbol->Name:"");
        fprintf(file,",\"displacement\":%llu}\n",displacement);
    }
    bool good=!ferror(file) && ftell(file)<8*1024*1024;fclose(file);return good?0:21;
}
bool symbols(){
    // Explicit local path: do not inherit symbol servers or fetch external files.
    SymSetOptions(SYMOPT_DEFERRED_LOADS|SYMOPT_FAIL_CRITICAL_ERRORS|SYMOPT_NO_PROMPTS|SYMOPT_UNDNAME);
    return SymInitialize(target,".",TRUE);
}
}

extern "C" __declspec(dllexport) int probe_owned(DWORD pid,const wchar_t *folder){
    QueryPerformanceFrequency(&frequency);
    if(parent_of(pid)!=GetCurrentProcessId())return 1;
    target=OpenProcess(PROCESS_QUERY_INFORMATION|PROCESS_VM_READ|SYNCHRONIZE,FALSE,pid);if(!target)return 2;
    DWORD tid=0;HANDLE thread=main_thread(pid,tid);if(!thread){CloseHandle(target);return 3;}
    wchar_t request[32768],ready[32768],start[32768],stop[32768],output[32768],done[32768];
    swprintf(request,32768,L"%ls/stack_request.json",folder);swprintf(ready,32768,L"%ls/stack_ready.json",folder);
    swprintf(start,32768,L"%ls/stack_start.json",folder);swprintf(stop,32768,L"%ls/stack_stop.json",folder);swprintf(output,32768,L"%ls/stacks.jsonl",folder);
    swprintf(done,32768,L"%ls/stack_done.json",folder);
    uint64_t began=clock_now();bool initialized=false;int result=4;
    std::vector<Snapshot> snapshots;snapshots.reserve(SNAPSHOT_LIMIT);
    while(!exists(request) && !exists(stop) && WaitForSingleObject(target,0)==WAIT_TIMEOUT && elapsed_us(began)<240000000)Sleep(20);
    if(exists(request) && !exists(stop) && (initialized=symbols())){
        FILE *file=_wfopen(ready,L"wb");if(file){fprintf(file,"{\"pid\":%lu,\"thread\":%lu}\n",pid,tid);fclose(file);}
        while(!exists(start) && !exists(stop) && WaitForSingleObject(target,0)==WAIT_TIMEOUT && elapsed_us(began)<260000000)Sleep(2);
        began=clock_now();
        while(exists(start) && !exists(stop) && WaitForSingleObject(target,0)==WAIT_TIMEOUT && elapsed_us(began)<90000000 && snapshots.size()<SNAPSHOT_LIMIT){
            snapshots.emplace_back();capture(thread,&snapshots.back());Sleep(11+snapshots.size()%7);
        }
        bool overflow=snapshots.size()==SNAPSHOT_LIMIT || elapsed_us(began)>=90000000;
        auto samples=decode(thread,snapshots);
        result=save(output,samples,pid,tid,overflow);
    }
    FILE *finished=_wfopen(done,L"wb");if(finished){fprintf(finished,"{\"exit_code\":%d}\n",result);fclose(finished);}
    if(initialized)SymCleanup(target);CloseHandle(thread);CloseHandle(target);return result;
}

static std::atomic<bool> fixture_done{false};
extern "C" __declspec(dllexport) __attribute__((noinline)) void probe_fixture_busy(){
    uint64_t began=clock_now();volatile uint64_t value=7;while(elapsed_us(began)<180000)value=value*33+1;
}
extern "C" __declspec(dllexport) __attribute__((noinline)) void probe_fixture_sleep(){Sleep(180);MemoryBarrier();}
static DWORD WINAPI fixture(void*){while(!fixture_done){probe_fixture_busy();probe_fixture_sleep();}return 0;}
extern "C" __declspec(dllexport) int probe_self_test(const wchar_t *output){
    QueryPerformanceFrequency(&frequency);target=OpenProcess(PROCESS_QUERY_INFORMATION|PROCESS_VM_READ,FALSE,GetCurrentProcessId());
    if(!target || !symbols())return 30;
    fixture_done=false;DWORD id;HANDLE thread=CreateThread(nullptr,0,fixture,nullptr,0,&id);if(!thread){SymCleanup(target);CloseHandle(target);return 31;}
    std::vector<Snapshot> snapshots;snapshots.reserve(300);uint64_t began=clock_now();
    while(elapsed_us(began)<3000000){snapshots.emplace_back();capture(thread,&snapshots.back());Sleep(11+snapshots.size()%7);}
    fixture_done=true;WaitForSingleObject(thread,1000);
    auto samples=decode(thread,snapshots);
    int result=save(output,samples,GetCurrentProcessId(),id,false);SymCleanup(target);CloseHandle(thread);CloseHandle(target);return result;
}
