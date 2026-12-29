// SPDX-License-Identifier: 0BSD
// Compile as a single C++17 translation unit. No engine, timers or save required.
#include "../../addons/tf_runtime/engine/streaming_budget.hpp"
#include <cstdio>
#include <cstdlib>

using Budget = terraforest::StreamingBudget;
static int checks = 0;
static void check(bool result, const char *what) {
    ++checks;
    if (!result) {
        std::fprintf(stderr, "STREAMING_BUDGET failure: %s\n", what);
        std::exit(1);
    }
}

static void periods() {
    Budget s;
    s.physics_turn(0);
    s.physics_turn(20);
    s.process_turn(40);
    check(s.serial == 1, "two physics turns and process share one interval");
    check(!s.request(Budget::TERRAIN, 850, 200, 0, 100), "reserve the unmeasured first draw");
    check(s.before_draw(4040) && s.after_draw(9040), "capture the first process and draw");
    check(!s.before_draw(9041) && !s.after_draw(9042), "forced redraw cannot spend a second grant");
    s.process_turn(10000);
    check(s.serial == 2, "a period without physics opens once");
    check(s.request(Budget::TERRAIN, 2500, 200, 0, 11000) == 1000, "subtract only unfinished work");
    check(!s.start(11001, 0) && !s.request(Budget::OCEAN, 800, 100, 0, 11001), "no nested allowance");
    check(s.finish(false, 2, 11450) && !s.finish(false, 2, 11451), "charge once");
    check(s.request(Budget::OCEAN, 850, 560, 0, 12000) == 0, "reject a unit 10 us over remaining");
    check(s.before_draw(14450) && s.process_reserve() == 4000, "do not reserve optional work twice");
    check(s.account_native_cover(310, 9) && s.after_draw(19760), "charge completed child stages once");
    check(s.request(Budget::TERRAIN_RELEASE, 500, 240, 0, 19760) == 240, "release consumes the remainder");
    check(s.finish(false, 1, 20022) && s.spent_us == 1022 && s.oversize_draws == 1, "report atomic overruns");
    check(!s.request(Budget::WATER_RELEASE, 150, 1, 0, 20023), "no work after an overrun");
    check(s.totals[Budget::TERRAIN].elapsed == 450 && s.totals[Budget::TERRAIN].completed == 2, "record exact units");
    check(s.totals[Budget::COVER_NATIVE].completed == 9 && s.totals[Budget::COVER_NATIVE].elapsed == 310, "native totals");
    s.physics_turn(21000);
    s.process_turn(25000);
    check(s.serial == 3 && !s.request(Budget::TERRAIN, 2500, 1, 0, 25000), "required host work has priority");
}

static void capacity() {
    Budget slots, bytes, host;
    int64_t accepted[2]{}, sent[2]{};
    for (int i = 0; i < 12; ++i) {
        int64_t now = i * 10000;
        slots.start(now, 0);
        bytes.start(now, 0);
        host.start(now, 9500);
        for (int index = 0; index < 2; ++index) {
            const auto kind = index == 0 ? Budget::TERRAIN : Budget::WATER_SHOW;
            if (slots.request(kind, 850, 100, 0, now)) {
                int count = 0;
                for (int n = 0; n < (index == 0 ? Budget::MAX_UPLOADS : 1); ++n) {
                    if (!slots.claim_upload(0)) break;
                    ++count;
                }
                accepted[index] += count;
                slots.finish(true, count, now + 100);
            }
            if (bytes.request(kind, 850, 100, Budget::MAX_BYTES, now)) {
                if (bytes.claim_packet(Budget::MAX_BYTES)) ++sent[index];
                bytes.finish(true, 1, now + 100);
            }
            now += 100;
        }
        check(slots.uploads == Budget::MAX_UPLOADS && bytes.submitted_bytes == Budget::MAX_BYTES, "use spare capacity");
        now = i * 10000;
        for (auto k : {Budget::TERRAIN, Budget::WATER_SHOW}) {
            if (host.request(k, 850, 400, 0, now)) {
                now += 400;
                host.finish(true, 1, now);
            }
        }
        check(host.spent_us == 400, "rotate inside 500 usable microseconds");
    }
    check(accepted[0] == 186 && accepted[1] == 6, "protect one slot for the later callback");
    check(sent[0] == 6 && sent[1] == 6 && bytes.uploads == 0, "alternate full packets without spending slots");
    check(host.totals[Budget::TERRAIN].completed == 6 && host.totals[Budget::WATER_SHOW].completed == 6, "tight host is fair");
    host.start(120000, 9500);
    host.start(130000, 9500);
    check(host.request(Budget::TERRAIN, 850, 400, 0, 130000) == 500, "cancelled owners release their reservation");
}

static void pressure() {
    Budget b;
    check(!b.claim_upload(0) && !b.claim_packet(1), "no payload outside grant");
    b.start(0, 0);
    check(!b.request(Budget::COUNT, 500, 1, 0, 0) && !b.request(-1, 500, 1, 0, 0), "invalid owner");
    check(!b.request(Budget::TERRAIN, 500, 1, Budget::MAX_BYTES + 1, 0), "no oversized first packet");
    check(!b.request(Budget::TERRAIN, 2500, 1001, 0, 0), "split oversized units upstream");
    check(b.request(Budget::WATER_BUILD, 850, 40, 0, 0) == 850, "local ceiling");
    check(b.claim_packet(Budget::MAX_BYTES - 4) && b.claim_upload(4) && !b.claim_upload(1), "attachment and packet share bytes");
    check(b.finish(false, 1, 30) && b.available_bytes() == 0, "exact payload accounting");
    b.start(10000, 0);
    check(b.available_bytes() == Budget::MAX_BYTES && !b.uploads, "new period resets only its usage");
    b.observe_only = true;
    check(b.request(Budget::OCEAN, 850, 400, 0, 19800) == 850, "accounting preserves the local allowance");
    b.finish(false, 2, 21100);
    b.account_native_cover(50, 1);
    check(b.spent_us == 1350 && b.oversize_draws == 1 && b.totals[Budget::OCEAN].delayed == 1, "count misses in observe mode");
}

static void skipped_draws() {
    Budget s;
    s.process_turn(0);
    check(s.before_draw(1500) && s.after_draw(6500), "warm host");
    s.physics_turn(10000);
    s.process_turn(11000);
    check(s.request(Budget::TERRAIN, 1000, 100, 0, 11000) == 1000, "one grant before a suppressed draw");
    check(s.claim_upload(1024) && s.finish(true, 1, 11600), "first tick spends 600 us");
    s.physics_turn(11650);
    s.physics_turn(11700);
    s.process_turn(11800);
    s.process_turn(11850);
    check(s.serial == 2 && s.spent_us == 600 && s.uploads == 1 && s.submitted_bytes == 1024,
          "extra process and physics turns without presentation cannot refill the budget");
    check(!s.start(11875, 0), "manual service cannot reset an unfinished draw");
    check(!s.request(Budget::WATER_SHOW, 800, 401, 0, 11900), "late worker result sees the first tick's cost");
    check(s.request(Budget::COVER_NATIVE, 900, 400, 0, 12000) == 400, "native work uses the remaining grant");
    check(s.finish(false, 2, 12400) && s.before_draw(13500), "draw begins once");
    check(!s.request(Budget::SURFACES, 200, 1, 0, 13510), "no admission during submission");
    s.process_turn(13600);
    s.physics_turn(13610);
    check(s.serial == 2 && s.after_draw(18500), "only a completed draw allows another period");
    s.process_turn(20000);
    check(s.serial == 3 && !s.spent_us && !s.uploads && !s.submitted_bytes,
          "new draw replenishes all limits together");
    check(s.before_draw(21500), "submit a draw with its allowance intact");
    check(!s.request(Budget::WATER_SHOW, 500, 100, 0, 21600), "cannot attach while drawing");
    check(s.after_draw(26500) && s.request(Budget::WATER_RELEASE, 150, 100, 0, 26500) == 150,
          "post-draw reclamation still uses the open draw");
    check(s.finish(false, 1, 26600) && s.spent_us == 100, "post-draw accounting");
}

static void competing_batches() {
    Budget s;
    constexpr int n = Budget::COUNT - Budget::COVER_NATIVE;
    int accepted[n]{};
    for (int i = 0; i < 3*n; ++i) {
        // Only one batch fits. They always run in the same scene order.
        int64_t now = i * 10000;
        s.start(now, 9500);
        for (int j = 0; j < n; ++j) {
            if (!s.request(Budget::COVER_NATIVE+j, 500, 400, 0, now)) continue;
            ++accepted[j];
            now += 400;
            check(s.claim_upload(64) && s.finish(true, 1, now), "charge the selected batch");
        }
        check(s.uploads == 1 && s.spent_us == 400 && s.submitted_bytes == 64, "one shared allowance");
    }
    for (int count : accepted) check(count == 3, "the first batch cannot starve the others");
    const auto &cover = s.totals[Budget::COVER_NATIVE];
    check(cover.elapsed == 400 * 3*n && cover.completed == 3*n && cover.delayed == 3*n*(n-1),
          "aggregate batch accounting exactly once");
    const int last = Budget::COUNT - 1;
    s.start(3*n*10000, 0);
    s.start((3*n+1)*10000, 0);
    check(!s.pending_mask(), "unloaded batches release their reservations");
    int64_t t = (3*n+1)*10000;
    check(!s.request(last, 1000, 1000, int64_t(UINT32_MAX) + 1, t) &&
          !s.request(last, 1000, 65537, 0, t) && !s.pending_mask(),
          "oversized requests cannot truncate into valid reservations");
    check(s.request(last, 1000, 1000, Budget::MAX_BYTES, t) == 1000 &&
          s.claim_packet(Budget::MAX_BYTES) && s.finish(false, 1, t + 1000),
          "the final owner can consume both limits exactly");
}

static void burst() {
    Budget s;
    constexpr int n = Budget::COUNT;
    int queue[n]{}, offered = 0, served = 0, blocked = 0;
    for (int i = 0; i < n; ++i) {
        queue[i] = 4 + (i % 3);
        offered += queue[i];
    }
    int draws = 0;
    for (; draws < 64 && served < offered; ++draws) {
        // Mandatory work fills alternate periods. Leave the eight short
        // opportunities and later recovery draws available to all owners.
        const int64_t reserve = draws % 2 ? 10000 : (draws < 16 ? 9650 : 8000);
        int64_t now = draws * 10000;
        check(s.start(now, reserve), "start a pressure period");
        for (int k = 0; k < n; ++k) {
            if (!queue[k]) continue;
            const int64_t unit = 60 + (k*53)%237;
            const auto time = s.request(k, 720, unit, 0, now);
            if (!time) { ++blocked; continue; }
            check(time >= unit && s.claim_upload(k * 8), "bounded unit fits");
            --queue[k];
            ++served;
            now += unit;
            check(s.finish(queue[k] > 0, 1, now), "finish only admitted work");
        }
        check(s.spent_us <= 1000 && s.spent_us + reserve <= 10000, "honor both ceilings on every turn");
    }
    check(served == offered && blocked > 0 && !s.pending_mask() && !s.oversize_draws, "finite burst drains across all owners");
    check(s.worst_age < 64 && draws < 64, "finite queue age");
}

static void handoff() {
    Budget s;
    s.process_turn(1000);
    check(s.before_draw(7000) && s.after_draw(23500), "slow loading context");
    check(s.invalidate_estimates(), "enter a new presentation context");
    s.physics_turn(24000);
    s.process_turn(25000);
    check(!s.request(Budget::SURFACES, 850, 200, 0, 25001), "cold first opportunity is reserved");
    check(s.before_draw(26000) && s.after_draw(30000), "first new submission");
    check(s.process_reserve() == 1000 && s.draw_reserve() == 4000, "discard stale loading work");
    s.process_turn(31000);
    check(s.request(Budget::SURFACES, 850, 200, 0, 31000) == 850, "use the new price immediately");
    check(s.claim_upload(4096), "charge the first upload");
    check(!s.invalidate_estimates(), "never split a producer's grant");
    check(s.finish(true, 1, 31500), "account completed work");
    const auto waiting = s.pending_mask();
    const auto serial = s.serial;
    check(waiting && s.invalidate_estimates(), "a switch during an open period is safe");
    s.physics_turn(31600);
    s.process_turn(31700);
    check(s.serial == serial && s.pending_mask() == waiting && s.spent_us == 500 &&
          s.submitted_bytes == 4096 && s.uploads == 1, "preserve age, elapsed time, bytes and slots");
    check(!s.request(Budget::TERRAIN, 500, 300, 0, 31800), "cheap prior view cannot admit a late unit");
    check(s.before_draw(33000) && !s.invalidate_estimates(), "cannot reprice a draw in flight");
    check(s.after_draw(44500) && s.draw_reserve() == 11500, "keep full engine completion cost");
    s.process_turn(45000);
    check(!s.request(Budget::WATER_SHOW, 800, 100, 0, 45000), "new expensive view blocks admission");
    check(s.before_draw(46000) && s.after_draw(49000), "resume feedback");
    check(s.draw_reserve() == 9375, "normal release still applies within the new context");
    check(s.totals[Budget::SURFACES].elapsed == 500 && !s.oversize_draws, "retain all delivered work");
}

static void cover_window() {
    Budget s;
    check(s.start(0, 0), "open shared period");
    check(s.request(Budget::TERRAIN, 800, 100, 0, 0) == 800, "terrain goes first");
    for (int i = 0; i < 4; ++i) check(s.claim_upload(1024), "prior upload");
    check(!s.finish_cover(false, 0, 0, 0, 0, 1), "cannot close another owner");
    check(s.finish(false, 4, 200), "publish terrain");
    const auto grant = s.request_cover(120, 200);
    check(grant.usec == 800 && grant.slots == 12 && grant.bytes == Budget::MAX_BYTES - 4096,
          "share remaining draw time, slots and bytes");
    check(!s.request_cover(120, 200).usec && !s.start(200, 0), "one active owner");
    check(!s.finish_cover(false, 13, 13, 128, 0, 500) &&
          !s.finish_cover(false, 12, 12, grant.bytes + 1, 0, 500) &&
          !s.finish_cover(false, 11, 12, 128, 0, 500) &&
          !s.finish_cover(false, 0, 0, 1, 0, 500) &&
          !s.finish_cover(false, 1, 1, 0, 0, 500) &&
          !s.finish_cover(true, 0, -1, 0, 0, 500) &&
          !s.finish_cover(false, 0, 0, 0, 1, 500) &&
          !s.finish_cover(true, 0, 0, 0, INT64_MAX, 500) &&
          !s.finish_cover(true, 4, 4, 128, 0, 199), "reject malformed usage before charging");
    check(s.uploads == 4 && s.submitted_bytes == 4096 && s.spent_us == 200,
          "failed settlement is atomic");
    check(s.finish_cover(true, 13, 12, grant.bytes, 128, 1000), "charge exactly once");
    check(!s.finish_cover(false, 0, 0, 0, 0, 1000) && !s.request_cover(1, 1000).usec,
          "no duplicate settlement or spare time");
    check(s.uploads == 16 && s.spent_us == 1000 && !s.available_bytes() && !s.oversize_draws,
          "both owners reach all limits without exceeding them");
    check(s.start(10000, 0), "carry demand across draws");
    check(s.request(Budget::WATER_SHOW, 1000, 120, 0, 10000) > 0, "another producer can run first");
    check(s.available_bytes() == Budget::MAX_BYTES - 128, "reserve next page bytes only");
    for (int i = 0; i < 15; ++i) check(s.claim_upload(8), "other producer keeps its fair share");
    check(!s.claim_upload(8) && s.finish(true, 15, 10300), "reserve the last slot");
    auto next = s.request_cover(120, 10300);
    check(next.usec == 700 && next.slots == 1 && next.bytes == Budget::MAX_BYTES - 120,
          "grant the reserved slot to cover");
    check(s.finish_cover(false, 1, 1, 128, 0, 11100) && s.oversize_draws == 1 &&
          s.spent_us == 1100, "a late engine call remains visible");
    const auto &totals = s.totals[Budget::COVER_NATIVE];
    check(totals.elapsed == 1600 && totals.completed == 14, "actual elapsed and completed, across draws");
    check(s.start(20000, 0) && s.request_cover(120, 20000).slots == 15,
          "cover respects another producer's slot");
    check(s.finish_cover(false, 0, 0, 0, 0, 20030), "a cancelled view uploads nothing");
    s.observe_only = true;
    check(!s.request_cover(1, 20030).usec && s.start(30000, 0),
          "observation leaves independent producer requests intact");
}

static void overloaded_host() {
    Budget s;
    constexpr int n = Budget::KINDS;
    // Keep every logical owner waiting through long draws. Its last unit
    // needs every slot and every byte, so this also exercises rotation.
    int last[n] = {};
    int admitted[n] = {};
    for (int frame = 0; frame <= n * 9; ++frame) {
        const int64_t now = frame * 50000;
        const int turns = frame % 8;
        for (int i = 0; i < turns; ++i) s.physics_turn(now + 1000 * i);
        s.process_turn(now + 11000);
        s.process_turn(now + 11050);
        check(s.serial == frame + 1, "one clock for zero to seven physics turns");
        for (int j = 0; j < n; ++j) {
            const int kind = frame % 2 ? n - 1 - j : j;
            const auto time = now + 12000 + j * 1100;
            if (s.request(kind, 1000, 1000, Budget::MAX_BYTES, time)) {
                check(frame > 0 && frame - last[kind] <= n, "bounded service under continuous pressure");
                for (int u = 0; u < Budget::MAX_UPLOADS; ++u)
                    check(s.claim_upload(Budget::MAX_BYTES / Budget::MAX_UPLOADS), "reserved owner gets its payload");
                check(s.finish(true, 1, time + 1000), "settle under load");
                ++admitted[kind];
                last[kind] = frame;
            }
        }
        check(s.spent_us == (frame ? 1000 : 0), "single shared window, reserve the first draw");
        check(s.before_draw(now + 24000) && s.after_draw(now + 49000), "record the entire long draw");
        check(!s.request(Budget::WATER_RELEASE, 600, 1, 0, now + 49000), "no second grant at retirement");
    }
    for (int count : admitted) check(count == 9, "no producer starved");
    check(!s.oversize_draws, "no unreported overdraft");
    check(s.start(5000000, Budget::TARGET_US), "open a closed explicit period");
    for (int i = 0; i < n; ++i)
        check(!s.request(i, 1000, 1, 0, 5000000), "explicit host denial wins over age");
}

static void interrupted_service() {
    Budget s;
    s.process_turn(0);
    check(!s.request(Budget::TERRAIN, 500, 300, 0, 0), "defer cold demand");
    check(s.before_draw(5000) && s.after_draw(28000), "expensive host");
    s.physics_turn(30000);
    check(s.invalidate_estimates(), "unprice changed context");
    s.process_turn(33000);
    check(!s.request(Budget::TERRAIN, 500, 300, 0, 34000), "do not lend stale credit");
    check(s.before_draw(35000) && s.after_draw(57000), "first new price");
    s.physics_turn(58000);
    check(s.request(Budget::TERRAIN, 500, 300, 0, 58001) == 500, "carry only after a completed submission");
    check(s.finish(false, 1, 58301), "hand back service");
    s.physics_turn(60000);
    s.process_turn(61000);
    check(!s.request(Budget::TERRAIN, 500, 300, 0, 61000), "a new job cannot inherit completed work");
    check(!s.request(Budget::TERRAIN_RELEASE, 500, 300, 0, 62000), "queue a late cleanup");
    check(s.before_draw(63000) && s.after_draw(92000), "host is still slow");
    s.process_turn(93000);
    check(s.before_draw(95000) && s.after_draw(116000), "post-draw release opportunity");
    check(s.request(Budget::TERRAIN_RELEASE, 500, 300, 0, 116000) == 500, "deferred retirement must make progress");
    check(s.finish(true, 1, 117010) && s.oversize_draws == 1, "account the entire overrun");
}

int main() {
    overloaded_host();
    interrupted_service();
    cover_window();
    handoff();
    periods();
    skipped_draws();
    capacity();
    pressure();
    competing_batches();
    burst();
    std::printf("STREAMING_BUDGET checks=%d failures=0 bytes=%zu\n", checks, sizeof(Budget));
}
