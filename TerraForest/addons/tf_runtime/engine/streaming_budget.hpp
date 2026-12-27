// SPDX-License-Identifier: 0BSD
#pragma once
#include <algorithm>
#include <array>
#include <cstdint>

namespace terraforest {

// One world, one main-thread owner. Producers keep their queues, revisions
// and cancellation. The clock uses monotonic microseconds throughout.
// Required simulation, collision activation and edits never need a grant.
class StreamingBudget {
public:
    using Time = int64_t;
    enum Kind {
        SURFACES, TERRAIN, TERRAIN_RELEASE, COVER_RELEASE, WATER_BUILD,
        WATER_SHOW, WATER_RELEASE, OCEAN, COVER_NATIVE, COUNT
    };
    static constexpr Time LIMIT_US = 1000, TARGET_US = 10000;
    static constexpr int64_t MAX_BYTES = 4 * 1024 * 1024, MAX_UPLOADS = 16;
    struct Totals { Time elapsed = 0; int64_t completed = 0, delayed = 0; };

    bool observe_only = false;
    int64_t serial = 0, submitted_bytes = 0, uploads = 0, oversize_draws = 0;
    int64_t refused = 0, worst_age = 0;
    Time spent_us = 0, peak_us = 0;
    std::array<Totals, COUNT> totals{};

    // Also used for explicit service periods on hosts without a draw.
    bool start(Time now, Time reserve) {
        if (phase != READY || active >= 0 || now < 0 || now < opened) return false;
        ++serial;
        opened = now;
        reserved = std::clamp<Time>(reserve, 0, TARGET_US);
        process_start = draw_start = -1;
        spent_us = submitted_bytes = uploads = 0;
        // A cancelled queue loses its place after one absent period.
        pending &= offered;
        offered = 0;
        held_bytes = held_slot = 0;
        if (!pending) {
            turn = -1;
        } else {
            do { turn = (turn + 1) % COUNT; } while (!(pending & bit(turn)));
            held_bytes = demand[turn].bytes;
            held_slot = demand[turn].slot;
        }
        return true;
    }

    // Godot can run multiple process turns as well as catch-up physics
    // before submitting a draw. Refill only after the previous submission.
    // Headless hosts can instead open explicit service periods with start().
    void physics_turn(Time now) {
        if (start(now, TARGET_US)) phase = PHYSICS;
    }
    void process_turn(Time now) {
        if (phase != PHYSICS && !start(now, TARGET_US)) return;
        phase = PROCESS;
        process_start = now;
        at_process = spent_us;
        if (draw_estimate >= 0) reserved = draw_estimate + process_estimate;
    }
    bool before_draw(Time now) {
        if (phase != PROCESS || active >= 0 || now < process_start) return false;
        phase = DRAW;
        draw_start = now;
        const Time required = std::max<Time>(0, now - process_start - (spent_us - at_process));
        process_estimate = estimate(process_estimate, required);
        process_start = -1;
        return true;
    }
    bool after_draw(Time now) {
        if (phase != DRAW || now < draw_start) return false;
        phase = READY;
        draw_estimate = estimate(draw_estimate, now - draw_start);
        draw_start = -1;
        reserved = 0;
        return !observe_only;
    }

    // A grant is the time available for one batch. Reserve the next queue's
    // share of the usable interval even when the host leaves less than 1 ms.
    Time request(int kind, Time local, Time estimate_us, int64_t bytes, Time now) {
        if (kind < 0 || kind >= COUNT || active >= 0 || phase == DRAW || opened < 0 ||
            now < opened || estimate_us <= 0 || bytes < 0) return 0;
        auto &d = demand[kind];
        const unsigned mask = bit(kind);
        if (pending & mask) worst_age = std::max(worst_age, serial - d.first);
        else d = {};
        offered |= mask;
        if (turn == kind) held_bytes = held_slot = 0;
        Time reserve = reserved;
        if (process_start >= 0 && draw_estimate >= 0) {
            const Time done = now - process_start - (spent_us - at_process);
            reserve -= std::clamp<Time>(done, 0, process_estimate);
        }
        Time available = std::min(LIMIT_US - spent_us, TARGET_US - (now - opened) - reserve);
        const unsigned waiting = pending & ~offered;
        if (turn >= 0 && (waiting & bit(turn))) available -= demand[turn].cost;
        else if (turn != kind && !(mask & RELEASES) && (waiting & RELEASES)) available -= CLEANUP_US;
        available = std::min(local, available);
        if (available < estimate_us || bytes > available_bytes()) {
            delay(kind);
            if (!observe_only) {
                if (estimate_us <= LIMIT_US && bytes <= MAX_BYTES) {
                    d.cost = estimate_us;
                    d.bytes = std::max(d.bytes, bytes);
                    backlog(kind);
                }
                return 0;
            }
        }
        d.cost = std::min(estimate_us, LIMIT_US);
        d.bytes = d.slot = 0;
        active = kind;
        began = now;
        return observe_only ? std::max<Time>(1, local) : available;
    }

    int64_t available_bytes() const { return std::max<int64_t>(0, MAX_BYTES - submitted_bytes - held_bytes); }
    // Reserve before a dispatch or attachment. A mesh already charged to a
    // packet needs only an attachment slot when its worker returns.
    bool claim_packet(int64_t bytes) { return claim(bytes, 0); }
    bool claim_upload(int64_t bytes) { return claim(bytes, 1); }
    bool finish(bool more, int64_t units, Time now) {
        if (active < 0 || units < 0 || now < began) return false;
        charge(active, now - began, units);
        if (more) backlog(active);
        else pending &= ~bit(active);
        if (turn < 0) turn = active;
        active = -1;
        return true;
    }

    // Observe older cover callbacks only when they did not request a grant.
    // Never import a stage already accounted for by finish().
    bool account_native_cover(Time usec, int64_t batches) {
        if (active >= 0 || opened < 0 || usec < 0 || batches < 0) return false;
        charge(COVER_NATIVE, usec, batches);
        return true;
    }
    Time draw_reserve() const { return draw_estimate; }
    Time process_reserve() const { return process_estimate; }
    Time host_reserve() const { return reserved; }
    unsigned pending_mask() const { return pending; }

private:
    static constexpr unsigned bit(int n) { return 1u << n; }
    static constexpr unsigned RELEASES = (1u << TERRAIN_RELEASE) | (1u << COVER_RELEASE) | (1u << WATER_RELEASE);
    static constexpr Time CLEANUP_US = 240;
    struct Demand { int64_t first = 0, cost = 0, bytes = 0, slot = 0; };
    std::array<Demand, COUNT> demand{};
    int turn = -1, active = -1;
    unsigned pending = 0, offered = 0;
    int64_t held_bytes = 0, held_slot = 0;
    enum Phase { READY, PHYSICS, PROCESS, DRAW } phase = READY;
    Time opened = -1, began = 0, reserved = 0, at_process = 0;
    Time process_start = -1, draw_start = -1, draw_estimate = -1, process_estimate = -1;

    static Time estimate(Time previous, Time sample) {
        // Raise the reserve immediately, release a quarter of the difference
        // per cheaper draw. No future samples enter admission.
        return previous < sample ? sample : previous - (previous - sample + 3) / 4;
    }
    void delay(int kind) { ++refused; ++totals[kind].delayed; }
    void backlog(int kind) {
        if (!(pending & bit(kind))) demand[kind].first = serial;
        pending |= bit(kind);
    }
    bool claim(int64_t bytes, int64_t slot) {
        if (active < 0 || bytes < 0) return false;
        if (uploads + slot > MAX_UPLOADS - held_slot || bytes > available_bytes()) {
            delay(active);
            if (!observe_only) {
                if (bytes <= MAX_BYTES) {
                    demand[active].bytes = bytes;
                    demand[active].slot = slot;
                }
                return false;
            }
        }
        uploads += slot;
        submitted_bytes += bytes;
        return true;
    }
    void charge(int kind, Time cost, int64_t units) {
        // An indivisible engine call can overrun. Expose the full cost once
        // and stop later admissions. Never clip a sample to its estimate.
        if (spent_us <= LIMIT_US && spent_us + cost > LIMIT_US) ++oversize_draws;
        spent_us += cost;
        peak_us = std::max(peak_us, spent_us);
        totals[kind].elapsed += cost;
        totals[kind].completed += units;
    }
};
} // namespace terraforest
