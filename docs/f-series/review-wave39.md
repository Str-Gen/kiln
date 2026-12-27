# F153–F156 · Hierarchical state machines

[API](../state-machine.md) · [Comparison](../references.md#booststatechart-hierarchical-dispatch) · [Driver](../../benchmarks/state_machine.mojo)

## Transition and replay order

An existing parent has a smaller ID than its children, excluding
cycles. Raise the deeper of two states to equal depth, then walk
both to their least common ancestor. A virtual root joins separate
trees. Save the entry path in reverse and iterate it backwards.
The leaf and history change only after all callbacks succeed.

A held event carries its deferrer's ID. Each state records whether
it holds any events. If no deferrer leaves, the payload queue stays
untouched. Otherwise pop a fixed number of held entries from the
back, prepending each to its destination. This preserves order in
both subsequences and puts newly released work before any ready
suffix. Remove a retry candidate before processing it, leaving
space for a second deferral or for restoration on error.

## Checks

A separate seven-state model covers 10,001 events. Native tests
also exercise a 4,097-state chain, three-level shallow history,
ancestor fallback, callback failures, move-only payload cleanup,
bounded replay and nested release ahead of an older ready suffix.
An early implementation rotated the held queue on every transition.
The regression test keeps 128 events in a parent across 257 child
transitions and checks the move count before releasing all 128.
All four runners passed address and leak checks. Four negative
builds cover a copied machine, missing signal, wrong payload type
and use after move.

All 65,537 observations agreed with Boost.Statechart, including
the stop record. This comparison checks the leaf and a rolling
digest of callback order. The native tests also check individual
records directly. Kiln's retry policy, capacity and callback-error
guarantees are independently tested.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7,
65, 257, 1,027 and 4,099 events. Restart the reference sequence for
each length. Time setup through shutdown with mixed input and
with the low two bits forced to 01 to alternate pause and resume.
All 420 checksums matched.

Median ± median absolute deviation in ns follows.

| Input | Events | Kiln | Boost |
|---|---:|---:|---:|
| Mixed | 7 | 576 ± 8 | 164 ± 1 |
| Mixed | 4,099 | 140,248 ± 190 | 71,792 ± 107 |
| Pause and resume | 4,099 | 143,366 ± 120 | 72,176 ± 207 |

The dynamic table costs more here than Boost's static state graph.
The original mixed implementation measured 147,733 ± 277 ns at
4,099 events. The queue change chiefly removes work with long-lived
deferrals. Dispatch depends on preceding events, so the benchmark
uses one scalar stream.

## Integration

Eight focused tasks took 4.7 seconds on four workers. Eight package
clients took 4.7 seconds on five. Formatting left 1,492 files
unchanged. The package measured 5,444,637 bytes. The lock stayed
unchanged. All 902 tasks passed in 335.7 seconds on seven workers.
The 452 runners covered 2,086 reported cases and three standalone
checks, alongside 450 examples. Generic x86-64 passed the 13
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 696 relative links.
