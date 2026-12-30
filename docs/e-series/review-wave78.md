# E309–E312 · Sparse matrix transforms

[Contracts and proofs](../sparse-transforms.md) · [Boost.uBLAS comparisons](../references.md#boostublas-sparse-transforms) · [Driver](../../benchmarks/csr_transforms.mojo)

## Evidence

Diagonal extraction agreed on 105,658 records. The row and
column scaling panels covered 106,363 and 106,206 records,
respectively. Each includes 204 independently modeled empty
shapes because the initial zero-axis uBLAS adapter failed.
Transposed products agreed on 575,892 records. Repeat the
diagonal and product checks after specializing the searches
and column tiles. Native tests include ordered FMA, negative
strides, extreme offsets, underflow and rejected partial
products. Invalid widths and operand types fail to compile.

At `2650bdc` AMD passed 3,448 cases, three standalone runners,
778 examples and eight package consumers. Intel passed the
four source runners and examples across the component commits,
then all eight package clients on the optimized tree. Those
runners contain 17 cases. All clients passed AMD generic
x86-64 and AddressSanitizer runs. All eight compiled to
AArch64 Linux objects. Arm execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/csr_transforms.mojo` and the [pinned uBLAS
headers](../references.md#boostublas-sparse-transforms).
Pin each process to CPU 3. Run three pairs, C++ first only
in pair two. Use two warmups and seven timed batches per
process and configuration. Tables give median ± median
absolute deviation over 21 batches in **ns per operation**.
All 8,064 sample checksums agreed within matching groups.

For (n,d) = (257,7) and (2053,33) assemble square matrices
from n d sorted entries. In row i start at min(i,n−d) with
stride one (local), or use stride q = floor(n/d) and start
at i mod q (spread). For t from 0 to d−1 use value
(1+(5i+t) mod 11)/8. Dense weights are ((13i+7) mod 17−8)/4.
Sparse weights retain multiples of 19. Use the E312 formula
for B with 17 columns. Start the native dense inputs one
double into their backing lists.

Use max(1,floor(65536/(nd))) iterations per batch. For 17
columns divide that count by 17, rounding down with a floor
of one. Use max(1,floor(32768/n)) diagonal extractions.
Retain each result. Sum the following checks over iterations
k from zero. For a compressed result of size z, take z plus
the column or index and 64 times the value at position
997k mod z. For a flat dense result take 64 times its value
at 997k modulo the output length. All values and sums are
exact on this data.

Measure assembly, diagonal extraction and transpose separately.
The C++ adapter uses a pre-sized compressed matrix and
`push_back` on known canonical triples. Kiln accepts general
triples, including unsorted entries and duplicates. Use
`matrix_vector_slice` with compressed output and materialize
`trans(A)` as another compressed matrix.

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Build local 2053 | 275656 ± 4196 | 66922 ± 1193 | 279525 ± 2596 | 76536 ± 389 |
| Diagonal local 257 | 765 ± 11 | 547 ± 1 | 766 ± 18 | 617 ± 9 |
| Diagonal local 2053 | 4589 ± 57 | 3967 ± 34 | 5653 ± 29 | 5183 ± 139 |
| Diagonal spread 2053 | 6157 ± 22 | 6935 ± 27 | 6645 ± 18 | 7331 ± 96 |
| Transpose local 2053 | 55584 ± 530 | 3640386 ± 11367 | 103666 ± 2595 | 4893628 ± 18822 |
| Transpose spread 2053 | 78618 ± 1721 | 11411468 ± 97387 | 261993 ± 2800 | 12432533 ± 30116 |

For scaling, iterate uBLAS row proxies, index dense or
compressed weights, skip zero rows, check product finiteness
and append each nonzero to a compressed matrix. This compares
specialized scaling adapters on valid inputs. The general
diagonal products in the correctness checks have different
scratch and preparation costs. Kiln additionally validates
dense weights on every call.

| Scaling, n = 2053 | AMD w1 | AMD w4 | AMD w8 | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Rows local | 78288 ± 871 | 44357 ± 601 | 38368 ± 571 | 146922 ± 931 | 92321 ± 1555 | 78344 ± 1747 | 71567 ± 1913 | 184868 ± 690 |
| Cols local | 82465 ± 1001 | 52439 ± 360 | 62103 ± 1532 | 164859 ± 661 | 97757 ± 2030 | 109685 ± 1041 | 163359 ± 1345 | 199713 ± 3838 |
| Sparse rows local | 6490 ± 40 | 6409 ± 60 | 4277 ± 10 | 15544 ± 251 | 7608 ± 37 | 5343 ± 43 | 5590 ± 349 | 17641 ± 244 |
| Sparse cols local | 57456 ± 1953 | 57968 ± 2474 | 58769 ± 1863 | 296207 ± 2022 | 87700 ± 2719 | 87956 ± 1837 | 90424 ± 2094 | 294568 ± 1768 |
| Rows spread | 77267 ± 2273 | 42985 ± 311 | 37046 ± 331 | 146421 ± 701 | 94188 ± 1826 | 77475 ± 545 | 71301 ± 1373 | 182776 ± 888 |
| Cols spread | 84959 ± 2383 | 112069 ± 510 | 84578 ± 411 | 165661 ± 430 | 100444 ± 1146 | 112585 ± 1808 | 167072 ± 3523 | 220383 ± 11775 |
| Sparse rows spread | 6530 ± 30 | 6480 ± 40 | 4367 ± 41 | 15444 ± 201 | 7621 ± 40 | 5532 ± 219 | 5593 ± 536 | 17925 ± 835 |
| Sparse cols spread | 318161 ± 7061 | 329067 ± 1502 | 346152 ± 2445 | 271360 ± 681 | 274970 ± 849 | 323036 ± 5984 | 301696 ± 3453 | 361931 ± 11501 |

Use `axpy_prod(x,A,y,true)` for a single vector. For 17
columns iterate each stored entry in source order and add
its multiple of the corresponding row of B via uBLAS
`row(...).plus_assign(...)`. Time fresh output storage.
The cached column measures reuse of a previously materialized
transpose via scalar `csr_matvec` or width-four `csr_dense`.

| Product | AMD w1 | AMD w4 | AMD w8 | AMD cached | AMD Boost | Intel w1 | Intel w4 | Intel w8 | Intel cached | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Vector local 2053 | 33601 ± 100 | 14211 ± 201 | 14232 ± 361 | 32299 ± 39 | 21773 ± 50 | 37787 ± 193 | 17781 ± 101 | 16436 ± 118 | 35877 ± 47 | 27754 ± 1049 |
| Panel local 257 | 8322 ± 60 | 4667 ± 36 | 4487 ± 50 | 3946 ± 35 | 6150 ± 16 | 8901 ± 574 | 4986 ± 191 | 4564 ± 214 | 4496 ± 66 | 8040 ± 102 |
| Panel local 2053 | 182365 ± 1763 | 123947 ± 361 | 127042 ± 1973 | 101804 ± 431 | 225380 ± 1552 | 238528 ± 2189 | 131665 ± 2673 | 128089 ± 1716 | 121209 ± 537 | 240450 ± 3341 |
| Vector spread 2053 | 34452 ± 130 | 37226 ± 60 | 33281 ± 371 | 32700 ± 91 | 22534 ± 40 | 39339 ± 234 | 32011 ± 2344 | 27946 ± 419 | 36209 ± 84 | 31604 ± 498 |
| Panel spread 257 | 8382 ± 220 | 5518 ± 125 | 4802 ± 60 | 4456 ± 45 | 7241 ± 140 | 10082 ± 865 | 5460 ± 166 | 5088 ± 112 | 5234 ± 26 | 8202 ± 178 |
| Panel spread 2053 | 217538 ± 3105 | 154644 ± 1352 | 157418 ± 2082 | 122185 ± 1122 | 258491 ± 1592 | 323927 ± 3124 | 198633 ± 12018 | 193175 ± 7365 | 178845 ± 2116 | 295003 ± 2973 |

## Tradeoffs

Relative to `f548559`, verified stride hints reduced AMD
diagonal medians at n = 2053 from 12,154 to 4,589 ns local
and 11,618 to 6,157 ns spread. Exponential search and
`Span.binary_search_by` trials slowed the latter case.
Reusing tiles of B reduced AMD width-four product medians
from 199,872 to 123,947 ns local and 240,633 to 154,644 ns
spread. Intel also improved on both panels, though variation
in unchanged kernels limits comparisons between runs.

Consecutive columns help vectorized updates. Scattered
indices make dense column gathers expensive, especially at
width eight on Intel. The cached transpose pays for its
own matrix and can win on repeated panel applications.
For example, the spread panel at n = 2053 takes 122,185 ns
cached on AMD versus 154,644 ns direct at width four.

## Allocation and compile cost

Trace `KGEN_CompilerRT_AlignedAlloc` with a debugger in a
separate optimized run. Use non-inlined wrappers around one
operation on local n = 2053 inputs at width four. Retain the
result in each wrapper and exclude setup. Both hosts agree.

| Operation | Calls | Total requested bytes |
|---|---:|---:|
| Diagonal | 26 | 131056 |
| Dense row or column scaling | 31 | 2113520 |
| Sparse row scaling | 23 | 147440 |
| Sparse column scaling | 27 | 147488 |
| Transpose | 3 | 1100416 |
| Direct vector | 1 | 16424 |
| Direct 17 columns | 1 | 279208 |

The direct products allocate exactly their returned lists.
Compressed results grow with their support. A separate Intel
heaptrack run recorded 75,340 allocations across the entire
C++ process, including setup and all batches. Build and
resident sizes below cover the complete drivers. Kiln
instantiates widths 1, 2, 4, 8 and 16.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 3.80 | 460328 | 189921 | 19200 |
| AMD Boost | 1.20 | 246476 | 71752 | 11776 |
| Intel Kiln | 7.12 | 444268 | 196615 | 26000 |
| Intel Boost | 2.26 | 284816 | 65428 | 13568 |
