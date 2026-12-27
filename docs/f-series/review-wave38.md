# F149–F152 · Scope and resource lifetimes

[API](../scope.md) · [Comparison](../references.md#boostscope-actions-and-resources) · [Driver](../../benchmarks/scope.mojo)

## Control flow

A guard owns its action and one armed flag. Completion clears
the flag before invoking a matching action. Normal and error
exits use the two Mojo context-manager methods. The generic
error method accepts the original type and returns false, so
the action cannot swallow or replace the error. Only the
unconditional guard also runs on last-use destruction. The
borrowed control changes the same flag as the guard. The move
constructor consumes the old guard without running its destructor.

A `UniqueResource` owns a policy and a standard optional. Only
valid resources enter the optional. Reset takes the current
element before calling the policy, then tests any replacement.
Release exchanges the optional for an empty one and returns the
old value to the caller. Keeping ordinary Mojo destruction
separate from the policy lets an invalid sentinel drop its own
fields without triggering external cleanup.

## Checks

Exercise every combination of three disarm bits, an inner error,
early return and an outer error. Check a failure caught in an
outer success context, an error rethrown, loop exits, moves,
reentry and typed propagation through nested failure actions.
Compare move-only destruction with `std.memory.OwnedPointer` on
the shared case. Track policy calls separately on reset, explicit
release, invalid sentinel, error and final destruction.

All 32,768 event traces matched Boost.Scope. Five negative builds
rejected copying either owner, a raising cleanup, a control
escaping its guard and a resource borrow across reset.
AddressSanitizer and leak detection passed all four groups.

## Measurements

Use the [wave 32 settings](review-wave32.md#measurements) on 7,
65, 257, 1,027 and 4,099 events. Restart the reference sequence
for each length and take the high 31 bits as v. Sum v on exit
or success unless odd. For failure sum v when its low four bits
are zero, raising and catching a local error at that point.
For resources discard ownership of the previous value if the
new value's low three bits are zero, then reset to v. Include
a final reset. All 840 checksums matched.

Median ± median absolute deviation in ns at 4,099 events follows.

| Operation | Kiln | Boost |
|---|---:|---:|
| Unconditional guard and disarm | 905 ± 3 | 754 ± 3 |
| Success and disarm | 915 ± 3 | 391 ± 0 |
| Failure with typed error or C++ throw | 915 ± 0 | 116,185 ± 1,349 |
| Resource reset and ownership release | 1,843 ± 3 | 1,325 ± 0 |

The exception measurements include the language's error mechanism.
A Mojo local typed error can become a branch and C++ unwinds a
throw. The three other workloads favored Boost. No explicit SIMD
grouping is appropriate for ordered callbacks with side effects.
Here the compiler can optimize a simple integer accumulation.
Executable text measured 25,798 bytes.

## Integration

Eight focused tasks took 2.3 seconds on four workers. Eight package
clients took 3.6 seconds on five. Formatting left 1,481 files
unchanged. The package measured 5,408,305 bytes. The lock stayed
unchanged. All 894 tasks passed in 333.1 seconds on seven workers.
The 448 runners covered 2,073 reported cases and three standalone
checks, alongside 446 examples. Generic x86-64 passed the 14
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 691 relative links.
