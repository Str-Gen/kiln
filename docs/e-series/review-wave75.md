# E297–E300 · Integer text

[Contracts and proofs](../integer-text.md#e297--signed-128-bit-strings) · [Boost.Charconv panels](../references.md#boostcharconv-128-bit-integers) · [Driver](../../benchmarks/wide_integer_text.mojo)

## Evidence

All 71,750 signed and 71,750 unsigned spellings agreed at
four native widths. For 71,750 inputs, exact-fit output and
short-buffer status agreed too. Kiln additionally guarantees
no writes on error. Tests sweep capacities, alignments, powers
of every base, signs, letter case and both word boundaries.
The standard library covers binary, octal, decimal and hex
formatting. The independent parse model uses BigInt.

All 72,800 parses agreed with that model and with the GNU C++17
build. The strict C++17 build of the same Boost headers accepted
605 out-of-range signed nondecimal inputs. The [reference
notes](../references.md#boostcharconv-128-bit-integers) record
the compiler branch, a reproducer and the comparison boundary.

At `9d77d5c` AMD passed the locked suite of 3,388 reported
cases, three standalone runners and 766 examples. Both hosts
passed 16 cases and four examples for wide integers from source
and package. The narrow API regression tests also passed.
On AMD all eight clients passed AddressSanitizer and generic
x86-64 runs, and compiled to AArch64 Linux objects. Arm
execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction),
substituting `benchmarks/wide_integer_text.mojo` and
`-std=gnu++17` for the external driver. Pin one optimized
process at a time to CPU 3. Run three pairs of processes,
reversing the order in pair two. Use two warmups and seven
timed batches per process with four full passes per batch.
All 7,140 checksums agreed by workload, base, iteration and
sample. Tables give the median and median absolute deviation
across 21 batches, normalized to **ns per value**.

For each type and base start at 20261230 and use the [same
two-word recurrence](../references.md#boostcharconv-128-bit-integers)
without overrides. Prepare 1,025 values per group before
timing. S uses signed two's complement and U uses unsigned
interpretation. Numbers in row labels denote the runtime base.
Use lowercase with no prefix.

- Write into 129 bytes starting at offset one. For owned output
  time construction and disposal of a string, using `to_chars`
  then `std::string` in the external driver. Keep each result
  alive and accumulate its length plus first and three times
  last byte.
- Parse the digits between a skipped `@` and a trailing `?`.
  Include the minus when present. Zeros inserts 37 zeros after
  any sign. Overflow appends 97 zeros before the delimiter.
  Sum consumed lengths plus both unsigned word halves on success,
  retaining the low 32 bits of the sum. Require success or range
  failure. Input generation and spelling are outside parse timing.

## Results

| AMD | Width 1 | Width 8 | Width 16 | Width 32 | Boost |
|---|---:|---:|---:|---:|---:|
| S write 2 | 58.96 ± 0.06 | 16.75 ± 0.04 | 12.57 ± 0.04 | 10.75 ± 0.03 | 77.56 ± 0.04 |
| S write 7 | 105.59 ± 0.17 | 106.44 ± 0.17 | 106.46 ± 0.15 | 106.97 ± 0.17 | 158.05 ± 0.17 |
| S write 10 | 35.69 ± 0.04 | 15.81 ± 0.10 | 16.75 ± 0.03 | 15.62 ± 0.02 | 69.75 ± 0.25 |
| S write 16 | 20.21 ± 0.01 | 8.72 ± 0.01 | 7.49 ± 0.04 | 9.54 ± 0.03 | 22.63 ± 0.04 |
| S write 36 | 51.71 ± 0.09 | 52.26 ± 0.14 | 52.44 ± 0.21 | 52.48 ± 0.20 | 86.92 ± 0.09 |
| S owned 2 | 106.87 ± 3.51 | 58.38 ± 0.23 | 54.53 ± 0.33 | 53.95 ± 0.32 | 85.37 ± 0.29 |
| S owned 7 | 142.78 ± 0.57 | 145.07 ± 0.31 | 144.81 ± 0.44 | 144.99 ± 0.38 | 163.62 ± 0.99 |
| S owned 10 | 66.54 ± 0.23 | 48.13 ± 0.07 | 48.58 ± 0.09 | 48.33 ± 0.09 | 70.77 ± 0.34 |
| S owned 16 | 46.49 ± 0.08 | 37.67 ± 0.13 | 37.67 ± 0.15 | 38.11 ± 0.10 | 35.75 ± 0.11 |
| S owned 36 | 84.33 ± 0.10 | 85.41 ± 0.17 | 86.34 ± 0.14 | 86.18 ± 0.14 | 92.87 ± 0.19 |
| S parse 2 | 130.16 ± 0.16 | 36.97 ± 0.04 | 43.32 ± 0.04 | 54.49 ± 0.03 | 145.96 ± 0.26 |
| S parse 7 | 49.93 ± 0.04 | 18.99 ± 0.01 | 22.11 ± 0.03 | 25.38 ± 0.02 | 52.13 ± 0.03 |
| S parse 10 | 43.06 ± 0.02 | 18.28 ± 0.02 | 20.58 ± 0.03 | 19.33 ± 0.18 | 44.48 ± 0.02 |
| S parse 16 | 34.79 ± 0.02 | 13.81 ± 0.02 | 13.22 ± 0.01 | 15.93 ± 0.02 | 36.06 ± 0.02 |
| S parse 36 | 27.86 ± 0.02 | 11.61 ± 0.01 | 11.65 ± 0.02 | 12.02 ± 0.05 | 29.05 ± 0.05 |
| S zeros 10 | 79.63 ± 0.06 | 23.80 ± 0.02 | 28.20 ± 0.04 | 34.04 ± 0.04 | 90.59 ± 0.11 |
| S overflow 10 | 142.30 ± 0.08 | 37.13 ± 0.01 | 43.38 ± 0.08 | 58.04 ± 0.11 | 113.16 ± 0.15 |
| U write 2 | 58.46 ± 0.07 | 14.92 ± 0.01 | 10.69 ± 0.08 | 9.63 ± 0.12 | 75.47 ± 0.04 |
| U write 7 | 104.05 ± 0.18 | 105.04 ± 0.14 | 104.30 ± 0.13 | 104.81 ± 0.11 | 158.88 ± 0.11 |
| U write 10 | 37.16 ± 0.03 | 17.56 ± 0.06 | 18.56 ± 0.02 | 17.72 ± 0.05 | 57.74 ± 0.11 |
| U write 16 | 18.22 ± 0.01 | 7.88 ± 0.01 | 7.57 ± 0.05 | 8.02 ± 0.01 | 20.07 ± 0.02 |
| U write 36 | 49.60 ± 0.06 | 50.23 ± 0.06 | 50.13 ± 0.10 | 50.00 ± 0.12 | 85.74 ± 0.06 |
| U owned 2 | 93.06 ± 0.28 | 51.13 ± 0.25 | 47.24 ± 0.11 | 46.03 ± 0.11 | 82.06 ± 0.23 |
| U owned 7 | 138.43 ± 0.40 | 140.21 ± 0.33 | 140.97 ± 1.64 | 139.29 ± 0.46 | 168.66 ± 1.15 |
| U owned 10 | 67.86 ± 0.14 | 48.77 ± 0.16 | 49.88 ± 0.10 | 48.99 ± 0.12 | 63.84 ± 0.67 |
| U owned 16 | 44.56 ± 0.12 | 35.42 ± 0.31 | 35.47 ± 0.27 | 35.52 ± 0.22 | 25.82 ± 0.07 |
| U owned 36 | 81.06 ± 0.23 | 81.75 ± 0.21 | 81.88 ± 0.24 | 82.32 ± 0.16 | 91.12 ± 0.16 |
| U parse 2 | 124.06 ± 0.12 | 27.84 ± 0.03 | 35.02 ± 0.08 | 32.41 ± 0.06 | 143.45 ± 0.19 |
| U parse 7 | 44.44 ± 0.03 | 15.92 ± 0.01 | 17.97 ± 0.03 | 17.44 ± 0.02 | 48.87 ± 0.22 |
| U parse 10 | 37.73 ± 0.03 | 14.71 ± 0.02 | 16.80 ± 0.03 | 15.25 ± 0.01 | 39.83 ± 0.14 |
| U parse 16 | 30.37 ± 0.01 | 9.50 ± 0.01 | 10.27 ± 0.02 | 9.84 ± 0.02 | 31.37 ± 0.20 |
| U parse 36 | 23.54 ± 0.03 | 8.12 ± 0.01 | 8.91 ± 0.02 | 8.28 ± 0.01 | 23.85 ± 0.25 |
| U zeros 10 | 73.33 ± 0.02 | 19.83 ± 0.02 | 23.31 ± 0.02 | 20.48 ± 0.19 | 83.57 ± 0.10 |
| U overflow 10 | 133.67 ± 0.11 | 28.97 ± 0.02 | 36.87 ± 0.10 | 34.74 ± 0.20 | 112.12 ± 0.56 |

| Intel | Width 1 | Width 8 | Width 16 | Width 32 | Boost |
|---|---:|---:|---:|---:|---:|
| S write 2 | 132.28 ± 37.80 | 75.57 ± 20.82 | 63.83 ± 17.74 | 37.55 ± 11.75 | 115.53 ± 2.36 |
| S write 7 | 122.97 ± 0.25 | 123.50 ± 0.12 | 123.63 ± 0.25 | 123.61 ± 0.30 | 197.33 ± 0.63 |
| S write 10 | 92.67 ± 0.15 | 38.93 ± 0.21 | 40.92 ± 0.30 | 39.04 ± 0.28 | 47.07 ± 0.30 |
| S write 16 | 43.04 ± 0.22 | 25.47 ± 0.12 | 24.06 ± 0.19 | 26.31 ± 0.04 | 21.91 ± 0.10 |
| S write 36 | 138.56 ± 0.63 | 139.24 ± 0.28 | 140.36 ± 0.43 | 139.94 ± 0.36 | 111.96 ± 0.37 |
| S owned 2 | 393.72 ± 105.96 | 355.66 ± 99.64 | 344.05 ± 56.87 | 154.31 ± 0.27 | 120.53 ± 1.09 |
| S owned 7 | 220.14 ± 0.45 | 220.55 ± 0.29 | 220.08 ± 0.37 | 220.59 ± 0.42 | 202.98 ± 0.32 |
| S owned 10 | 228.07 ± 1.42 | 166.55 ± 1.37 | 168.13 ± 0.89 | 165.69 ± 2.16 | 52.79 ± 0.22 |
| S owned 16 | 109.11 ± 0.61 | 111.54 ± 0.48 | 110.70 ± 0.74 | 111.81 ± 0.48 | 29.90 ± 0.31 |
| S owned 36 | 466.33 ± 1.10 | 459.49 ± 6.41 | 459.79 ± 1.70 | 447.03 ± 13.15 | 117.81 ± 0.30 |
| S parse 2 | 156.18 ± 0.10 | 47.62 ± 0.17 | 53.46 ± 0.07 | 48.29 ± 0.17 | 157.13 ± 3.02 |
| S parse 7 | 61.38 ± 0.26 | 23.08 ± 0.21 | 26.69 ± 0.13 | 26.57 ± 0.08 | 92.51 ± 34.05 |
| S parse 10 | 112.55 ± 0.42 | 48.10 ± 0.13 | 55.53 ± 0.20 | 51.38 ± 0.31 | 47.21 ± 0.48 |
| S parse 16 | 92.05 ± 8.53 | 30.76 ± 0.09 | 32.81 ± 0.11 | 30.86 ± 0.37 | 58.55 ± 21.76 |
| S parse 36 | 73.72 ± 0.46 | 25.10 ± 0.14 | 27.76 ± 0.15 | 25.71 ± 0.13 | 28.65 ± 0.10 |
| S zeros 10 | 214.19 ± 2.06 | 66.46 ± 0.27 | 72.18 ± 0.15 | 66.82 ± 1.33 | 92.88 ± 0.22 |
| S overflow 10 | 369.80 ± 4.36 | 106.02 ± 0.23 | 117.17 ± 0.19 | 98.93 ± 1.64 | 111.41 ± 0.23 |
| U write 2 | 56.49 ± 0.08 | 33.25 ± 0.02 | 28.01 ± 0.05 | 26.00 ± 0.11 | 113.28 ± 1.44 |
| U write 7 | 123.29 ± 0.31 | 122.19 ± 0.13 | 271.75 ± 0.78 | 271.44 ± 0.57 | 194.67 ± 0.63 |
| U write 10 | 98.49 ± 0.30 | 42.07 ± 0.21 | 44.87 ± 0.32 | 42.64 ± 0.49 | 45.38 ± 0.07 |
| U write 16 | 39.16 ± 0.06 | 24.00 ± 0.18 | 23.65 ± 0.05 | 25.46 ± 0.04 | 20.22 ± 0.04 |
| U write 36 | 139.48 ± 0.20 | 138.64 ± 0.34 | 139.91 ± 0.21 | 139.61 ± 0.29 | 109.39 ± 0.28 |
| U owned 2 | 139.15 ± 0.82 | 129.17 ± 0.42 | 122.65 ± 1.29 | 121.38 ± 0.45 | 120.87 ± 1.30 |
| U owned 7 | 218.51 ± 0.39 | 483.21 ± 1.06 | 484.89 ± 1.39 | 482.19 ± 1.52 | 198.69 ± 0.33 |
| U owned 10 | 230.52 ± 1.76 | 169.86 ± 4.74 | 170.75 ± 0.66 | 168.85 ± 1.09 | 49.93 ± 0.11 |
| U owned 16 | 101.09 ± 1.51 | 101.37 ± 0.85 | 99.81 ± 0.47 | 102.50 ± 0.76 | 32.07 ± 0.21 |
| U owned 36 | 438.20 ± 1.09 | 440.05 ± 12.87 | 441.27 ± 11.82 | 451.60 ± 1.52 | 112.91 ± 0.34 |
| U parse 2 | 166.56 ± 0.07 | 39.14 ± 0.13 | 42.03 ± 0.17 | 37.47 ± 0.12 | 154.66 ± 0.16 |
| U parse 7 | 135.77 ± 2.74 | 44.42 ± 0.52 | 46.99 ± 0.16 | 46.95 ± 0.50 | 57.47 ± 2.95 |
| U parse 10 | 112.05 ± 6.24 | 41.98 ± 0.27 | 44.64 ± 0.13 | 41.57 ± 0.49 | 49.57 ± 4.10 |
| U parse 16 | 90.14 ± 0.17 | 22.03 ± 0.07 | 24.47 ± 0.11 | 22.19 ± 0.31 | 38.47 ± 0.39 |
| U parse 36 | 68.55 ± 0.75 | 19.71 ± 0.25 | 21.90 ± 0.07 | 20.69 ± 0.05 | 28.21 ± 0.11 |
| U zeros 10 | 216.58 ± 7.29 | 59.14 ± 0.20 | 61.78 ± 0.13 | 56.93 ± 0.59 | 95.10 ± 5.54 |
| U overflow 10 | 379.38 ± 14.87 | 88.35 ± 0.15 | 95.35 ± 0.33 | 80.48 ± 0.25 | 108.67 ± 0.33 |

At width 16 the signed hexadecimal write took 7.49 ± 0.04 ns
on AMD and 24.06 ± 0.19 on Intel. The same driver at `ea318fa`
took 21.38 ± 0.10 and 48.01 ± 0.09 respectively. Splitting
at a 64-bit boundary eliminates wide division in bases 2,
4 and 16 and lets a short final group use eight lanes. There
was little change to signed base-seven output across widths.
The eight-lane parser was effective for long binary inputs
and decimal overflow on both CPUs. Owned conversion includes
allocation costs and Boost was faster on several such workloads.

Intel's frequency varied. For example, width-16 signed hex
writes ranged from 10.79 to 25.05 ns in the first optimized
run despite a small median absolute deviation. In a separate
repetition of both programs with CPU 3 frequency sampled every
25 ms, reported clocks ranged from 1.4 to 5.1 GHz. The same
write took 21.55 ± 0.04 ns before and 10.87 ± 0.05 after.
Optimized width-eight signed decimal parsing took 21.69 ± 0.02 ns
on the repeat and 48.10 ± 0.13 in the first run. Treat small
cross-program differences on that host as inconclusive.

## Memory and builds

Count `KGEN_CompilerRT_AlignedAlloc` calls under GDB outside
timing in uninlined wrappers for the minimum signed word.
On both hosts width-16 owned strings made one request each
for 144, 56, 48, 48 and 40 bytes in bases 2, 7, 10, 16 and 36.
Observed no such calls for bounded output, parsing, short
buffers or range errors. Intel heaptrack saw 414,143 allocations
across the external program including setup. Native driver text
before the split optimization was 117,687 bytes on AMD and
117,174 on Intel. Below are single builds including all widths
and the peak memory of the timed processes.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.07 | 426004 | 122556 | 11776 |
| AMD Boost | 0.91 | 167828 | 64637 | 11776 |
| Intel Kiln | 3.40 | 442280 | 122407 | 19472 |
| Intel Boost | 1.85 | 212692 | 60971 | 13564 |
