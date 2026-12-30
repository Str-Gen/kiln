# Static ball tree

`BallTree[D, leaf_capacity=16]` is an owning, CPU scalar spatial index for exact
nearest, k-nearest, and radius queries **under a specified outward-rounded
binary64 distance contract**. It supports static finite Float64 points, arbitrary
positive compile-time dimension, duplicates, and deterministic input-ID ties.

The return distance is an upper enclosure, not a correctly rounded norm:
`distance(Point[2]([0.0, 0.0]), Point[2]([3.0, 4.0]))` is slightly above 5.
A radius of 5 excludes that point; a radius equal to its returned distance includes
it. This numeric contract was retained on production integration. See the proof
and limitations below before using the API for geometric boundary decisions.

```mojo
from datastructures import BallTree
from datastructures.ball_tree import Point, distance


def main() raises:
    var points = List[Point[2]]()
    points.append(Point[2]([0.0, 0.0]))
    points.append(Point[2]([3.0, 4.0]))
    var tree = BallTree[2, 8](points)
    var query = Point[2]([0.0, 0.0])
    var radius = distance(query, points[1])
    for hit in tree.within_radius(query, radius):
        print(hit.id, hit.distance)
```

Compile consumers with `pixi run mojo run --fp-mode contract=off -I src file.mojo`.
The packaged `.mojoc` also requires this flag when compiling its consumer; package
precompilation does not fix the consumer's floating-point compilation mode.

## Public contract

`BallTree` is exported from `datastructures`; `Point`, `Hit`, and `distance`
are exported from `datastructures.ball_tree`.

`Point[D]` stores an `Array[Float64, D]`; construct it with, for example,
`Point[2]([3.0, 4.0])`. `BallTree[D, leaf_capacity=16](points)` borrows a
`List[Point[D]]` or read-only point span and owns a deep snapshot. D and leaf capacity are positive compile-time
integers. Invalid specializations fail compilation. Non-finite coordinates raise
`Error`. Empty inputs and duplicate records are supported. IDs are original,
zero-based input indices, including a separate ID for each duplicate.

The API is static: no insertion, deletion, or point mutation. Underscore fields,
types, constants, and functions are internal implementation details. Modifying internal tree storage is unsupported and violates invariants.
`Point.coords` may be edited before construction or on the caller's input afterward.
Input edits/destruction never alter the tree. There are no query caches/global state.

| Operation | Behavior |
|---|---|
| `len(tree)` | Number of records, including duplicates; zero on empty |
| `nearest(query)` | Owned `Hit(id, distance)`; empty tree raises `Error` |
| `knn(query, k)` | Owned `List[Hit]` of `min(k,n)` records; zero returns empty; negative k raises |
| `within_radius(query, radius)` | Owned list of all records with **returned distance <= radius**; empty tree returns empty |
| `distance(p,q)` | Validated U distance, independent of a tree; nonfinite coordinates raise |
| `tree.copy()` | Independent deep copy of points, IDs, and nodes |
| `tree^` | Move ownership; original is consumed |

Every query validates every query coordinate, including on empty trees and k=0.
Negative, infinite, or NaN radii raise. Negative zero radius is accepted as zero.
Returned lists are sorted lexicographically by `(distance, input ID)`. Equal
computed distances, including positive infinity, use smaller IDs first. Query
methods borrow their arguments, do not mutate the tree, and invalidate nothing.
Results survive both input and tree destruction and can be independently mutated.
The tree uses only safe stdlib owning `List` and inline `Array` storage; synthesized
copy/move/destruction manages them. It owns no raw pointers.

## Exactness and floating-point boundary contract

“Exact query” means complete agreement with an exhaustive scan using the following
**specified binary64 distance U**, including ordering and radius membership. It does
**not** mean exact arithmetic over real Euclidean distances or correctly rounded
Euclidean norms. No epsilon, approximate-search budget, or dropped tie is used.

Supported arithmetic is CPU IEEE-754 binary64, round-to-nearest, gradual underflow,
and `--fp-mode contract=off`. Do not enable fast math, flush-to-zero/DAZ, alter the
rounding mode, or port these proofs to another arithmetic environment without
revalidation. Only Linux x86-64 was exercised. Scalar Float64 uses Mojo's width-one
SIMD representation; this implementation contains no vectorized query kernel.

Define `up(x)` as the next representable nonnegative binary64 above x, with
`up(+inf)=+inf`; define `down(x)` as the next below positive x, clamped to zero,
with `down(+inf)=MAX_FINITE`. Bit stepping implements these operations. Each
arithmetic operator below is rounded to nearest before the explicit step:

1. In coordinate order, set `a[j]=0` when the coordinates compare equal (including
   signed zero); otherwise set `a[j]=up(abs(p[j]-q[j]))`.
2. Set `s=max(a)`. If s is zero or infinity, return s.
3. Initialize t=0. For each nonzero a in coordinate order, compute
   `r=up(a/s)`, `z=up(r*r)`, `t=up(t+z)`.
4. Return `U=up(s * up(sqrt(t)))`.

`distance(p,q)` validates both points and exposes U in O(D) time and scratch
space. It raises `Error` for nonfinite coordinates; D must be positive at compile
time. The arithmetic environment is a caller precondition, not checked at runtime.

U is an upper enclosure of the real Euclidean norm, not an interval midpoint.
For example, on the validated host, `(0,0)` to `(3,4)` returns
`5.000000000000004`. A radius of 5 excludes that record; a radius equal to the
returned value includes it, and its immediately preceding binary64 value excludes
it. This is intentional and tested. Applications expecting the usual correctly
rounded 3–4–5 boundary should **not** substitute this API without accepting the
contract. Mathematical ties can also separate after rounding; only ties in U use
ID ordering. Coordinate permutation can change rounding because summation order
is fixed. Equality of points always gives exactly zero.

Scaling avoids directly squaring huge coordinates or collapsing tiny nonzero
norms by squaring them first. Individual normalized terms can still underflow;
outward steps enclose their lost contributions. This deliberately overestimates
very small/subnormal distances. Finite inputs can yield +infinity, either from true
unrepresentable distances or conservative overflow near MAX_FINITE. Such results
participate in nearest/kNN ordering and cannot pass a finite radius. No NaN
result is generated for valid inputs under the supported arithmetic.

### Enclosure and safe pruning argument

Replace every `up` in the same norm procedure by `down` to obtain L. A subtraction
that overflows has lower endpoint MAX_FINITE and upper endpoint infinity.
For each endpoint vector, its chosen scale s is an exact positive floating-point
number considered as a real constant. Dividing by it, squaring nonnegative values,
summing, square-rooting, and multiplying are monotone. One outward representable
step after each correctly rounded operation encloses the corresponding real
operation, including gradual underflow and overflow. Therefore
`L(p,q) <= ||p-q||_2 <= U(p,q)`.

The installed 1.1.0 package contains compiled stdlib (`std.mojoc`); compiler API
signatures were checked directly. Source at the matching release tag shows CPU
Float64 `sqrt` lowered to `llvm.sqrt`. This proof assumes its correctly rounded
CPU behavior; there is no empirical-only epsilon multiplier.

A node center is a copied descendant point, the median record of an internal
range along its split axis, so computing it needs no averaging,
summation, division, or center-overflow assumption. Set R to the maximum U from
that center to every descendant. Consequently its closed real ball encloses every
descendant. Infinite R represents an unbounded enclosure.

For finite R, use `B=down(max(0, L(query,center)-R))`. The real triangle inequality
gives `B <= ||query-point||_2 <= U(query,point)` for every descendant. If R is
infinite, return B=0 and visit the subtree. Underflow/cancellation of B also
weakens it toward zero. There is no unsafe `inf-inf` path. These bounds may be
loose but cannot exclude a better U candidate. Prune only when **B > cutoff**;
equality always visits, preserving smaller-ID ties. This reasoning does not
assume U itself satisfies the triangle inequality.

## Hierarchy and algorithms

At each node, compute a center and enclosing radius over its range. If the range
exceeds leaf capacity, select the median of its ID permutation by
`(coordinate[depth % D], original ID)` and split there: smaller keys go left,
the median and larger keys right. [`nth_element`](../src/datastructures/selection.mojo)
does this in worst-case linear time and deterministically. Recursively
build both nonempty halves and record their indices in a flat node list. Coordinate
cycling is deliberate; no widest-spread subtraction can overflow. Identical points
and zero-spread dimensions still split by ID and terminate because counts strictly
shrink. No randomized pivots or construction RNG are used.

After construction, physically pack points in the final permutation, retaining
parallel original IDs. Each leaf owns a contiguous range of points and IDs. Each
internal range is exactly the disjoint concatenation of its children's ranges.
Node centers are stored independently of that packing. Root coverage, unique IDs,
child ownership, occupancy, ball enclosure, and balanced partitions are tested.

Queries descend first into the child with smaller conservative bound, then revisit
the cutoff before descending into the other child. kNN keeps the best k hits
in a max-heap ordered by distance then ID, and pops them in reverse at the end.
Radius queries append every hit and sort once.
The exhaustive native oracle uses separate distance code, no tree traversal or
bounds, and selection sort instead of the implementation's heap or sort.
Additional synthetic axis-aligned cases use an integer squared-distance model
for membership and ranking, independently of the U recurrence.

Algorithmic foundation: CLRS, *Introduction to Algorithms*, **4th edition**,
Chapter 6 (heaps) and Chapter 9 (medians and order statistics).
This is an original ball-tree assembly, not a claimed CLRS ball-tree algorithm or
a port of Boost's R-tree. Keys are distinct, so the median splits every range uniquely;
rank splitting establishes termination; enclosure plus the lower-bound argument
establishes that pruning preserves exhaustive results.

## Costs, including dimension and output

Let n be records, D dimension, C leaf capacity, h hierarchy height, v node count,
P points examined, V nodes visited, t=min(k,n), and m radius results.
Balanced count splitting gives h=O(log(n+1)); v is O(ceil(n/C)) for nonempty input
and at most 2n-1. Queries can visit every node and point, even at low dimension.
Duplicate-heavy data and infinite enclosures can force full traversal.

| Operation | Time | Space beyond input/tree |
|---|---|---|
| Build | O(nD(h+1)); worst O(nD log(n+1)) | O(nD+n+Dh) peak auxiliary, including packing |
| Owned tree | — | O(nD + vD + n + v), hence O(nD) |
| len | O(1) | O(1) |
| nearest | O(D(1+V+P)); worst O((n+1)D) | O(D+h), plus one owned hit |
| kNN, k>0 | O(D(1+V+P) + P log(t+1)); worst O((n+1)D + n log(t+1)) | O(D+h+t), including output |
| kNN, k=0 | O(D), validation only | O(1) result storage |
| radius | O(D(1+V+P) + m log(m+1)); worst O((n+1)D + m log(m+1)) | O(D+h+m), including output |
| deep copy | O(nD+vD+n+v) | Same size as owned tree |
| move | O(1), transferring the three list owners | O(1) |

Each build level scans at most n points for radii (O(nD)), and selects medians over
at most n IDs in O(n) comparisons; h levels yield the stated bound. Leaf capacity
at least n avoids selection and builds in O(nD). Node list growth and packed point
appends add amortized O(vD+nD) copying work. Each examined point costs at
most one heap replacement. Radius hits are sorted once. Destruction releases all three owned
lists; an element-wise lifecycle upper bound is O(nD+vD+n+v), although these trivial
coordinate elements can have their destructor work optimized away. Standard
allocation costs are abstracted throughout. No worst-case logarithmic nearest
query or performance advantage is claimed.

## Validation and commands

```sh
pixi install --locked
pixi run fmt
pixi run test
pixi run build
pixi run example
# Focused commands:
pixi run test-ball-tree
pixi run example-ball-tree
```

The default test task includes both ball-tree runners. Neither runner imports
anything under `experiments/`, `sources/`, or `profiling/`. The compiler remains
pinned to Mojo 1.1.0; no runtime foreign-language dependency was added.

- `tests/test_ball_tree.mojo`: 2,448 deterministic exhaustive-query bundles,
  each checking six k values, a radius, and nearest where defined. Dimensions
  1, 2, 3, 8 and capacities 1, 2, 3, 4, 16, 128 exercise hierarchy invariants,
  duplicates, collinearity, clusters/outliers, subnormals, extreme finite points,
  raw-bit fuzz, ownership, and failure paths. The suite also checks 4,097 identical
  records and 20,000 analytic one-dimensional enclosure patterns, skipping
  nonfinite patterns. Seeds: `9173+100*D+C` and `2718281828` with a wrapping 64-bit LCG.
- `tests/ball_tree_oracle.mojo`: independent exhaustive scan and selection sort;
  the separately implemented U distance follows the specified numeric recurrence.
- `tests/test_ball_tree_operations.mojo`: six named tests covering 5,883 synthetic
  query calls over 13 axis-aligned records, all k through n+2, and radius sweeps;
  an independent integer squared-distance model checks membership/ranking.
  Tests also cover empty/singleton, invalid data at every coordinate position,
  returned-result mutation, copies/moves/destruction, validated public distance,
  and 48 analytic multidimensional norms at six binary scales with translated origins.

Run both native suites under address sanitization with leak detection:

```sh
mkdir -p profiling/ball-tree/tests
for suite in test_ball_tree test_ball_tree_operations; do
  pixi run mojo build --sanitize address --fp-mode contract=off -I src \
    "tests/$suite.mojo" -o "profiling/ball-tree/tests/$suite-asan"
  ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 \
    "profiling/ball-tree/tests/$suite-asan"
done
```

To check the unoptimized configuration, replace `--sanitize address` with `-O0`
and use separate output paths. To consume the generated package rather than
source, run `pixi run mojo run --fp-mode contract=off -I build examples/spatial_queries.mojo`
after `pixi run build`.

Integration validation on 2026-09-30: both native suites passed at O0 and O3 and
under address sanitization with leak detection. All default tests, formatting,
package build, and examples passed from an export of staged tracked files with
no experiment, reference-source, or profiling directories. The example also
passed against the precompiled package. The production trace matched all 480
Boost-adapter requests. Invalid dimension/capacity constraints were checked with
compile-failure probes. Raw integration logs remain under `profiling/ball-tree/`.

## References and external comparison

See [references](references.md#boostgeometry-spatial-query-comparison) for exact
Boost revisions, archive hash, dependencies, license, and comparison procedure.
No direct Boost ball-tree counterpart was established in the searched 1.85.0
headers/Geometry sources and index documentation. Boost.Geometry R-tree is an
external spatial-query oracle, not a ball tree or a performance-equivalent index.

The local external comparison checks 480 queries over 132 synthetic 2D points,
including duplicates and ties. IDs and raw binary64 U bits match over 21,113
output lines. The R-tree adapter obtains a nearest seed, expands to an outward
box at its maximum U distance, filters every candidate by U, and reranks all ties
by ID. Radius adapters also filter box candidates by U. Small finite coordinates
avoid conflating Boost's extreme-coordinate behavior with the native contract.
There is no timing comparison or speed claim.

Stdlib source inspected at tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`, under `Mojo/stdlib/std/`:
`collections/{__init__,list,array}.mojo` and `math/math.mojo`. The collections
exports contain no ball tree; safe `List` and `Array` provide owning storage.
`BinaryHeap` holds the kNN candidates through `PriorityQueue`. Inspected sources
retain Apache 2.0 with LLVM Exceptions notices. No upstream implementation was
copied into this module.

Metaprogramming references consulted: the
[current manual](https://mojolang.org/docs/manual/metaprogramming/) and
[conceptual article](https://www.modular.com/blog/metaprogramming); compilation
against installed 1.1.0 is the syntax authority. CLRS edition and algorithmic
foundation are stated above.

## Supported scope and limitations

Validation platform: Linux x86-64 AMD Ryzen 9 5950X, Mojo 1.1.0 (8189361e),
CPU scalar code with contraction disabled. The test suite exercises boundary and
adversarial cases, not every binary64 point set or arbitrarily large dimension.

The upward-distance convention is intentional. Loose descendant-centered
balls may be unsuitable for some workloads. No worst-case logarithmic query guarantee, latency target,
or comparative performance result is asserted. SIMD, approximate search, custom
metrics, dynamic updates, and concurrency support remain outside this API.

The production integration preserves the reviewed scalar algorithm and numeric
semantics. Arithmetic helpers and node types are internal. All query results are
owned; direct mutation of internal storage is unsupported.