# E337–E340 · Noncentral samplers

[Contracts and derivations](../noncentral-samplers.md) · [Boost panels](../references.md#boostrandom-noncentral-samplers) · [Native driver](../../benchmarks/noncentral_sampling.mojo)

## Evidence

At `fb7cc1c` the full locked AMD wave passed formatting,
packaging, 3,590 cases, three standalone runners, 806
examples and eight new package clients. Intel passed
the four focused suites and examples across the
changes, plus all 17 new tests and four examples as
final package consumers. All eight clients passed on
AMD under AddressSanitizer and generic x86-64, and
compiled to AArch64 Linux objects. Arm execution is
unverified. A separate probe rejected width three.

Both Kiln and the Boost.Random paths passed all 480
empirical CDF comparisons to Boost.Math across 32
parameter sets with 131,072 draws each. The largest
absolute errors for Kiln and Boost were below 0.003181
and 0.003053 respectively. Statistical checks provide
evidence for the sampled inputs. The mixture identities,
central stream tests, shared component replays and
independent Student normal reconstruction also check
the sampling rules. Rejection draws remain ordered.
Only deterministic supplied pairs use SIMD.

## Reproduction

Use the [wave 59 configuration](review-wave59.md#reproduction),
the linked driver and the Boost.Random adapters above.
For each configuration run three process pairs pinned
to CPU 3 on idle machines, reversing order for the
middle pair. Discard two warmup batches and time seven
batches per process. Report median ns per iteration
± median absolute deviation.

* For setup vary the shift parameter as 2+(i mod 16)
  over 32,768 constructors per batch. Consume each
  policy and sum the residues.
* For draws reseed MT19937 with 20261230 per batch
  outside the clock. Fill an offset span of n = 7,
  257 or 4,099 elements, max(4,⌊32768/n⌋) times.
  Include a finite count and retain each result buffer.
  Check the two guard cells after timing. Use the
  parameters in the driver with the corresponding
  Boost compositions. No allocation of output or
  construction of engines or policies is timed.
* For supplied pairs use the driver's deterministic
  modular sequences with inputs starting at offset
  one. Time max(3,⌊65536/n⌋) transforms per batch,
  including allocation and disposal. Retain the list
  and checksum the middle and last values. Require
  all outputs to match width one before timing.
  There is no matching Boost.Random span transform.

The 2,520 measurements had consistent checksums for
comparable configurations. Independent engine algorithms
can consume different word counts, so the count check
validates finiteness. Law comparisons are separate.

## Measurements

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Chi-square setup | 5.06 ± 0.01 | 0.31 ± 0.00 | 10.32 ± 2.87 | 2.78 ± 0.05 |
| F setup | 15.85 ± 0.03 | 0.83 ± 0.00 | 20.25 ± 5.92 | 2.86 ± 0.23 |
| Beta setup | 5.11 ± 0.02 | 0.65 ± 0.00 | 4.66 ± 0.01 | 2.62 ± 0.01 |
| Student setup | 0.37 ± 0.00 | 0.56 ± 0.00 | 0.39 ± 0.00 | 2.66 ± 0.23 |
| Chi-square (0.75, 2), 4099 | 253699 ± 218 | 226705 ± 386 | 531117 ± 97226 | 480554 ± 1597 |
| Chi-square (5, 4), 4099 | 226290 ± 339 | 233142 ± 259 | 556008 ± 7431 | 503704 ± 792 |
| Chi-square (32, 100), 4099 | 320418 ± 336 | 230760 ± 345 | 670833 ± 5985 | 481268 ± 1397 |
| F (5, 16, 4), 4099 | 371391 ± 658 | 441531 ± 361 | 928248 ± 6509 | 938603 ± 3634 |
| Beta (2.5, 8, 4), 4099 | 364927 ± 578 | 440914 ± 435 | 931873 ± 3352 | 940439 ± 5426 |
| Student (5, −1.25), 4099 | 290481 ± 252 | 228426 ± 534 | 773227 ± 24851 | 497316 ± 4466 |

| Supplied pairs | AMD 1 | AMD 2 | AMD 4 | AMD 8 | Intel 1 | Intel 2 | Intel 4 | Intel 8 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 7 | 32.79 ± 0.14 | 30.76 ± 0.10 | 50.32 ± 0.17 | 101 ± 0 | 30.44 ± 0.84 | 29.98 ± 1.23 | 37.91 ± 0.32 | 62.21 ± 0.53 |
| 257 | 765 ± 2 | 413 ± 1 | 224 ± 1 | 135 ± 1 | 979 ± 266 | 534 ± 147 | 294 ± 82 | 343 ± 119 |
| 4099 | 11933 ± 19 | 6192 ± 16 | 3214 ± 7 | 1710 ± 8 | 24836 ± 427 | 12903 ± 37 | 6815 ± 57 | 6713 ± 20 |
| 65539 | 194013 ± 1329 | 100041 ± 524 | 51605 ± 174 | 27538 ± 107 | 408662 ± 2132 | 217179 ± 1008 | 117379 ± 1221 | 116543 ± 3083 |

Comparing `7e18e53` with `fb7cc1c` at 65,539 pairs,
validating full groups and storing them directly
reduced the AMD scalar median from 825,309 ns to
194,013 ns and width eight from 48,363 ns to 27,538 ns.
Intel scalar went from 1,120,070 ns to 408,662 ns.
Intel width eight went from 114,382 ns to 116,543 ns.
The largest change for scalar code comes from testing
the direct quotient path before calling the exceptional
case helper.

Intel samples were bimodal. Reversing process order
in a separate run and sampling CPU frequency every
25 ms gave per-process medians from 2.30 to 5.07 GHz.
That repeat measured 117,452 ns for the largest
width-eight transform. Treat Intel comparisons as
observations under changing frequency. On AMD the F
and beta compositions took longer in Boost, while
the Boost Student composition finished earlier.

## Space and build costs

Both hosts showed no aligned allocation for constructing
all four policies and drawing 4,099 of each, using
paired shares for beta. Each 4,099-pair transform
needed one allocation of 32,792 bytes, at both widths
one and eight. Intel heaptrack reported 20 allocations
for the full Boost driver including setup and buffers.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.88 | 409628 | 85140 | 13568 |
| AMD Boost | 0.81 | 157068 | 65217 | 11776 |
| Intel Kiln | 3.19 | 447276 | 86663 | 21536 |
| Intel Boost | 1.69 | 196668 | 68226 | 13564 |
