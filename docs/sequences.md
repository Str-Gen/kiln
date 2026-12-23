# Subsequences and alignment

[Public API](../src/datastructures/sequences.mojo) ·
[example](../examples/sequences.mojo) ·
[tests](../tests/test_sequences.mojo) ·
[driver](../benchmarks/sequences.mojo)

Run `pixi run example-sequences` and `pixi run test-sequences`.
All inputs are immutable borrowed spans. Indices start at zero and
refer to the original element order. No element is copied, consumed
or retained. A witness owns its coordinates and can outlive the
inputs. Reordering or editing either sequence may make those indices
meaningless. Treat a UTF-8 byte span as bytes, with no decoding or
normalization. Require stable equivalence for equality and a strict
weak order for comparisons. Bounds assume unit-cost comparisons and
amortized constant-time List appends. Accounting for growth over a
whole invocation gives the stated worst-case bounds. Pinned List,
Span, sort and equality support the models and storage. No matching
subsequence or alignment solver was found in the pinned stdlib.

Timings use [the offline protocol](horizon.md#verification-method).
On CPU 3 take seven batches after two warmups. Numbers give median
ns per call (MAD). Alternate prebuilt pairs of inputs and include
algorithm allocations and result destruction. Consume counts and
retain complete output through a compiler barrier. Check complete
witnesses outside timing. Memory bounds count live elements,
excluding allocator overhead and spare List capacity.

## C65 · Increasing subsequences

`increasing_subsequence_length` gives L.
`longest_increasing_subsequence` returns L increasing indices.
Both use strict order by default, accept a custom comparator and
allow equality with the compile-time argument `[True]`. Empty input
returns zero or an empty list. Equal minimal tails in strict mode
favor the latest representative. No lexicographic guarantee applies.

Following the increasing-subsequence problem in CLRS, fourth
edition, §14.4, keep the index of the smallest attainable final
element for each length 1…L. For the next item find the first
tail ≥ it (strict) or > it (ties allowed) with Kiln's binary
partition search. All preceding tails allow extension. No longer
subsequence can end here, since removing this item would contradict
the minimum for the preceding length. Replace the found tail or
extend the table. The other minima and their order remain valid.
For a witness, first record the chosen predecessor from the prior
prefix. Later replacements cannot change that link. Walk backwards
from the final longest tail, overwriting the table with the chain.

Time is O(1+n log(L+1)). Length alone stores L indices. A witness
adds n predecessor indices and reuses the tails list as its result.
For all 9,841 ternary sequences through length eight enumerate every
subset, check both policies, verify the strict edges and compare
selected values with pinned sort. Also test strings, a descending
order on move-only records and a bound of 12 comparisons per input
on average on 4,096 increasing keys. [Boost.Range](references.md#c65--tail-ranks)
covers just the search step.

For n=7,64,1025,65539 use max(2,min(4096,⌊65536/n⌋)) calls,
the four [C65 input families](references.md#c65--tail-ranks) and strict order. Check length
optimality with a linear scan partition into nonincreasing piles
or the known sorted solution. Each strict chain uses at most
one member per pile.

On both CPUs search ranks and tail counts matched all 21,664
external pairs. The length-only call had a lower median in
all 16 groups on AMD and 14 on Intel. The witness call had
lower medians on the sorted Intel fixtures at 7 and 1,025.
The reverse fixture keeps a single tail, but witness construction
still stores one parent per input.

| Fixture | AMD length | AMD witness | Intel length | Intel witness |
|---|---:|---:|---:|---:|
| Random, 7 | 38.3 (0.088) | 59.2 (1.3) | 117 (1.4) | 170 (1.7) |
| Random, 65,539 | 2.66e+06 (1.9e+04) | 2.71e+06 (6.8e+03) | 2.66e+06 (1.3e+04) | 2.77e+06 (7.1e+03) |
| Sorted, 65,539 | 2.84e+06 (1.6e+03) | 3e+06 (1.1e+04) | 2.57e+06 (2.5e+04) | 2.98e+06 (2.9e+04) |
| Reverse, 65,539 | 5.75e+04 (4.4e+03) | 1.1e+05 (2e+02) | 4.51e+04 (4) | 1.04e+05 (1.1e+02) |
| Ties, 65,539 | 5.03e+05 (1.6e+03) | 5.59e+05 (1.4e+03) | 5.49e+05 (9.8e+02) | 6.84e+05 (2.3e+03) |

## C66 · Longest common subsequence

`common_subsequence_length` returns L. `longest_common_subsequence`
returns L pairs of matching positions, strictly increasing in
each coordinate. Either empty gives zero or an empty list. Use
the longer operand as the first axis (first argument on ties),
keeping these axes throughout and transposing pairs back on output.

Use the prefix recurrence from CLRS, fourth edition, §14.4. Equal
last elements can end an optimum by exchanging the last match
or extending a shorter optimum. Otherwise omit at least one last
element and take the better prefix. Store one row on the shorter
axis, retaining just the overwritten diagonal for the next update.
For reconstruction use Hirschberg's split. Halve the first range
and compute forward and reverse rows. An increasing witness
separates at some cut on the second axis. Any two witnesses on
opposite sides of that cut concatenate, so maximize the sum of
their lengths. Choose the smallest maximizing cut. A singleton
takes its first available match.

For sizes m≥n, work is O(1+mn). At each depth the first ranges
have length at most ⌈m/2ᵈ⌉ and the second ranges are disjoint.
The sum of their areas over the recursion is O(mn). Release both
rows before descent. Handle empty-side cuts in a loop, so each
stack frame strictly shrinks the second range. Peak scratch is
O(n), including at most two rows of n indices and O(min(n,1+log m))
frames. The output adds L pairs. A length call uses just one row.
The tests exhaust all 16,129 ordered binary word pairs through
length six against full tables, check both projections, and cover
tie choice, aliased slices and a 65,539 by 2 rectangle.

For n=7,32,129,1025 use the C65 four-symbol generator with variants
v and 2+v. Random uses two words of length n. Near copies the first
with the middle symbol changed by 1+v modulo four. Skew uses seven
symbols for the second operand. Disjoint adds four to each symbol
of the second. For second length b time max(2,min(4096,⌊262144/(nb)⌋))
calls. Independently validate lengths with a full suffix table.

On each CPU the length call had the lower median across all 16
groups. At 1,025 by 1,025 the two live split rows use 16,400
bytes. At 1,025 by 7 they need 112 bytes. On Intel the
[Boost.Graph path costs](references.md#c66--longest-common-subsequence)
agreed with both lengths across 16,129 binary pairs through
length six. Both index projections passed on every witness.
This additional comparison is pending on AMD.

| Fixture | AMD length | AMD witness | Intel length | Intel witness |
|---|---:|---:|---:|---:|
| Random, 7 | 41.8 (0.0049) | 253 (0.25) | 40.4 (0.056) | 214 (0.82) |
| Random, 1025 | 7.74e+05 (2.6e+02) | 1.56e+06 (2.7e+02) | 6.16e+05 (1.3e+03) | 1.25e+06 (3.9e+03) |
| Skew, 1025 | 3.53e+03 (0.56) | 7.57e+03 (10) | 2.9e+03 (26) | 6.28e+03 (10) |
| Disjoint, 1025 | 7.75e+05 (4.1e+02) | 1.56e+06 (4.8e+02) | 6.56e+05 (6.8e+03) | 2.75e+06 (2.2e+03) |

## C67 · Banded Levenshtein distance

`levenshtein_distance` gives the minimum number of unit insertions,
deletions and replacements. `levenshtein_within(a,b,k)` returns
that exact number through k inclusive or None if the optimum is
larger. A negative k raises `SequenceError.negative_cutoff` even
for empty inputs. Against an empty input the answer is the other
length. Work on elements, including individual bytes in UTF-8 data.

Let m≥n be the lengths. Each prefix distance D(i,j) is at least
|i−j| and at most max(i,j) by replacing and then padding. As in
the edit-distance problem in CLRS, fourth edition, chapter 14,
condition on the last edit. An equal pair takes its diagonal
distance by the common-suffix property. Otherwise add one to
the minimum of diagonal, above and left. Keep the overwritten
diagonal in a register. The smaller prefix dimensions bound it
by max(i,j)−1, so that addition fits. The full computation takes
O(1+mn) time and n integers, leaving column zero implicit.

A path costing at most k stays in |i−j|≤k everywhere. Reject
m−n>k immediately and use the exact row for k≥m. Otherwise
store only that band in two buffers, each of min(n,2k+1)
integers. Compute 2k+1 only when k<⌊n/2⌋ and clip the right edge
before adding. Outside cells and larger distances become k+1,
which fits here. Each row moves the left edge by at most one,
so its first diagonal is in the previous row or column zero.
All edit costs are nonnegative. Every successful path must visit
every row, so a row entirely above k proves failure. Worst-case
time is O(1+m min(n,1+k)). No result is approximate.

Relax every edge of the full edit graph in topological order for
the 16,129 C66 pairs. Compare the exact answer and all eight
thresholds 0…7, including every just-insufficient cutoff. Also
check Int limits, 65,539-element narrow bands with mismatches at
both ends and the byte distance from kitten to sitting.
Use C66's fixtures and max(2,min(4096,⌊1048576/(nb)⌋)) calls
for k=3 versus computing the whole row and applying the same
cutoff. Check the answer and both sides of the cutoff against
an independent suffix table. Very short early exits have few
iterations at large n and are particularly sensitive to noise.

On both CPUs the band lost on all four n=7 groups and won on the other
twelve. A random or disjoint pair can stop after a few rows. The
near pair requires traversal of the whole length and uses two
seven-integer buffers once n≥7. On Intel [Boost.Graph](references.md#c67--levenshtein-cutoff)
matched all 16,129 distances and 129,032 cutoff decisions or
values. The graph comparison is pending on AMD.

| Fixture | AMD exact then filter | AMD band | Intel exact then filter | Intel band |
|---|---:|---:|---:|---:|
| Near, 7 | 60.7 (0.4) | 90.6 (0.076) | 93.7 (0.18) | 162 (0.99) |
| Random, 129 | 2.37e+04 (36) | 115 (0.16) | 3.64e+04 (1.6e+02) | 251 (2.3) |
| Near, 1025 | 1.55e+06 (6.5e+02) | 1.1e+04 (5) | 2.38e+06 (7.2e+02) | 1.84e+04 (1.2e+02) |
| Disjoint, 1025 | 1.55e+06 (2.5e+02) | 75 (0.5) | 2.38e+06 (1.1e+03) | 187 (5) |

## C68 · Minimum edit script

`edit_script(source,target)` returns an owned list of `EditStep`
including zero-cost keeps. Each step records original source
and target cursors immediately **before** its action. The script
contains coordinates, so replay needs the original elements.

| EditKind | Emit | Advance source | Advance target | Cost |
|---|---|---:|---:|---:|
| keep | source element | 1 | 1 | 0 |
| replace | target element | 1 | 1 | 1 |
| remove | nothing | 1 | 0 | 1 |
| insert | target element | 0 | 1 | 1 |

An insertion at i precedes original element i, with i equal to
the source length for appending. Several insertions can have the
same source position. Empty inputs give only insertions or only
removals, or no steps for two empty inputs. The caller must handle
`SequenceError.script_too_large` if reserving m+n records would
exceed Int.max bytes. That guard also bounds every cost sum.

Take the longer length m as the first axis (source on ties) and
n as the other. Halve the first range throughout. A path must
cross its midpoint row. At each column the sum of C67's forward
and reverse distances gives the cheapest path through that
vertex, since the two parts concatenate. Choose the smallest
minimizing column, release the rows and recurse in order. With
a singleton, use the first match, saving a replacement. Without
a match, replace at the first opportunity. For transposed inputs
swap both coordinates and exchange inserts with removals. Each
transformed step follows the reverse correspondence at equal cost.

The rectangle argument in C66 gives O(1+m+mn) time including
output. Two rows and the halving recursion need O(n+log(m+1))
scratch, and the script reserves m+n records. Replay all 16,129
C66 pairs, checking cursor progress, unchanged keeps, final
contents and exact costs against C67 and the full edit graph.
Also test the three-way tie for [1,2] to [2,1], repeated
insertions, strings, both reservation limits and a 2 by 65,539
case. The C66 timing schedule compares distance alone with
materializing the script and counting non-keep steps.

On both CPUs the distance call used less time across the 16 groups.
The script path took approximately twice as long on the three
1,025 by 1,025 cases. The benchmark includes counting edits in
the returned script. On Intel the [Boost.Graph optimum](references.md#c68--edit-script)
agreed with the cost of every replayed script across the
16,129 binary pairs. This comparison is pending on AMD.

| Fixture | AMD distance | AMD script + count | Intel distance | Intel script + count |
|---|---:|---:|---:|---:|
| Random, 7 | 61.6 (0.032) | 305 (0.41) | 87.4 (0.3) | 550 (2.3) |
| Near, 129 | 2.41e+04 (6.7) | 4.96e+04 (68) | 3.6e+04 (84) | 7.51e+04 (5e+02) |
| Random, 1025 | 1.55e+06 (5e+02) | 3.1e+06 (1e+03) | 2.38e+06 (4.5e+02) | 4.83e+06 (5.9e+03) |
| Skew, 1025 | 6.43e+03 (88) | 1.41e+04 (12) | 8.02e+03 (40) | 1.83e+04 (54) |
