# F161–F164 · Bounded handoff

[Contract](../handoff.md) · [Comparison](../references.md#boostlockfree-and-boostatomic-handoff) · [Driver](../../benchmarks/handoff.mojo)

## Why the transfers are safe

Count positions modulo capacity plus one. Only the producer
advances the published position and only the consumer advances
the retired position. Equality means empty. The next publication
would meet the retired position exactly when full. A stale
observation can reduce the available count. Neither side can
advance a whole lap beyond the position acquired from its peer.
Each side reads the peer's atomic writes in modification order.

A producer acquires retirement before initializing free slots.
It releases publication after the last write. A consumer acquires
publication before moving any value out, then releases retirement
after the last move. These edges order initialization before use
and removal before reuse, including across wraparound. A batch
operates on at most two disjoint runs. The private storage cannot
alias the destination. Destroying its old prefix and moving both
runs into place uses non-raising operations. The final ArcPointer
drop synchronizes with earlier drops and destroys the remaining
live interval before freeing its allocation.

The latest-value channel assigns a private slot to each endpoint
and one to a shared atomic index. A successful exchange trades
the caller's private slot for the one named by the previous index.
Only that caller can now use the acquired slot. The unread bit
travels with the index. A failed compare-exchange touches no
payload. Even when an index repeats, the successful exchange
acquires the current publication. The writer drops an unread
value it displaces. The reader moves out a value only once.

Both exchanges and counter updates use acquire-release success
and acquire failure. Counter checks use the remaining capacity
or the old count before adding or subtracting. A failed exchange
updates the expected value and forces a fresh check. These are
algorithmic guarantees subject to the target atomic implementation.

## Checks

All 65,536 sequential rows matched the two Boost libraries. The
native suite also checks a standard Deque model, both last-drop
orders on a wrapped queue, move-only rejection, exact destruction
counts, independent copies, untouched tails, empty inputs and
the full UInt64 limit. Four tasks reserved 32,768 distinct offsets.
All four runners passed address and leak checks. Negative builds
reject copying each endpoint and bulk copying a move-only payload.

The native tests use the pinned runtime task API only in test
code. They make bounded attempts even if scheduled serially.
A separate stress run on two logical CPUs required producer and
consumer progress, with a timeout. Three repetitions each moved
2²⁰ four-word messages at capacities 1, 67 and 4,093 and through
batches of 47 in and 61 out at capacities 31 and 1,221. All
15,728,640 accepted messages were intact and in order. Each
latest-value run published another 2²⁰ messages. Readers observed
strictly increasing, untorn snapshots ending at the last update.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7,
65, 257, 1,027 and 4,099 entries. Take each high 31-bit value from
the reference generator. Time alternating single-thread production
and consumption in groups of up to 37 in a ring of capacity 63.
Separately read every third publication and drain once at the end.
The counter workload includes construction and mixes reserve,
saturate and release by value modulo three. All 1,260 checksums
matched. Median ± median absolute deviation in ns at 4,099 follows.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Single-item FIFO | 5,231 ± 3 | 4,333 ± 7 | 3,305 ± 10 |
| Batched FIFO | 4,463 ± 10 | 2,126 ± 14 | 1,893 ± 17 |
| Latest | 23,045 ± 13 | 23,005 ± 3 | 20,892 ± 13 |
| Counter | 11,053 ± 3 | 11,050 ± 3 | 10,766 ± 3 |

Caching the peer position slowed this scalar workload to 6,787 ns.
It also increased transfer times in the two-worker check, even
with separated indices. Keep direct acquire loads. Replacing
optional queue slots with an owned allocation and contiguous
transfers removed per-item presence tags. The latest-value
channel still uses three optional values. These one-thread
figures do not predict contended throughput or latency.

## Integration

Eight focused tasks took 3.8 seconds and eight package clients
took 3.7 seconds. Formatting left 1,512 files unchanged. The
package measured 5,492,333 bytes with the same lock. All 918
tasks passed in 342.7 seconds on seven workers. The 460 runners
covered 2,115 reported cases and three standalone checks alongside
458 examples. All 14 focused tests ran on generic x86-64.
The eight clients and driver compiled for generic Linux AArch64.
The generated LLVM showed acquire loads, release stores and
acquire-release compare-exchanges. The generic Arm output used
`ldar`, `stlr` and exclusive atomic loops where applicable.
Intel and Arm execution are pending.
Documentation checks followed 709 relative links.
