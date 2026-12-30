# F241–F244 · Incremental LF filters

[Contracts](../line-filters.md) · [Boost fixtures](../references.md#boostiostreams-line-filters) · [Verification](verification.md)

## Partial input, short writes and final records

The native tests split input at every byte and exercise short or
empty sinks. They check that each predicate and rewrite runs once
in input order, including a final unterminated record. They also
track offsets, ownership of policy state and the lifetime of a
borrowed line. Boost.Iostreams agreed on 36,409 cases each for
splitting and selection, 72,818 each for rewriting and flushing,
and 41,870 additional cases for the CopyLine specialization.

At `575eca8` AMD passed 1,467 unique exports, 740 runners (3,169
tests), 738 examples, ten package and export checks, 53 portability
jobs and 276 optimized drivers. Intel passed the four focused pairs,
build and packaged examples. At `a9240bf` AMD passed 18 package
and export checks and 79 portability jobs for F241–F248. Both
hosts passed the revised filter tests and example. See
`profiling/blue0/dec29/{w61,w61opt}/`.

## When staging is avoidable

For CopyLine with preserved endings, a fresh line boundary and
enough space for the entire input, the predicate can inspect a
temporary input view. Copy each accepted record straight into the
destination. Buffer only an unfinished suffix. Arbitrary rewrites
and short sinks still use the staging buffer.

The [driver](../../benchmarks/line_filters.mojo) uses the
[timing procedure](../references.md#line-filter-timing-procedure).
Compare both revisions in four alternating rounds, discarding the
first round and keeping 21 samples per cell. All checksums agreed.
Times are median ± MAD microseconds per 1,048,583 bytes. The lines
are 13 or 4,093 bytes, including LF, with a possibly shorter last line.

| Line and operation | AMD scalar / 64 / Boost | Intel scalar / 64 / Boost |
|---|---:|---:|
| 13, split | 553±0.3 / 439±3.7 / 301±1.6 | 1,330±56 / 1,250±78 / 822±4.1 |
| 13, filter once | 338±0.16 / 326±2 / 514±4.4 | 982±2.2 / 1,020±1.9 / 1,280±12 |
| 13, filter in 127-byte chunks | 983±4.7 / 1,020±3.5 / 747±5.2 | 2,120±96 / 2,170±30 / 1,570±15 |
| 4,093, split | 222±0.2 / 17.2±0.11 / 16.8±0.26 | 694±0.69 / 43.7±0.44 / 33.4±0.093 |
| 4,093, filter once | 218±0.21 / 14.9±0.16 / 35.5±0.43 | 686±0.57 / 37.6±0.1 / 58±0.4 |
| 4,093, filter in 127-byte chunks | 395±0.29 / 202±0.79 / 57±0.86 | 1,030±8 / 466±4.5 / 107±0.65 |

On the long lines the width 64 whole-input filter fell from 25.8
to 14.9 µs on AMD and 69.6 to 37.6 µs on Intel. The new medians
correspond to 70 and 28 GB/s respectively on these reused buffers.
The same call on seven input bytes with 13-byte lines took
13.1±0.14 and 21.2±8 ns. On the full short-line data set, pinned
splitlines took 2,020±5.9 and 6,200±29 µs and also materialized all
lines. These measurements do not support using a wide scan for
every workload. Short input chunks frequently start inside a line
and the fallback still incurs staging overhead.

### Sensitivity to the driver

For a separate check, recompile with only widths 1 and 64, the
largest size and just the four filter modes. Alternate seven rounds
and discard the first, leaving 42 samples each. Width 64 whole-input
long lines improved again, from 29.5 to 14.7 µs on AMD and 30.7 to
16.9 µs on Intel. Scalar results changed direction. For whole-input
long lines AMD moved from 231 to 218 µs in the full driver and 235
to 398 µs in isolation. Intel short-line scalar filtering moved
from 815 to 982 µs in the full driver and 874 to 442 µs in isolation.
Even chunked scalar short lines on Intel went from 1,020 to 2,120 µs
in the full driver and 1,015 to 998 µs in isolation. The discrepancy
limits claims about scalar performance.

| Host | Revised build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.51 / 0.84 | 124,805 / 30,848 | 18,944 / 12,032 |
| Intel | 6.88 / 1.99 | 124,114 / 37,106 | 25,892 / 13,716 |

Use one sample without warmup through 4,099 bytes for allocation
counts. One and two repetitions yielded 930 and 1,132 Mojo aligned
allocations originally and 582 and 640 after specialization, on
both hosts. Incremental calls fell from 202 to 58 across all these
sizes, widths and modes. Results are in
`profiling/F244/{amd,intel}/{trial1,trial2}/`, with subdirectories
`paired1` and `isolated`.
