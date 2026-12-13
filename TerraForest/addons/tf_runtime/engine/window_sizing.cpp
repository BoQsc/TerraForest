// SPDX-License-Identifier: 0BSD
#include <godot_cpp/classes/display_server.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <commctrl.h>

namespace terraforest {
using namespace godot;

// Adjust the proposed outer rectangle inside the Windows sizing loop. Never
// resize the real window here or call back into Godot from the window procedure.
static bool constrain(HWND window, WPARAM edge, RECT &rect) {
    if (edge < WMSZ_LEFT || edge > WMSZ_BOTTOMRIGHT || IsZoomed(window) || IsIconic(window)) return false;
    RECT outer, client;
    MONITORINFO monitor{sizeof(MONITORINFO)};
    if (!GetWindowRect(window, &outer) || !GetClientRect(window, &client) ||
        !GetMonitorInfoW(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST), &monitor)) return false;

    const int frame_w = outer.right - outer.left - client.right;
    const int frame_h = outer.bottom - outer.top - client.bottom;
    const bool left = edge == WMSZ_LEFT || edge == WMSZ_TOPLEFT || edge == WMSZ_BOTTOMLEFT;
    const bool top = edge == WMSZ_TOP || edge == WMSZ_TOPLEFT || edge == WMSZ_TOPRIGHT;
    const RECT &work = monitor.rcWork;
    const int max_w = (left ? rect.right - work.left : work.right - rect.left) - frame_w;
    const int max_h = (top ? rect.bottom - work.top : work.bottom - rect.top) - frame_h;
    const int limit = std::min(max_w, MulDiv(max_h, 16, 9));
    if (limit < 1) return false;

    int width = rect.right - rect.left - frame_w;
    const int height = rect.bottom - rect.top - frame_h;
    if (edge == WMSZ_TOP || edge == WMSZ_BOTTOM) {
        width = MulDiv(height, 16, 9);
    } else if (edge != WMSZ_LEFT && edge != WMSZ_RIGHT) {
        // Project a corner drag onto the 16:9 line. Only the dependent
        // dimension needs rounding, so a side drag can move one pixel at a time.
        width = MulDiv(16 * width + 9 * height, 16, 16 * 16 + 9 * 9);
    }
    width = std::clamp(width, 1, limit);
    const int outer_w = width + frame_w;
    const int outer_h = MulDiv(width, 9, 16) + frame_h;
    if (left) rect.left = rect.right - outer_w;
    else rect.right = rect.left + outer_w;
    if (top) rect.top = rect.bottom - outer_h;
    else rect.bottom = rect.top + outer_h;
    return true;
}

class NativeWindowSizing : public RefCounted {
    GDCLASS(NativeWindowSizing, RefCounted)
    HWND window_ = nullptr;

    static LRESULT CALLBACK on_message(HWND window, UINT msg, WPARAM edge, LPARAM data,
                                       UINT_PTR id, DWORD_PTR owner) {
        if (msg == WM_SIZING && data && constrain(window, edge, *reinterpret_cast<RECT *>(data))) return TRUE;
        if (msg == WM_NCDESTROY) {
            RemoveWindowSubclass(window, on_message, id);
            reinterpret_cast<NativeWindowSizing *>(owner)->window_ = nullptr;
        }
        return DefSubclassProc(window, msg, edge, data);
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("attach"), &NativeWindowSizing::attach);
    }

public:
    bool attach() {
        if (window_) return true;
        auto *display = DisplayServer::get_singleton();
        if (!display) return false;
        auto window = reinterpret_cast<HWND>(display->window_get_native_handle(DisplayServer::WINDOW_HANDLE));
        if (!window || GetWindowThreadProcessId(window, nullptr) != GetCurrentThreadId()) return false;
        if (!SetWindowSubclass(window, on_message, 1, reinterpret_cast<DWORD_PTR>(this))) return false;
        window_ = window;
        return true;
    }

    ~NativeWindowSizing() override {
        if (window_) RemoveWindowSubclass(window_, on_message, 1);
    }
};

void register_window_sizing() {
    GDREGISTER_CLASS(NativeWindowSizing);
}
} // namespace terraforest
