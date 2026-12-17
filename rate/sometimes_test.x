// Copyright 2022 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module rate_test

import fmt
import math
import testing
import time
import "golang.org/x/time/rate"

export function example_sometimes_once() {
    let mutable s: rate::Sometimes = rate::Sometimes {}
    s.do(function() {
        fmt::println("1")
    })
    s.do(function() {
        fmt::println("2")
    })
    s.do(function() {
        fmt::println("3")
    })
}

export function example_sometimes_first() {
    let mutable s = rate::Sometimes { first: 2 }
    s.do(function() {
        fmt::println("1")
    })
    s.do(function() {
        fmt::println("2")
    })
    s.do(function() {
        fmt::println("3")
    })
}

export function example_sometimes_every() {
    let mutable s = rate::Sometimes { every: 2 }
    s.do(function() {
        fmt::println("1")
    })
    s.do(function() {
        fmt::println("2")
    })
    s.do(function() {
        fmt::println("3")
    })
}

export function example_sometimes_interval() {
    let mutable s = rate::Sometimes { interval: 1 * time::SECOND }
    s.do(function() {
        fmt::println("1")
    })
    s.do(function() {
        fmt::println("2")
    })
    time::sleep(1 * time::SECOND)
    s.do(function() {
        fmt::println("3")
    })
}

export function example_sometimes_mix() {
    let mutable s = rate::Sometimes { first: 2, every: 2, interval: 2 * time::SECOND }
    s.do(function() {
        fmt::println("1 (First:2)")
    })
    s.do(function() {
        fmt::println("2 (First:2)")
    })
    s.do(function() {
        fmt::println("3 (Every:2)")
    })
    time::sleep(2 * time::SECOND)
    s.do(function() {
        fmt::println("4 (Interval)")
    })
    s.do(function() {
        fmt::println("5 (Every:2)")
    })
    s.do(function() {
        fmt::println("6")
    })
}

export function test_sometimes_zero(mutable t: &testing::T) {
    let mutable s = rate::Sometimes { interval: 0 }
    s.do(function() {
    })
    s.do(function() {
    })
}

export function test_sometimes_max(mutable t: &testing::T) {
    let mutable s = rate::Sometimes { interval: math::MAX_INT64 }
    s.do(function() {
    })
    s.do(function() {
    })
}

export function test_sometimes_negative(mutable t: &testing::T) {
    let mutable s = rate::Sometimes { interval: -1 }
    s.do(function() {
    })
    s.do(function() {
    })
}

export function benchmark_sometimes(mutable b: &testing::B) {
    b.run("no-interval", function(mutable b_1: &testing::B) {
        let mutable s = rate::Sometimes { every: 10 }
        {
            let mutable i = 0
            while i < b_1.n {
                s.do(function() {
                })
                i += 1
            }
        }
    })
    b.run("with-interval", function(mutable b_2: &testing::B) {
        let mutable s_1 = rate::Sometimes { interval: time::SECOND }
        {
            let mutable i_1 = 0
            while i_1 < b_2.n {
                s_1.do(function() {
                })
                i_1 += 1
            }
        }
    })
}
