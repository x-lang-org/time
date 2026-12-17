// Copyright 2015 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module rate

import context
import math
import sync
import sync.atomic
import testing
import time

export function test_limit(mutable t: &testing::T) {
    if (10 as Limit) == INF {
        t.errorf("Limit(10) == Inf should be false")
    }
}

function close_enough(mutable a: Limit, mutable b: Limit) -> boolean {
    return (math::abs((a as float) / (b as float)) - 1.0) < 1e-9
}

export function test_every(mutable t: &testing::T) {
    let mutable cases = ([struct { interval: time::Duration, lim: Limit }]) { struct { interval: time::Duration, lim: Limit } { interval: 0, lim: INF }, struct { interval: time::Duration, lim: Limit } { interval: -1, lim: INF }, struct { interval: time::Duration, lim: Limit } { interval: 1 * time::NANOSECOND, lim: (1e9 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 1 * time::MICROSECOND, lim: (1e6 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 1 * time::MILLISECOND, lim: (1e3 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 10 * time::MILLISECOND, lim: (100 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 100 * time::MILLISECOND, lim: (10 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 1 * time::SECOND, lim: (1 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 2 * time::SECOND, lim: (0.5 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: ((2.5 * (time::SECOND as float)) as time::Duration), lim: (0.4 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 4 * time::SECOND, lim: (0.25 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: 10 * time::SECOND, lim: (0.1 as Limit) }, struct { interval: time::Duration, lim: Limit } { interval: (math::MAX_INT64 as time::Duration), lim: ((1e9 / (math::MAX_INT64 as float)) as Limit) } }
    for tc in cases {
        let mutable lim = every(tc.interval)
        if not close_enough(lim, tc.lim) {
            t.errorf("Every(%v) = %v want %v", tc.interval, lim, tc.lim)
        }
    }
}

const D = 100 * time::MILLISECOND

let t0 = time::now()
let t1 = t0.add((1 as time::Duration) * D)
let t2 = t0.add((2 as time::Duration) * D)
let t3 = t0.add((3 as time::Duration) * D)
let t4 = t0.add((4 as time::Duration) * D)
let t5 = t0.add((5 as time::Duration) * D)
let t9 = t0.add((9 as time::Duration) * D)

struct Allow {
    t: time::Time,
    toks: float,
    n: integer,
    ok: boolean,
}

function run(mutable t: &testing::T, mutable lim: &Limiter, mutable allows: [Allow]) {
    t.helper()
    for (i, allow) in allows {
        {
            let mutable toks = lim.tokens_at(allow.t)
            if toks != allow.toks {
                t.errorf("step %d: lim.TokensAt(%v) = %v want %v", i, allow.t, toks, allow.toks)
            }
        }
        let mutable ok = lim.allown(allow.t, allow.n)
        if ok != allow.ok {
            t.errorf("step %d: lim.AllowN(%v, %v) = %v want %v", i, allow.t, allow.n, ok, allow.ok)
        }
    }
}

export function test_limiter_burst1(mutable t: &testing::T) {
    run(t, new_limiter(10, 1), ([Allow]) { Allow { t: t0, toks: 1, n: 1, ok: true }, Allow { t: t0, toks: 0, n: 1, ok: false }, Allow { t: t0, toks: 0, n: 1, ok: false }, Allow { t: t1, toks: 1, n: 1, ok: true }, Allow { t: t1, toks: 0, n: 1, ok: false }, Allow { t: t1, toks: 0, n: 1, ok: false }, Allow { t: t2, toks: 1, n: 2, ok: false }, Allow { t: t2, toks: 1, n: 1, ok: true }, Allow { t: t2, toks: 0, n: 1, ok: false } })
}

export function test_limiter_burst3(mutable t: &testing::T) {
    run(t, new_limiter(10, 3), ([Allow]) { Allow { t: t0, toks: 3, n: 2, ok: true }, Allow { t: t0, toks: 1, n: 2, ok: false }, Allow { t: t0, toks: 1, n: 1, ok: true }, Allow { t: t0, toks: 0, n: 1, ok: false }, Allow { t: t1, toks: 1, n: 4, ok: false }, Allow { t: t2, toks: 2, n: 1, ok: true }, Allow { t: t3, toks: 2, n: 1, ok: true }, Allow { t: t4, toks: 2, n: 1, ok: true }, Allow { t: t4, toks: 1, n: 1, ok: true }, Allow { t: t4, toks: 0, n: 1, ok: false }, Allow { t: t4, toks: 0, n: 1, ok: false }, Allow { t: t9, toks: 3, n: 3, ok: true }, Allow { t: t9, toks: 0, n: 0, ok: true } })
}

export function test_limiter_jump_backwards(mutable t: &testing::T) {
    run(t, new_limiter(10, 3), ([Allow]) { Allow { t: t1, toks: 3, n: 1, ok: true }, Allow { t: t0, toks: 2, n: 1, ok: true }, Allow { t: t0, toks: 1, n: 1, ok: true }, Allow { t: t0, toks: 0, n: 1, ok: false }, Allow { t: t0, toks: 0, n: 1, ok: false }, Allow { t: t1, toks: 1, n: 1, ok: true }, Allow { t: t1, toks: 0, n: 1, ok: false }, Allow { t: t1, toks: 0, n: 1, ok: false }, Allow { t: t2, toks: 1, n: 1, ok: true }, Allow { t: t2, toks: 0, n: 1, ok: false }, Allow { t: t2, toks: 0, n: 1, ok: false } })
}

// Ensure that tokensFromDuration doesn't produce
// rounding errors by truncating nanoseconds.
// See golang.org/issues/34861.
export function test_limiter_no_truncation_errors(mutable t: &testing::T) {
    if not new_limiter(0.7692307692307693, 1).allow() {
        t.fatal("expected true")
    }
}

// testTime is a fake time used for testing.
struct TestTime {
    mu: sync::Mutex,
    cur: time::Time,
    timers: [TestTimer],
}

// testTimer is a fake timer.
struct TestTimer {
    when: time::Time,
    ch: Channel<time::Time>,
}

// now returns the current fake time.
function (mutable tt: &TestTime).now() -> time::Time {
    tt.mu.lock()
    defer tt.mu.unlock()
    return tt.cur
}

// newTimer creates a fake timer. It returns the channel,
// a function to stop the timer (which we don't care about),
// and a function to advance to the next timer.
function (mutable tt: &TestTime).new_timer(mutable dur: time::Duration) -> (Channel<time::Time>, () -> boolean, () -> unit) {
    tt.mu.lock()
    defer tt.mu.unlock()
    let mutable ch = Channel<time::Time>::new(1)
    let mutable timer = TestTimer { when: tt.cur.add(dur), ch: ch }
    tt.timers = tt.timers.appending(timer)
    return (ch, function() -> boolean {
        return true
    }, tt.advance_to_timer)
}

// since returns the fake time since the given time.
function (mutable tt: &TestTime).since(mutable t: time::Time) -> time::Duration {
    tt.mu.lock()
    defer tt.mu.unlock()
    return tt.cur.sub(t)
}

// advance advances the fake time.
function (mutable tt: &TestTime).advance(mutable dur: time::Duration) {
    tt.mu.lock()
    defer tt.mu.unlock()
    tt.advance_unlocked(dur)
}

// advanceUnlocked advances the fake time, assuming it is already locked.
function (mutable tt: &TestTime).advance_unlocked(mutable dur: time::Duration) {
    tt.cur = tt.cur.add(dur)
    let mutable i = 0
    while i < tt.timers.length() {
        if tt.timers[i].when.after(tt.cur) {
            i += 1
        } else {
            tt.timers[i].ch.send(tt.cur)
            tt.timers[i..].copy_from(tt.timers[i + 1..])
            tt.timers = tt.timers[..<tt.timers.length() - 1]
        }
    }
}

// advanceToTimer advances the time to the next timer.
function (mutable tt: &TestTime).advance_to_timer() {
    tt.mu.lock()
    defer tt.mu.unlock()
    if tt.timers.length() == 0 {
        panic("no timer")
    }
    let mutable when_ = tt.timers[0].when
    for timer in tt.timers[1..] {
        if timer.when.before(when_) {
            when_ = timer.when
        }
    }
    tt.advance_unlocked(when_.sub(tt.cur))
}

// makeTestTime hooks the testTimer into the package.
function make_test_time(mutable t: &testing::T) -> &TestTime {
    return &TestTime { cur: time::now() }
}

export function test_simultaneous_requests(mutable t: &testing::T) {
    const LIMIT = 1
    const BURST = 5
    const NUM_REQUESTS = 15
    let mutable wg: sync::WaitGroup = sync::WaitGroup {}
    let mutable num_ok = (0 as uint32)
    let mutable lim = new_limiter(LIMIT, BURST)
    let mutable f = function() {
        defer wg.done()
        {
            let mutable ok = lim.allow()
            if ok {
                atomic::add_uint32(&num_ok, 1)
            }
        }
    }
    wg.add(NUM_REQUESTS)
    {
        let mutable i = 0
        while i < NUM_REQUESTS {
            concurrently { f() }
            i += 1
        }
    }
    wg.wait()
    if num_ok != BURST {
        t.errorf("numOK = %d, want %d", num_ok, BURST)
    }
}

export function test_long_running_qps(mutable t: &testing::T) {
    const LIMIT = 100
    const BURST = 100
    let mutable num_ok = (0 as int32)
    let mutable tt = make_test_time(t)
    let mutable lim = new_limiter(LIMIT, BURST)
    let mutable start = tt.now()
    let mutable end = start.add(5 * time::SECOND)
    while tt.now().before(end) {
        {
            let mutable ok = lim.allown(tt.now(), 1)
            if ok {
                num_ok += 1
            }
        }
        tt.advance(2 * time::MILLISECOND)
    }
    let mutable elapsed = tt.since(start)
    let mutable ideal = BURST + ((LIMIT * (elapsed as float)) / (time::SECOND as float))
    {
        let mutable want = ((ideal + 1) as int32)
        if num_ok > want {
            t.errorf("numOK = %d, want %d (ideal %f)", num_ok, want, ideal)
        }
    }
    {
        let mutable want_1 = ((0.999 * ideal) as int32)
        if num_ok < want_1 {
            t.errorf("numOK = %d, want %d (ideal %f)", num_ok, want_1, ideal)
        }
    }
}

// A request provides the arguments to lim.reserveN(t, n) and the expected results (act, ok).
struct Request {
    t: time::Time,
    n: integer,
    act: time::Time,
    ok: boolean,
}

// dFromDuration converts a duration to the nearest multiple of the global constant d.
function d_from_duration(mutable dur: time::Duration) -> integer {
    return (((dur + (D / 2)) / D) as integer)
}

// dSince returns multiples of d since t0
function d_since(mutable t: time::Time) -> integer {
    return d_from_duration(t.sub(t0))
}

function run_reserve(mutable t: &testing::T, mutable lim: &Limiter, mutable req: Request) -> &Reservation {
    t.helper()
    return run_reserve_max(t, lim, req, INF_DURATION)
}

// runReserveMax attempts to reserve req.n tokens at time req.t, limiting the delay until action to
// maxReserve. It checks whether the response matches req.act and req.ok. If not, it reports a test
// error including the difference from expected durations in multiples of d (global constant).
function run_reserve_max(mutable t: &testing::T, mutable lim: &Limiter, mutable req: Request, mutable max_reserve: time::Duration) -> &Reservation {
    t.helper()
    let mutable r = lim.reserven_1(req.t, req.n, max_reserve)
    if (r.ok_field and (d_since(r.time_to_act) != d_since(req.act))) or (r.ok_field != req.ok) {
        t.errorf("lim.reserveN(t%d, %v, %v) = (t%d, %v) want (t%d, %v)", d_since(req.t), req.n, max_reserve, d_since(r.time_to_act), r.ok_field, d_since(req.act), req.ok)
    }
    return &r
}

export function test_simple_reserve(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 2, act: t2, ok: true })
    run_reserve(t, lim, Request { t: t3, n: 2, act: t4, ok: true })
}

export function test_mix(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 3, act: t1, ok: false })
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    run(t, lim, ([Allow]) { Allow { t: t1, toks: 1, n: 2, ok: false } })
    run_reserve(t, lim, Request { t: t1, n: 2, act: t2, ok: true })
    run(t, lim, ([Allow]) { Allow { t: t1, toks: -1, n: 1, ok: false } })
    run(t, lim, ([Allow]) { Allow { t: t3, toks: 1, n: 1, ok: true } })
}

export function test_cancel_invalid(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 3, act: t3, ok: false })
    r.cancel_at(t0)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t2, ok: true })
}

export function test_cancel_last(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 2, act: t2, ok: true })
    r.cancel_at(t1)
    run_reserve(t, lim, Request { t: t1, n: 2, act: t2, ok: true })
}

export function test_cancel_too_late(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 2, act: t2, ok: true })
    r.cancel_at(t3)
    run_reserve(t, lim, Request { t: t3, n: 2, act: t4, ok: true })
}

export function test_cancel0_tokens(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 1, act: t1, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 1, act: t2, ok: true })
    r.cancel_at(t0)
    run_reserve(t, lim, Request { t: t0, n: 1, act: t3, ok: true })
}

export function test_cancel1_token(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 2, act: t2, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 1, act: t3, ok: true })
    r.cancel_at(t2)
    run_reserve(t, lim, Request { t: t2, n: 2, act: t4, ok: true })
}

export function test_cancel_multi(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 4)
    run_reserve(t, lim, Request { t: t0, n: 4, act: t0, ok: true })
    let mutable ra = run_reserve(t, lim, Request { t: t0, n: 3, act: t3, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 1, act: t4, ok: true })
    let mutable rc = run_reserve(t, lim, Request { t: t0, n: 1, act: t5, ok: true })
    rc.cancel_at(t1)
    ra.cancel_at(t1)
    run_reserve(t, lim, Request { t: t1, n: 3, act: t5, ok: true })
}

export function test_reserve_jump_back(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t1, n: 2, act: t1, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 1, act: t1, ok: true })
    run_reserve(t, lim, Request { t: t2, n: 2, act: t3, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 3, act: time::Time {}, ok: false })
    run_reserve(t, lim, Request { t: t2, n: 1, act: t4, ok: true })
    run_reserve_max(t, lim, Request { t: t0, n: 2, act: time::Time {}, ok: false }, D)
    run_reserve(t, lim, Request { t: t2, n: 1, act: t5, ok: true })
}

export function test_reserve_jump_back_cancel(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    run_reserve(t, lim, Request { t: t1, n: 2, act: t1, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t1, n: 2, act: t3, ok: true })
    run_reserve(t, lim, Request { t: t1, n: 1, act: t4, ok: true })
    r.cancel_at(t0)
    run_reserve(t, lim, Request { t: t1, n: 2, act: t4, ok: true })
}

export function test_reserve_set_limit(mutable t: &testing::T) {
    let mutable lim = new_limiter(5, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 2, act: t4, ok: true })
    lim.set_limit_at(t2, 10)
    run_reserve(t, lim, Request { t: t2, n: 1, act: t4, ok: true })
}

export function test_reserve_set_burst(mutable t: &testing::T) {
    let mutable lim = new_limiter(5, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    run_reserve(t, lim, Request { t: t0, n: 2, act: t4, ok: true })
    lim.set_burst_at(t3, 4)
    run_reserve(t, lim, Request { t: t0, n: 4, act: t9, ok: true })
}

export function test_reserve_set_limit_cancel(mutable t: &testing::T) {
    let mutable lim = new_limiter(5, 2)
    run_reserve(t, lim, Request { t: t0, n: 2, act: t0, ok: true })
    let mutable r = run_reserve(t, lim, Request { t: t0, n: 2, act: t4, ok: true })
    lim.set_limit_at(t2, 10)
    r.cancel_at(t2)
    run_reserve(t, lim, Request { t: t2, n: 2, act: t3, ok: true })
}

export function test_reserve_max(mutable t: &testing::T) {
    let mutable lim = new_limiter(10, 2)
    let mutable maxt = D
    run_reserve_max(t, lim, Request { t: t0, n: 2, act: t0, ok: true }, maxt)
    run_reserve_max(t, lim, Request { t: t0, n: 1, act: t1, ok: true }, maxt)
    run_reserve_max(t, lim, Request { t: t0, n: 1, act: t2, ok: false }, maxt)
}

struct Wait {
    name: string,
    ctx: context::Context,
    n: integer,
    delay: integer,
    nil_err: boolean,
}

function run_wait(mutable t: &testing::T, mutable tt: &TestTime, mutable lim: &Limiter, mutable w: Wait) {
    t.helper()
    let mutable start = tt.now()
    let mutable err = lim.wait_1(w.ctx, w.n, start, tt.new_timer)
    let mutable delay = tt.since(start)
    if ((w.nil_err and (err != nil)) or (not w.nil_err and (err == nil))) or not wait_delay_ok(w.delay, delay) {
        let mutable err_string = "<nil>"
        if not w.nil_err {
            err_string = "<non-nil error>"
        }
        t.errorf("lim.WaitN(%v, lim, %v) = %v with delay %v; want %v with delay %v (±%v)", w.name, w.n, err, delay, err_string, D * (w.delay as time::Duration), D / 2)
    }
}

// waitDelayOk reports whether a duration spent in WaitN is “close enough” to
// wantD multiples of d, given scheduling slop.
function wait_delay_ok(mutable wantd: integer, mutable got: time::Duration) -> boolean {
    let mutable gotd = d_from_duration(got)
    if gotd < wantd {
        return false
    }
    let mutable maxd = ((wantd * 3) + 1) / 2
    return gotd <= maxd
}

export function test_wait_simple(mutable t: &testing::T) {
    let mutable tt = make_test_time(t)
    let mutable lim = new_limiter(10, 3)
    let (mutable ctx, mutable cancel) = context::with_cancel(context::background())
    cancel()
    run_wait(t, tt, lim, Wait { name: "already-cancelled", ctx: ctx, n: 1, delay: 0, nil_err: false })
    run_wait(t, tt, lim, Wait { name: "exceed-burst-error", ctx: context::background(), n: 4, delay: 0, nil_err: false })
    run_wait(t, tt, lim, Wait { name: "act-now", ctx: context::background(), n: 2, delay: 0, nil_err: true })
    run_wait(t, tt, lim, Wait { name: "act-later", ctx: context::background(), n: 3, delay: 2, nil_err: true })
}

export function test_wait_cancel(mutable t: &testing::T) {
    let mutable tt = make_test_time(t)
    let mutable lim = new_limiter(10, 3)
    let (mutable ctx, mutable cancel) = context::with_cancel(context::background())
    run_wait(t, tt, lim, Wait { name: "act-now", ctx: ctx, n: 2, delay: 0, nil_err: true })
    let (mutable ch, _, _) = tt.new_timer(D)
    concurrently { function() {
            ch.receive()
            cancel()
        }() }
    run_wait(t, tt, lim, Wait { name: "will-cancel", ctx: ctx, n: 3, delay: 1, nil_err: false })
    t.logf("tokens:%v last:%v lastEvent:%v", lim.tokens_field, lim.last, lim.last_event)
    run_wait(t, tt, lim, Wait { name: "act-now-after-cancel", ctx: context::background(), n: 2, delay: 0, nil_err: true })
}

export function test_wait_timeout(mutable t: &testing::T) {
    let mutable tt = make_test_time(t)
    let mutable lim = new_limiter(10, 3)
    let (mutable ctx, mutable cancel) = context::with_timeout(context::background(), D)
    defer cancel()
    run_wait(t, tt, lim, Wait { name: "act-now", ctx: ctx, n: 2, delay: 0, nil_err: true })
    run_wait(t, tt, lim, Wait { name: "w-timeout-err", ctx: ctx, n: 3, delay: 0, nil_err: false })
}

export function test_wait_inf(mutable t: &testing::T) {
    let mutable tt = make_test_time(t)
    let mutable lim = new_limiter(INF, 0)
    run_wait(t, tt, lim, Wait { name: "exceed-burst-no-error", ctx: context::background(), n: 3, delay: 0, nil_err: true })
}

export function benchmark_allown(mutable b: &testing::B) {
    let mutable lim = new_limiter(every(1 * time::SECOND), 1)
    let mutable now = time::now()
    b.report_allocs()
    b.reset_timer()
    b.run_parallel(function(mutable pb: &testing::PB) {
        while pb.next() {
            lim.allown(now, 1)
        }
    })
}

export function benchmark_waitn_no_delay(mutable b: &testing::B) {
    let mutable lim = new_limiter((b.n as Limit), b.n)
    let mutable ctx = context::background()
    b.report_allocs()
    b.reset_timer()
    {
        let mutable i = 0
        while i < b.n {
            lim.waitn(ctx, 1)
            i += 1
        }
    }
}

export function test_zero_limit(mutable t: &testing::T) {
    let mutable r = new_limiter(0, 1)
    if not r.allow() {
        t.errorf("Limit(0, 1) want true when first used")
    }
    if r.allow() {
        t.errorf("Limit(0, 1) want false when already used")
    }
}

export function test_set_after_zero_limit(mutable t: &testing::T) {
    let mutable lim = new_limiter(0, 1)
    if not lim.allow() {
        t.errorf("Limit(0, 1) want true when first used")
    }
    if lim.allow() {
        t.errorf("Limit(0, 1) want false when already used")
    }
    lim.set_limit(10)
    let mutable tt = make_test_time(t)
    run_wait(t, tt, lim, Wait { name: "wait-after-set-nonzero-after-zero", ctx: context::background(), n: 1, delay: 1, nil_err: true })
}

// TestTinyLimit tests that a limiter does not allow more than burst, when the rate is tiny.
// Prior to resolution of issue 71154, this test
// would fail on amd64 due to overflow in durationFromTokens.
export function test_tiny_limit(mutable t: &testing::T) {
    let mutable lim = new_limiter(1e-10, 1)
    if not lim.allow() {
        t.errorf("Limit(1e-10, 1) want true when first used")
    }
    if lim.allow() {
        t.errorf("Limit(1e-10, 1) want false when already used")
    }
}
