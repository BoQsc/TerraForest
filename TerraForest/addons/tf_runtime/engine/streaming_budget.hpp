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
        WATER_SHOW, WATER_RELEASE, OCEAN, COVER_NATIVE,
        // A single kind in the cost report, with independent producers
        // submitting in a fixed order (one per native cover batch).
        COUNT = COVER_NATIVE + 9
    };
    static constexpr int KINDS = COVER_NATIVE + 1;
    static constexpr Time LIMIT_US = 1000, TARGET_US = 10000;
    static constexpr int64_t MAX_BYTES = 4 * 1024 * 1024, MAX_UPLOADS = 16;
    struct Totals { Time elapsed = 0; int64_t completed = 0, delayed = 0; };

    bool observe_only = false;
    int64_t serial = 0, submitted_bytes = 0, uploads = 0, oversize_draws = 0;
    int64_t refused = 0, worst_age = 0;
    Time spent_us = 0, peak_us = 0;
    std::array<Totals, KINDS> totals{};

    // Also used for explicit service periods on hosts without a draw.
    bool start(Time now, Time reserve) {
        if (phase != READY || active >= 0 || now < 0 || now < opened) return false;
        ++serial;
        continuing = 0;
        opened = now;
        reserved = std::clamp<Time>(reserve, 0, TARGET_US);
        process_start = draw_start = -1;
        spent_us = submitted_bytes = uploads = 0;
        // A cancelled queue loses its place after one absent period.
        pending &= offered;
        offered = 0;
        held = {};
        if (!pending) {
            turn = -1;
        } else {
            // Find the next waiting producer in the mask and wrap once.
            // A sparse queue must not scan every unused batch on every draw.
            const unsigned later = pending & (~0u << (turn + 1));
            turn = first_set(later ? later : pending);
            held = demand[turn].next;
        }
        return true;
    }

    // A loader handoff or a change of presentation policy invalidates
    // predictions, never work already charged to this submission. Hold the
    // remaining time until a complete draw can price the new context.
    bool invalidate_estimates() {
        if (phase == DRAW || active >= 0) return false;
        reserved = TARGET_US;
        draw_estimate = process_estimate = -1;
        continuing = 0;
        return true;
    }

    // Godot can run multiple process turns as well as catch-up physics
    // before submitting a draw. Refill only after the previous submission.
    // Headless hosts can instead open explicit service periods with start().
    void physics_turn(Time now) {
        if (start(now, TARGET_US)) {
            phase = PHYSICS;
            if (draw_estimate >= 0) continuing = pending;
        }
    }
    void process_turn(Time now) {
        if (phase != PHYSICS) {
            if (!start(now, TARGET_US)) return;
            if (draw_estimate >= 0) continuing = pending;
        }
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
        auto &d = demand[kind].next;
        const unsigned mask = bit(kind);
        if (pending & mask) worst_age = std::max(worst_age, serial - demand[kind].first);
        else d = {};
        offered |= mask;
        if (turn == kind) held = {};
        Time reserve = reserved;
        if (process_start >= 0 && draw_estimate >= 0) {
            const Time done = now - process_start - (spent_us - at_process);
            reserve -= std::clamp<Time>(done, 0, process_estimate);
        }
        Time available = std::min(LIMIT_US - spent_us, TARGET_US - (now - opened) - reserve);
        // Once a producer has waited through a submission, the shared
        // streaming allowance guarantees service even on a saturated host.
        // Keep the rotating owner first when the forecast cannot cover the
        // full window. New work, unpriced contexts and explicit start()
        // periods still have to fit in the host's available headroom.
        if (continuing && !observe_only && available < LIMIT_US - spent_us) {
            if (held.cost) available = 0;
            else if (continuing & mask) available = LIMIT_US - spent_us;
        }
        const unsigned waiting = pending & ~offered;
        if (held.cost) available -= held.cost;
        else if (turn != kind && !(mask & RELEASES) && (waiting & RELEASES)) available -= CLEANUP_US;
        available = std::min(local, available);
        if (available < estimate_us || bytes > available_bytes()) {
            delay(kind);
            if (!observe_only) {
                if (estimate_us <= LIMIT_US && bytes <= MAX_BYTES) {
                    d.cost = uint16_t(estimate_us);
                    d.bytes = std::max(d.bytes, uint32_t(bytes));
                    backlog(kind);
                }
                return 0;
            }
        }
        d.cost = uint16_t(std::min(estimate_us, LIMIT_US));
        d.bytes = d.slot = 0;
        active = kind;
        began = now;
        return observe_only ? std::max<Time>(1, local) : available;
    }

    int64_t available_bytes() const { return std::max<int64_t>(0, MAX_BYTES - submitted_bytes - held.bytes); }
    // Reserve before a dispatch or attachment. A mesh already charged to a
    // packet needs only an attachment slot when its worker returns.
    bool claim_packet(int64_t bytes) { return claim(bytes, 0); }
    bool claim_upload(int64_t bytes) { return claim(bytes, 1); }
    bool finish(bool more, int64_t units, Time now) {
        if (active < 0 || units < 0 || now < began) return false;
        charge(active, now - began, units);
        if (more) backlog(active);
        else {
            pending &= ~bit(active);
            continuing &= ~bit(active);
        }
        if (turn < 0) turn = active;
        active = -1;
        return true;
    }

    // The cover owner sees all its queues together. Lend it the *remaining*
    // capacity of this draw, excluding the next producer's reservation. No
    // other request can open until the owner returns its actual usage.
    struct CoverWindow {
        Time usec = 0;
        int64_t slots = 0, bytes = 0;
    };
    CoverWindow request_cover(Time estimate_us, Time now) {
        // In observation mode each producer must retain its original limits.
        if (observe_only) return {};
        const auto us = request(COVER_NATIVE, LIMIT_US, estimate_us, 0, now);
        if (!us) return {};
        return {us, MAX_UPLOADS - uploads - held.slot, available_bytes()};
    }

    // One checked settlement replaces a crossing per page. A rejected
    // settlement is atomic and can be corrected while the grant is open.
    // Keep at most the next indivisible upload, never a whole group's quota.
    bool finish_cover(bool more, int64_t units, int64_t pages, int64_t bytes,
                      int64_t next_bytes, Time now) {
        if (active != COVER_NATIVE || now < began || pages < 0 || units < pages ||
            pages > MAX_UPLOADS - uploads - held.slot || bytes < 0 || bytes > available_bytes() ||
            ((pages == 0) != (bytes == 0)) || next_bytes < 0 || next_bytes > MAX_BYTES ||
            (next_bytes && !more)) return false;
        uploads += pages;
        submitted_bytes += bytes;
        if (next_bytes && (uploads == MAX_UPLOADS - held.slot || next_bytes > available_bytes())) {
            auto &next = demand[COVER_NATIVE].next;
            next.slot = 1;
            next.bytes = uint32_t(next_bytes);
            delay(COVER_NATIVE);
        }
        return finish(more, units, now);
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
    // Called with a nonempty mask. Keep a portable C++17 fallback.
    static int first_set(unsigned mask) {
#if defined(__clang__) || defined(__GNUC__)
        return __builtin_ctz(mask);
#else
        int i = 0;
        while (!(mask & bit(i))) ++i;
        return i;
#endif
    }
    static constexpr unsigned RELEASES = (1u << TERRAIN_RELEASE) | (1u << COVER_RELEASE) | (1u << WATER_RELEASE);
    static constexpr Time CLEANUP_US = 240;
    // Only validated, bounded reservations are retained. The accounting
    // and oldest outstanding serial remain full width, including overruns.
    static_assert(COUNT < 32 && LIMIT_US <= UINT16_MAX && MAX_BYTES <= UINT32_MAX);
    struct Reservation {
        uint32_t bytes = 0;
        uint16_t cost = 0, slot = 0;
    };
    struct Demand { int64_t first = 0; Reservation next; };
    std::array<Demand, COUNT> demand{};
    int turn = -1, active = -1;
    unsigned pending = 0, offered = 0, continuing = 0;
    Reservation held;
    enum Phase { READY, PHYSICS, PROCESS, DRAW } phase = READY;
    Time opened = -1, began = 0, reserved = 0, at_process = 0;
    Time process_start = -1, draw_start = -1, draw_estimate = -1, process_estimate = -1;

    static Time estimate(Time previous, Time sample) {
        // Raise the reserve immediately, release a quarter of the difference
        // per cheaper draw. No future samples enter admission.
        return previous < sample ? sample : previous - (previous - sample + 3) / 4;
    }
    Totals &metrics(int owner) { return totals[owner < COVER_NATIVE ? owner : COVER_NATIVE]; }
    void delay(int kind) { ++refused; ++metrics(kind).delayed; }
    void backlog(int kind) {
        if (!(pending & bit(kind))) demand[kind].first = serial;
        pending |= bit(kind);
    }
    bool claim(int64_t bytes, int64_t slot) {
        if (active < 0 || bytes < 0) return false;
        if (uploads + slot > MAX_UPLOADS - held.slot || bytes > available_bytes()) {
            delay(active);
            if (!observe_only) {
                if (bytes <= MAX_BYTES) {
                    demand[active].next.bytes = uint32_t(bytes);
                    demand[active].next.slot = uint16_t(slot);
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
        auto &row = metrics(kind);
        row.elapsed += cost;
        row.completed += units;
    }
};
} // namespace terraforest
