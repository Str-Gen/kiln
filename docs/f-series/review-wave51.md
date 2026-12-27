# F201–F204 · Timers and progress

[API](../elapsed-time.md) · [Panel](../references.md#boosttimer-wall-time-and-progress) · [Driver](../../benchmarks/elapsed_time.mojo)

## Invariants

The stored total counts completed intervals. A running timer adds
the difference between the query tick and the current start in a
signed 128-bit temporary. This holds even the largest difference
between two signed 64-bit readings plus the previous total. Check
the result before narrowing or committing a stop.

For p decimal places, divide by 10^(9−p) and compare twice the
remainder with that divisor. On equality increment only an odd
quotient. Split the rounded result into seconds and a zero-padded
fraction. Even `Int.max` needs no floating conversion. Pattern cuts
fall at ASCII percent signs and immediately after ASCII w, preserving
UTF-8 boundaries.

After c of n units the display has emitted ⌊50c/n⌋ scale marks.
Calculate the product in 128 bits. The completion marker is separate.
An advance checks the remaining count before adding the step.

## Comparison

All 784,720 fields agreed across 4,096 traces. Boost.Timer provided
the running and stopped flags, decimal strings and complete displays.
An independent sum checked synthetic durations. The Boost clock reads
real time, so elapsed values from live clocks were excluded. A decimal
model independently checked the rounding panel. Native tests cover
ties, overflow, repeated state changes and every prefix for totals
1 through 244.

Boost may print a first mark before reaching 2% and computes subsequent
thresholds with floating point. Kiln waits for the exact threshold.
For example, after one unit out of 100 only Boost has printed a mark.
Boost maps zero expected work to one. Kiln rejects it. A negative
compile check rejects an immutable writer and another rejects a
string clock reading.

## Timing

Median microseconds per batch of 4,096 operations on AMD Threadripper
PRO 9955WX, CPU 3. Three processes, two warmups and seven timed
samples per configuration. All 840 checksums were stable across five
lengths, both native builds and the overlapping Boost runs.

| Work | Boost | Kiln |
|---|---:|---:|
| Format two fields per string | 1141.79 | 185.10 |
| Complete one display by unit steps | 1.32 | 9.58 |
| Accumulate injected intervals | — | 5.32 |

Kiln formats only the wall field. Boost supports further substitutions.
The display case uses an in-memory string for Kiln and an output string
stream for Boost. Boost caches the next threshold. Kiln computes an
exact quotient at each positive step. The interval case measures state
updates and excludes clock access.
