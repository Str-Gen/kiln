# F281–F284 · State history and triggered entry

[Contracts](../state-history.md) · [Boost fixtures](../references.md#booststatechart-deep-history) · [Verification](verification.md)

## Committed paths

The parent relation uniquely identifies the path to a saved leaf.
Store that ID alongside the existing child ID whenever a successful
exit crosses their parent's boundary. An active target can restore
the configuration being exited. Delaying the writes until the last
entry action has succeeded keeps both records intact on failure.
During replay, the same event remains available for retry.

Each of the four 32,769-row traces agreed with Boost.Statechart
on the active leaf and cumulative callbacks. The last trace includes
the triggering event seen at every entry. Separate native checks
cover saved IDs, independent reset, active reentry, nested failures,
a chain over 8,000 states and move-only event lifetimes. An origin
probe rejects retaining borrowed event bytes in an action.

At `d4bad9d` AMD passed 1,509 unique exports, 780 runners
(3,292 tests), 778 examples, ten package and export checks,
76 portability jobs and 286 driver builds. See
`profiling/blue0/dec29/w71/`. Intel passed the four focused pairs,
two earlier pairs, build and the packaged examples.

## Single-region event costs

Run the [driver](../../benchmarks/state_history.mojo) using
the [state history procedure](../references.md#state-history-timing-procedure).
The event sequence has a loop-carried dependency. This is a scalar
workload. All results and repetition counts matched. Values are
median ± MAD per batch over 21 samples. The first four rows use
nanoseconds and the long batches use microseconds.

| Batch | Unit | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---|---:|---:|---:|---:|
| Setup and shutdown | ns | 439±4.9 | 55.3±0.25 | 387±4.8 | 68.9±1.3 |
| Mixed 8 | ns | 128±0.64 | 317±6.7 | 128±0.63 | 282±15 |
| With reset 8 | ns | 85.7±0.45 | 178±3 | 84.4±0.65 | 145±2.9 |
| Deep 8 | ns | 183±0.46 | 484±5.3 | 193±1.5 | 379±5.9 |
| Mixed 65,539 | µs | 1,014±0.59 | 2,168±3.4 | 1,061±8.8 | 1,953±4.9 |
| With reset 65,539 | µs | 880±1 | 1,826±5.1 | 935±4.1 | 1,634±7.5 |
| Deep 65,539 | µs | 1,492±1.2 | 3,721±29 | 1,572±13 | 2,937±19 |

Kiln pays more at setup for dynamic rule tables. It spends less
time dispatching these prepared workloads. Boost uses typed events,
a dynamic cast to recover their common payload and constructor-based
entry. These costs depend on the chosen chart and payload access.
The [earlier measurements](review-wave39.md) use a different chart
and include setup in each batch.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.67 | 329560 | 64458 | 12032 |
| AMD Boost | 1.25 | 295428 | 64981 | 12032 |
| Intel Mojo | 5.00 | 339700 | 65333 | 19412 |
| Intel Boost | 2.67 | 358544 | 77683 | 13720 |

On both hosts the reduced workload made 199 aligned allocation
requests, still 199 after doubling prepared dispatches and 218
when doubling setup alone. This is consistent with reusing the
path buffer. Raw data is in `profiling/F284/{amd,intel}/trial1`.
