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

On AMD the search ranks and tail counts matched all 21,664
external pairs. The length-only call had a lower median on all
16 groups. The reverse fixture keeps a single tail, but witness
construction still stores one parent per input.

| Fixture | AMD length | AMD witness |
|---|---:|---:|
| Random, 7 | 38.3 (0.088) | 59.2 (1.3) |
| Random, 65,539 | 2.66e+06 (1.9e+04) | 2.71e+06 (6.8e+03) |
| Sorted, 65,539 | 2.84e+06 (1.6e+03) | 3e+06 (1.1e+04) |
| Reverse, 65,539 | 5.75e+04 (4.4e+03) | 1.1e+05 (2e+02) |
| Ties, 65,539 | 5.03e+05 (1.6e+03) | 5.59e+05 (1.4e+03) |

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

On AMD the length call had the lower median across all 16
groups. At 1,025 by 1,025 the two live split rows use 16,400
bytes. At 1,025 by 7 they need 112 bytes. [External comparison](references.md#c66--longest-common-subsequence)
is deferred.

| Fixture | AMD length | AMD witness |
|---|---:|---:|
| Random, 7 | 41.8 (0.0049) | 253 (0.25) |
| Random, 1025 | 7.74e+05 (2.6e+02) | 1.56e+06 (2.7e+02) |
| Skew, 1025 | 3.53e+03 (0.56) | 7.57e+03 (10) |
| Disjoint, 1025 | 7.75e+05 (4.1e+02) | 1.56e+06 (4.8e+02) |
