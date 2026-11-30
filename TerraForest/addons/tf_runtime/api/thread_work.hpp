// SPDX-License-Identifier: 0BSD
#pragma once
#include <array>
#include <cstdint>
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
namespace terraforest {
inline std::array<int64_t,2> read_thread_work() {
    std::array<int64_t,2> result{-1,-1};
    const HANDLE current=GetCurrentThread();ULONG64 cycles=0;
    if(QueryThreadCycleTime(current,&cycles))result[0]=int64_t(cycles);
    FILETIME created{},exited{},kernel{},user{};
    if(GetThreadTimes(current,&created,&exited,&kernel,&user)){
        const uint64_t kernel_ticks=(uint64_t(kernel.dwHighDateTime)<<32)|kernel.dwLowDateTime;
        const uint64_t user_ticks=(uint64_t(user.dwHighDateTime)<<32)|user.dwLowDateTime;
        result[1]=int64_t((kernel_ticks+user_ticks)/10);
    }
    return result;
}
}
