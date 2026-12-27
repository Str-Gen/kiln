# F117–F120 · Event delivery

[API](../event-signal.md) · [Boost setup](../references.md#boostsignals2) · [Driver](../../benchmarks/event_signal.mojo)

## Delivery and mutation

The standard library supplies `ArcPointer`, `List`, `Optional`
and typed function values. An emission retains the sorted list
through one shared pointer. A connection added while that list is
shared copies the records first. The records share their status
objects across versions. A callback can therefore disable a
pending connection without invalidating the traversal. Destroying
the owner closes its shared live counter. Handles have no reference
back to the callback list. The code uses single-threaded mutation
even though the pointer's reference counts are atomic.

The independent model inserts into separate lists per group and
compares the flattened result. A second model tracks 27 independent
blocking votes for nine connections over 1,024 changes. Further
tests cover self-removal, guard moves, errors on both sides of
the result consumer, changing the owner during delivery, nested
registration, a move-only result and early termination. Seven
compile probes rejected an aliased state and event, captured
callback, incorrect event, incorrect consumer and copies of
the two guards and the signal.

All 32,769 external rows agreed on delivered values, order,
return value, live count and effective blocked state. The first
comparison exposed a difference in the meaning of `blocked`.
Boost can still have a disconnected record whose blocker is
absent. For delivery eligibility use `!connected() || blocked()`
in Boost. Kiln's `blocked()` includes a disconnected link.
Expired connection identity, threads, captured slot storage and
automatic tracking of third-party lifetimes are outside the match.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU, use Mojo 1.3.0
(`421b1046`) and g++ 13.3 C++20 with `-O3 -march=x86-64-v3
-ffp-contract=off -DNDEBUG`. Use the Boost dummy mutex.
Three processes, each with two warmups and seven timed samples
at 7, 257 and 1,027 callbacks. All 945 checksums agreed across
two Mojo builds and the C++ driver. Median ± median absolute
deviation in ns for the 1,027-callback case.

| Operation | Kiln | Boost |
|---|---:|---:|
| Deliver all callbacks | 962 ± 1 | 6,324 ± 13 |
| Block even positions before timing | 719 ± 5 | 4,583 ± 25 |
| Stop at the third result | 13 ± 0 | 31 ± 1 |
| Register seven interleaved groups, disconnect half, emit and destroy | 59,672 ± 128 | 120,848 ± 93 |
| Direct integer loop with observable accumulator | 208 ± 1 | 198 ± 1 |

Every callback adds three to one integer. Kiln stores a thin
function pointer. Boost's function wrapper and general slot
tracking do more work. The direct loop estimates the cost of the
underlying work. Order, mutation, errors and early termination
preclude independent SIMD lanes for a general callback sequence.

## Integration

Eight focused tasks and eight separate package clients each
took 3.9 seconds on four and five workers respectively.
The original signal-processing example and tests also passed
alongside the new ones. Formatting left 1,401 files unchanged.
The package measured 5,240,299 bytes with the same lock.

All 830 tasks passed in 312.1 seconds with seven workers. The
416 test runners reported 1,977 passing cases and three successful
standalone runners. All 414 examples passed. Generic x86-64 passed
the 14 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Intel and Arm execution are pending.
Documentation checks followed 658 relative links.
