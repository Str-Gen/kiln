# F357–F360 · Scope controls and checked replacement

[Contract](../scope.md#f357--rearm-an-action) · [Boost.Scope controls](../references.md#rearming-and-checked-resource-comparisons) · [Verification](verification.md)

## Observable effects

A borrowed control and its guard share a flag. Each completed
block clears it before dispatch. The action stays available for
explicit reuse. Native checks exercise moves, calls outside the
block and re-entry. Starting inactive lets a caller arm cleanup
only after acquisition succeeds.

Conditional guards test activity and exit kind before invoking
the predicate. A predicate cannot raise. The pin also rejected
two closures borrowing the same log mutably. Tests record effects
through shared ownership and verify the original exception
propagates. A resource replacement checks the candidate before
releasing the previous resource. A failed check preserves both
owners, including a move-only candidate.

The Boost traces agreed on 13,122 flag histories, 432 nested
guard exits, 128 predicate and action sequences and 78,125 resource
sequences. The latter two controls compose Boost operations to
match the order of effects. At `183b354` AMD passed 1,592 export
checks, 856 runners with 3,559 cases, 854 examples, ten package
and export jobs, 120 portability jobs and 306 optimized driver
builds. See `profiling/blue0/dec29/w90`. Intel passed focused
tests and examples, builds and package clients.

## Per-event decisions

All 25 [mode and size combinations](../references.md#guard-and-replacement-timing-procedure)
agreed across both hosts. Each cell gives Mojo then C++ median
± MAD in µs per 65,539 events over 21 samples. The direct branch
is a separate baseline in each language.

| Operation | AMD | Intel |
|---|---|---|
| Direct | 60.6±0.031 / 82±1.1 | 110±2.4 / 127±9 |
| Arm after construction | 60.5±0.031 / 89.1±1.5 | 102±6.3 / 113±6.6 |
| Predicate | 60.5±0.02 / 95.4±0.93 | 92.2±2.4 / 98.5±11 |
| Rearm and move | 60.5±0.031 / 92.3±1.2 | 89.9±6 / 94.1±8.9 |
| Replace | 207±1.5 / 185±3.5 | 179±1.7 / 163±6.1 |

The three native guard variants tracked the direct branch closely
on AMD. Intel showed more variation. The Boost composition for
checked replacement took less time on both machines here.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.20 | 306344 | 28250 | 12032 |
| AMD Boost | 0.52 | 166484 | 11488 | 12032 |
| Intel Mojo | 4.04 | 324092 | 28669 | 17228 |
| Intel Boost | 0.94 | 190120 | 10597 | 13792 |

Both reduced native runs used ten aligned allocations on each
host. Doubling repetitions added none. Raw results are in
`profiling/F360/{amd,intel}/trial1`.
