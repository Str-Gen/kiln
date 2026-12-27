# F121–F124 · Lexical paths

[API](../posix-path.md) · [Comparison](../references.md#boostfilesystem-lexical-paths) · [Driver](../../benchmarks/posix_path.mojo)

## Decomposition and normalization

A slash or dot byte is a UTF-8 boundary. Keep the bytes in one
owned string. The component list and filename slices retain the
string's interior origin. Four compile probes rejected replacing
the path while a filename, stem, extension or component list was
still in use. The standard library comparisons use `std.pathlib.Path`
for suffix, name, parts and join, and `std.os.path.normpath` on
paths with the same trailing separator policy.

Normalization keeps indices into the component list. A parent can
pop an ordinary name but never another parent. The root caps upward
traversal. An empty suffix or a final cancellation preserves a
trailing separator after an ordinary filename. The native tests
include 3,125 five-field combinations for idempotence, 4,096 nested
cancellations, reconstruction from clean relative routes, empty
paths, Unicode and repeated separators.

## Comparison

The separate Boost.Filesystem v4 comparison matched 65,536 path
pairs over twelve outputs. Two policy differences matter.

- Exactly two leading slashes can denote a network root in Boost,
  including on POSIX. Kiln treats them like any other leading slash
  run. The matched panel uses zero, one or three leading slashes.
- In 134 rows a single Boost normalization retained a slash after
  a final parent, as in `../a/..` becoming `../`. A second call
  removed it. Kiln returns `..` immediately. The comparison checked
  that every difference was this particular final slash and matched
  the result after a second pass.

The original spelling is preserved for ordinary edits and comparison
of Kiln values. A relative path uses the raw components. Component
equality ignores redundant internal separators.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU use Mojo 1.3.0
(`421b1046`), release defaults, and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Repeat
`src/./x//../` between `/base/` and `test.tar.gz` 7, 257 and
1,027 times. The relative base is `/base/src/config`. Three
processes per build, two warmups and seven timed samples.
All 756 checksums agreed across two Mojo builds and Boost.
Median ± median absolute deviation in ns at 1,027 repetitions.

| Operation | Kiln | Boost |
|---|---:|---:|
| Materialize a component list | 13,167 ± 49 | 65,262 ± 268 |
| Change extension to zip | 134 ± 1 | 200 ± 2 |
| Normalize | 21,398 ± 169 | 16,151 ± 27 |
| Form relative route | 30,374 ± 136 | 89,801 ± 250 |

The Boost list owns each path element. Kiln borrows the components.
Kiln normalization builds both the component list and an index
stack. Boost can edit the growing result directly. Delimiter
positions and the ordered stack depend on preceding components.
These measurements use scalar traversal.

## Integration

Eight focused tasks took 4.0 seconds on four workers. Eight package
clients took 3.8 seconds on five. Formatting left 1,411 files
unchanged. The package measured 5,261,590 bytes. The lock stayed
unchanged. All 838 tasks passed in 315.2 seconds with seven workers.
The 420 runners covered 1,987 reported cases and three standalone
checks, alongside 418 examples. Generic x86-64 passed the ten
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 673 relative links.
