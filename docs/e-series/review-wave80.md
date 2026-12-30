# E317–E320 · Orthogonal polygon overlays

[Contracts and invariants](../orthogonal-overlay.md) · [Boost.Polygon panels](../references.md#boostpolygon-orthogonal-overlays) · [Driver](../../benchmarks/orthogonal_overlay.mojo)

## Evidence

All 20,480 records (415,744 fields) agreed with the pinned
Boost.Polygon adapter both before and after the covered-section
optimization. Native checks exhaust the 4,096 pairs of
3×2 cell masks, use half-open stdlib intervals directly,
compare independent ring crossings and rectangle measures,
and check holes, touching edges, corner contacts and nested
sections in both operand orders. Malformed rings, reversed
rectangles and out-of-box coordinates have separate cases.

At `3dc8e5d` AMD passed the complete locked wave with
3,496 reported cases, three standalone runners, 786
examples and eight new package clients. Intel passed
the four source runners and examples across the commits,
including a repeat of all 23 cases on the optimized tip.
All eight package clients passed on Intel. The same eight
ran under AddressSanitizer and on generic x86-64 on AMD
and produced AArch64 Linux objects. Arm execution remains
unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction),
the linked driver and the [pinned Polygon headers](../references.md#boostpolygon-orthogonal-overlays).
Use three pairs of single-thread processes on CPU 3,
C++ first in pair two. Discard two warmup batches and time
seven more per process. Report median ± median absolute
deviation over 21 batches in **ns per operation**. All
5,040 timed samples agreed on the integer checksums.

Inputs are deterministic. For i from 0 to n−1 use the
following rectangle pairs as (left, bottom, right, top).

| Case | n | A | B |
|---|---|---|---|
| Grid | 9, 65 | (0, 2i, 2n, 2i+1) | (2i, 0, 2i+1, 2n) |
| Bands | 33, 257 | (0, 4i, 128, 4i+3) | (0, 4i+1, 128, 4i+4) |
| Staggered | 33, 257 | (4i, y, 4i+3, y+7) | (4i+1, y+1, 4i+4, y+11) with y = 37i mod 59 |
| Cloud | 33, 257 | (x, y, x+7, y+11) | (y, x, y+11, x+7) with x = 31i mod n, y = 73i mod n |

Build A from rectangles and consume its area. Use
1+floor(2048/n) iterations. For all other workloads
prepare both sets first, including `clean()` on the two
`polygon_90_set_data<int>` objects. Apply the set operators
to produce an owned result and consume its area. For
overlap check whether the intersection is nonempty.
Kiln also has direct queries for the last three areas
and overlap without materializing a result. Use
1+floor(4096/n²) iterations for the grid and
1+floor(4096/n) otherwise. Both drivers retain results
through compiler barriers and include result disposal.

## Measurements

Selected larger inputs. Boost uses its own set representation
and includes the cost of the requested area or emptiness
read. Times cover different internal decompositions.

| Workload | AMD set | AMD query | AMD Boost | Intel set | Intel query | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Grid build | 7152 ± 166 | — | 4803 ± 44 | 8069 ± 968 | — | 7202 ± 481 |
| Grid union | 3065 ± 80 | — | 725926 ± 4277 | 5509 ± 962 | — | 972320 ± 26000 |
| Grid intersection | 2644 ± 40 | 230 ± 1 | 652095 ± 1623 | 4370 ± 546 | 265 ± 37 | 876865 ± 11199 |
| Grid difference | 2634 ± 20 | 221 ± 1 | 655259 ± 2022 | 4351 ± 577 | 260 ± 37 | 884340 ± 21504 |
| Grid parity | 21022 ± 240 | 220 ± 1 | 1561898 ± 2614 | 26452 ± 2961 | 258 ± 26 | 1991699 ± 50676 |
| Grid overlap | — | 20.00 ± 0.00 | 73330 ± 491 | — | 18.00 ± 2.00 | 102054 ± 3629 |
| Bands build | 32439 ± 158 | — | 19397 ± 111 | 37448 ± 1539 | — | 27064 ± 380 |
| Bands intersection | 1617 ± 4 | 797 ± 2 | 25284 ± 244 | 1690 ± 65 | 796 ± 17 | 33808 ± 938 |
| Staggered difference | 8033 ± 54 | 1484 ± 1 | 88649 ± 490 | 7707 ± 129 | 1607 ± 3 | 288404 ± 12131 |
| Cloud build | 96878 ± 149 | — | 31513 ± 243 | 109404 ± 2322 | — | 88370 ± 14055 |
| Cloud union | 19134 ± 29 | — | 174315 ± 2429 | 23895 ± 88 | — | 632297 ± 5933 |
| Cloud parity | 20532 ± 46 | 6827 ± 4 | 271316 ± 1723 | 21855 ± 72 | 6214 ± 45 | 921918 ± 8529 |

The grid exposes a repeated full-height cover. Relative
to `8aa6083`, caching each strip's occupied height and
specializing the membership rule cut its intersection-area
median from 6,770 to 230 ns on AMD and 15,270 to 265 ns
on Intel. Materializing that result went from 31,708 to
2,644 ns and 73,949 to 4,370 ns respectively. Intel
had substantial spread in the optimized run. The latter
median's MAD was 546 ns. Benefits depend on the layout.
The AMD cloud difference query went from 6,766 to 6,822 ns.
Construction was slower than Boost in the reported cases.

Each strip uses 40 bytes after adding one Int to cache
height. For the 65-row and 65-column grid on both hosts,
runtime allocator breakpoints counted 73 allocations and
79,200 requested bytes for building both sets together.
The four owned overlays used respectively 18, 16, 16
and 27 allocations (289,736, 275,400, 275,400 and 555,968
requested bytes). Intersection used 25 allocations before
the shortcut. The direct measures, predicate, inclusion
and perimeter needed none. Counts include replacement
buffers during list growth. Intel heaptrack reported
7,894,197 calls and 1.86 MB peak heap for the whole
Boost driver including warmups. The following figures
cover complete drivers including their timing code.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.70 | 382196 | 73625 | 12032 |
| AMD Boost | 1.47 | 277184 | 80202 | 12032 |
| Intel Kiln | 2.64 | 398900 | 75166 | 19416 |
| Intel Boost | 3.41 | 321868 | 88802 | 13568 |
