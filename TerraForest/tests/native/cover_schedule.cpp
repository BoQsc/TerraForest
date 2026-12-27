// SPDX-License-Identifier: 0BSD
// C++17. Test the cover scheduling policy independently of the scene tree.
#include "../../addons/structures/native/cover_schedule.hpp"
#include "../../addons/tf_runtime/engine/streaming_budget.hpp"
#include <algorithm>
#include <cstdio>
#include <cstdlib>

using Order = terraforest::CoverSchedule;
using Queues = Order::Queues;
static int checks = 0;
static void check(bool valid, const char *what) {
    ++checks;
    if (!valid) {
        std::fprintf(stderr, "cover schedule: %s\n", what);
        std::exit(1);
    }
}

static int drain(Queues waiting, int slots) {
    Order order;
    int total = 0;
    for (const auto q : waiting) total += q;
    int draws = 0;
    while (total > 0) {
        const auto offered = waiting;
        int served = order.publish(offered, slots, [&](int i){
            check(i >= 0 && i < Order::GROUPS && waiting[i] && offered[i] - waiting[i] < 2,
                  "at most two distinct pages per group");
            --waiting[i];
            return true;
        });
        check(served > 0 && served <= slots, "bounded progress");
        total -= served;
        ++draws;
    }
    return draws;
}

// Model a second producer and some draws with no time left for streaming.
// Count real slots, bytes and completed pages across the whole period.
static void shared_periods() {
    using Budget = terraforest::StreamingBudget;
    Budget budget;
    Order order;
    Queues remaining{300,400,400,300,400,200,400,400,400};
    int sent = 0, periods = 0;
    for (int draw = 0; sent < 3200 && draw < 600; ++draw) {
        const int64_t now = int64_t(draw) * 20000;
        const bool closed = (draw % 3 == 0);
        check(budget.start(now,closed ? 10000 : 8000), "open one period");
        if (closed) {
            check(!budget.request_cover(120,now).usec, "a late draw holds all optional work");
            continue;
        }
        check(budget.request(Budget::TERRAIN,300,150,0,now) > 0, "terrain can run before cover");
        const int earlier = periods++ % 7;
        for (int i = 0; i < earlier; ++i) check(budget.claim_upload(4096), "charge terrain");
        check(budget.finish(false,earlier,now+150), "finish terrain");
        const auto grant = budget.request_cover(120,now+150);
        check(grant.usec == 850 && grant.slots == 16-earlier, "borrow only the remaining slots");
        const auto queues = remaining;
        const int count = order.publish(queues,int(grant.slots),[&](int i) {
            check(remaining[i] && queues[i] - remaining[i] < 2, "use the current page only once");
            --remaining[i];
            return true;
        });
        sent += count;
        const int64_t cost = count * 30;
        check(count && cost <= grant.usec, "bounded charge");
        check(budget.finish_cover(sent<3200,count,count,count*64,sent<3200?64:0,now+150+cost),
              "settle the full group");
        check(budget.submitted_bytes == earlier*4096 + count*64 && budget.uploads == earlier + count &&
              budget.spent_us == 150+cost && budget.uploads <= Budget::MAX_UPLOADS, "one shared receipt");
    }
    check(sent == 3200 && budget.totals[Budget::COVER_NATIVE].completed == 3200 &&
          !budget.oversize_draws && !budget.pending_mask(), "complete and release every queue");
}

int main() {
    shared_periods();
    Queues view{300,400,400,300,400,200,400,400,400};
    for (int i = 0; i < Order::GROUPS; ++i) {
        check(drain(view,16) == 200, "3,200 pages at 16 per draw independent of group order");
        std::rotate(view.begin(),view.begin()+1,view.end());
    }
    check(drain({1,1,1,1,1,1,1,1,1}, 1) == 9, "one slot");
    check(drain({0,0,0,0,0,0,0,0,125}, 16) == 63, "local limit with idle peers");
    check(drain({2,3,5,8,2,7,2,1,2},16) == 4, "cannot exceed longest local queue");
    Order order;
    Queues busy{};
    busy.fill(256);
    int seen[Order::GROUPS]{};
    for (int n=0; n<4*Order::GROUPS; ++n) {
        check(!order.publish(busy,0,[&](int){std::abort();return true;}), "a closed draw consumes nothing");
        check(order.publish(busy,1,[&](int i){++seen[i];return true;})==1, "one slot survives pressure");
    }
    for (int visits : seen) check(visits==4, "each group served within a round");

    int admitted=0;
    const int used=order.publish(busy,16,[&](int i) {
        if (i==0 || i==8) return false;
        ++admitted;
        return true;
    });
    check(used==14 && used==admitted, "refused pages do not consume slots or stall other groups");
    check(!order.publish({},16,[&](int){std::abort();return true;}), "an empty view has no lingering jobs");
    int first=-1;
    check(order.publish({0,0,0,1,0,0,0,0,0},16,[&](int i){first=i;return true;})==1 && first==3,
          "a replacement view cannot serve the stale list");
    std::printf("COVER_SCHEDULE checks=%d failures=0 bytes=%zu\n",checks,sizeof(Order));
}
