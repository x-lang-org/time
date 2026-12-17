// Copyright 2022 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module rate

import sync
import time

// Sometimes will perform an action occasionally.  The First, Every, and
// Interval fields govern the behavior of Do, which performs the action.
// A zero Sometimes value will perform an action exactly once.
//
// # Example: logging with rate limiting
//
//	var sometimes = rate.Sometimes{First: 3, Interval: 10*time.Second}
//	func Spammy() {
//	        sometimes.Do(func() { log.Info("here I am!") })
//	}
export struct Sometimes {
    export first: integer,
    export every: integer,
    export interval: time::Duration,
    mu: sync::Mutex,
    count: integer,
    last: time::Time,
}

// Do runs the function f as allowed by First, Every, and Interval.
//
// The model is a union (not intersection) of filters.  The first call to Do
// always runs f.  Subsequent calls to Do run f if allowed by First or Every or
// Interval.
//
// A non-zero First:N causes the first N Do(f) calls to run f.
//
// A non-zero Every:M causes every Mth Do(f) call, starting with the first, to
// run f.
//
// A non-zero Interval causes Do(f) to run f if Interval has elapsed since
// Do last ran f.
//
// Specifying multiple filters produces the union of these execution streams.
// For example, specifying both First:N and Every:M causes the first N Do(f)
// calls and every Mth Do(f) call, starting with the first, to run f.  See
// Examples for more.
//
// If Do is called multiple times simultaneously, the calls will block and run
// serially.  Therefore, Do is intended for lightweight operations.
//
// Because a call to Do may block until f returns, if f causes Do to be called,
// it will deadlock.
export function (mutable s: &Sometimes).do(mutable f: () -> unit) {
    s.mu.lock()
    defer s.mu.unlock()
    if (((s.count == 0) or ((s.first > 0) and (s.count < s.first))) or ((s.every > 0) and ((s.count % s.every) == 0))) or ((s.interval > 0) and (time::since(s.last) >= s.interval)) {
        f()
        if s.interval > 0 {
            s.last = time::now()
        }
    }
    s.count += 1
}
