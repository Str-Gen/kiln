# F009–F012 · Searching and splitting

The [split and escaped-list APIs](../byte-splitting.md) keep positions
and decoding separate. [Search and replacement](../byte-search.md) share
compiled patterns and a mask cursor for short needles. All four use the
same lane-to-bit convention. The scalar implementations remain the default.

## Correctness

The [Boost procedure](../references.md#searching-and-splitting-panels)
defines the exact input order, headers and output format. All 163,992
rows matched byte for byte on Intel. The two escaped-list layouts and
two replacement overloads agree on their complete panels.

| Operation | Rows | SHA-256 |
|---|---:|---|
| Split | 18,304 | `fd030190f75caa7a9a158602b560c2dee5e4d42b70dfb22908d423f835c58782` |
| Escaped list | 78,432 | `0fbbb8d8140ecf0c528e4c879d78629315d35765134ccdff2745ed50450c76fd` |
| Replacement | 50,442 | `8aa03bfde4edfdde8f0eb9a73a6e0b8796283b2427d3195976733d6a4bd793c6` |
| Boyer–Moore | 16,814 | `c81c9b0f58f6888a189ebda2ce7935432d15c75ef31af729e7e2e74e79b9df01` |

The [tests](../../tests) compare `StringSpan` operations on their shared
domain. Additional checks include a custom delimiter predicate, mixed
runs across vector boundaries, all 256 byte values, offsets for errors
and overlaps, an instrumented fallback to KMP, offsets on UTF-8 data and
the representable size boundary without a large allocation. Seven
negative compilations check four unsupported widths, a non-predicate,
mutation through a packed field view and returning a view whose owner
is local.

## Measurement method

Use an Intel Core Ultra 7 255H with AVX2, logical P core 3, powersave
governor. Pin with `taskset -c 3`. Build Mojo 1.3.0 (421b1046) with
`-O3 --fp-mode contract=off -I build` and host defaults. Build the
separate C++ drivers with G++ 16.2.1 using `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Use a preliminary warm run, then three rotations of the current native,
Boost and earlier native executables. In each process discard two samples
and retain seven. Report median ns per operation and median absolute
deviation over the 21 retained samples. Check consumed results against
independently generated values. Machine-specific files are in
`profiling/F009/intel/` through `profiling/F012/intel/`.

Use deterministic buffers of n = 7, 31, 97, 1,025 and 65,539 bytes,
starting one byte into storage. Generation and preparation precede
timing except where construction is explicitly included. Each sample
uses max(3, floor(65536/n)) repetitions unless stated otherwise. The
drivers allocate, consume and release owned outputs in each repetition.

- [Split](../../benchmarks/byte_split.mojo) uses twice the numerator.
  Fill with x and place commas nowhere, every 31 bytes starting at zero,
  at all indices except multiples of eight, or everywhere. Test with
  and without compression. Consume count, first end and last start.
  Boost collects iterator ranges.
- [Escaped lists](../../benchmarks/escaped_list.mojo) use x alone,
  commas every 31 bytes, complete copies of `"x,y",a\,b\nc\\,` followed
  by x padding, or commas every two bytes. Count fields and add length
  and both endpoints of each nonempty field. Compare separate lists
  with Boost's vector of strings. Packed storage has the same decoded
  bytes and a different ownership contract.
- [Replacement](../../benchmarks/byte_replace.mojo) substitutes an
  exclamation mark for each comma every seven bytes, replaces `aba` by
  `ababa` in repetitions of `ababa.`, shrinks the 17 bytes 1 through 17
  starting at 3 and every 127 positions to [1,254], or deletes groups
  of 65 x bytes. Use x elsewhere. Consume size and both endpoints when
  present. Compare one-shot calls with Boost and measure reuse of a
  compiled pattern separately.
- [Boyer–Moore](../../benchmarks/boyer_moore.mojo) times construction
  on lengths m = 1, 7, 32, 129 and 513 with byte j equal to
  1 + (53j modulo 241). Both sides copy the pattern and construct the
  plan. Consume length and use max(64, floor(65536/max(m,16))) repetitions.
  For steady-state lookup, fill the input with `a` and test a final
  `x`, an absent `aaaaaab`, or a pattern of 129 copies of `a`. Also fill
  the input with 255 and insert a 32-byte pattern from the construction
  generator at the end if it fits. Include KMP as a native
  baseline. Consume the first index plus one or zero, or the overlapping
  match count plus first and last offsets. For the 129-byte first hit
  at zero use 2,048 repetitions. Boost restarts its search for overlaps.

## Intel observations

All 38,115 retained checksums passed, including repeated runs of the
earlier variants. Values are median ± MAD in ns per operation. Dashes
indicate a comparison or width that was inapplicable. The tables
show byte width 32 alongside the scalar path for the same process.
Clock frequency varied across processes. Interpret cross-process
differences as observations on these runs.

### Fields

| Case | Bytes | Width 1 | Width 32 | Boost |
|---|---:|---:|---:|---:|
| Split, no comma | 7 | 15.32 ± 0.20 | 15.11 ± 0.18 | 27.97 ± 0.40 |
| Split, no comma | 65,539 | 42,964 ± 30 | 1,783 ± 13 | 1,348 ± 43 |
| Split every 31 | 65,539 | 43,714 ± 45 | 5,965 ± 34 | 35,841 ± 116 |
| Split, all commas | 65,539 | 137,523 ± 6,860 | 138,806 ± 755 | 1,639,306 ± 8,429 |
| Compress, seven of eight | 65,539 | 90,492 ± 245 | 26,373 ± 402 | 83,782 ± 168 |
| Compress, all commas | 65,539 | 85,814 ± 33 | 5,881 ± 57 | 1,552 ± 243 |
| Decode, plain | 7 | 62.72 ± 2.01 | 62.74 ± 1.50 | 131 ± 1 |
| Decode, plain | 65,539 | 31,560 ± 41 | 4,615 ± 58 | 331,859 ± 1,670 |
| Decode, every 31 | 65,539 | 133,529 ± 1,192 | 102,254 ± 1,843 | 453,314 ± 2,738 |
| Decode, quoted | 65,539 | 679,306 ± 18,829 | 682,238 ± 12,870 | 807,955 ± 8,620 |
| Decode, every two | 65,539 | 1,498,444 ± 18,965 | 1,537,746 ± 46,061 | 2,352,182 ± 17,505 |
| Packed, every 31 | 65,539 | 81,651 ± 155 | 48,118 ± 344 | — |
| Packed, quoted | 65,539 | 161,013 ± 777 | 109,297 ± 412 | — |
| Packed, every two | 65,539 | 242,121 ± 1,930 | 179,650 ± 444 | — |

Grouping separators reduced scan time on the sparse cases. With
uncompressed all-comma input the result has n + 1 ranges to write,
and the scalar path was competitive. Packed decoding reduced time on
the quoted and dense cases. It trades independent field ownership for
one reserved byte buffer and one offset per field. Marker visits
remain ordered. Inlining them and appending single-byte literals
avoids a general copy operation for short runs.

### Replacement and lookup

| Case | Bytes | Width 1 | Width 32 | KMP | Boost |
|---|---:|---:|---:|---:|---:|
| Grow, one shot | 7 | 260 ± 2 | 251 ± 1 | — | 32.46 ± 0.20 |
| Grow, reuse | 7 | 58.89 ± 0.27 | 48.62 ± 0.44 | — | — |
| Single byte | 65,539 | 28,690 ± 381 | 3,302 ± 12 | — | 260,001 ± 999 |
| Grow, one shot | 65,539 | 275,197 ± 1,202 | 167,814 ± 938 | — | 331,648 ± 2,626 |
| Shrink, one shot | 65,539 | 66,637 ± 205 | 65,249 ± 106 | — | 108,017 ± 312 |
| Delete, reuse | 65,539 | 207,444 ± 2,574 | 24,899 ± 57 | — | — |
| Prepare pattern | 7 | 94.50 ± 0.99 | — | — | 38.31 ± 0.18 |
| Prepare pattern | 129 | 502 ± 3 | — | — | 168 ± 1 |
| First, one byte | 7 | 1.971 ± 0.004 | 2.953 ± 0.024 | 2.559 ± 0.196 | 8.677 ± 0.001 |
| First, one byte | 65,539 | 13,049 ± 125 | 1,552 ± 64 | 21,701 ± 218 | 32,238 ± 20 |
| First, seven-byte miss | 65,539 | 183,061 ± 3,599 | 1,607 ± 32 | 68,126 ± 3,617 | 32,218 ± 3 |
| First, final 32 bytes | 65,539 | 5,739 ± 33 | 5,546 ± 43 | 24,351 ± 1,433 | 4,085 ± 7 |
| All, periodic 129 bytes | 65,539 | 69,382 ± 2,904 | 59,225 ± 1,260 | 60,246 ± 273 | 1,958,281 ± 8,351 |

A short one-shot replacement pays for pattern construction when the
substitution is longer than one byte. Reuse helps on tiny inputs.
For short needles, scanning possible starts in parallel avoids a
series of one-position skips. On longer final matches the last-byte
test often skips an entire window without a vector comparison.
Collecting all overlapping 129-byte matches eventually switches to KMP.
Boost's restarted searches use a different traversal and revisit text.
The construction measurement includes Kiln's fallback table.

## Integration

All 26 new tests passed on the host and on generic Linux x86-64.
The four examples produced the same output through source imports and
the separately built package. The four test runners, examples and
benchmark drivers compiled to generic AArch64 Linux objects. All
drivers also compiled for Cortex-A78. AMD and native ARM runs are
still open.

A clean Intel snapshot left 1,013 files unchanged during formatting
and built a 4,043,903-byte package. All 308 test tasks and 306 example
tasks passed. The 305 suite summaries cover 1,532 cases with no
failures or skips. Three assertion-only tasks also completed. The
existing unused loop variable warning in the linked-deque test remains.
The new runners produced no warnings.
