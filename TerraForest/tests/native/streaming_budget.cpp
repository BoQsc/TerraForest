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

int main() {
    periods();
    capacity();
    pressure();
    std::printf("STREAMING_BUDGET checks=%d failures=0 bytes=%zu\n", checks, sizeof(Budget));
}
