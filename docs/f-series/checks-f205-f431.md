# F205–F431 verification and handoff

The [review index](../roadmap.md#blue0-after-horizon) covers the
56 complete waves and the first three operations in wave 108.
The starting revision was `b6f412c`. The last revision changing
library or build inputs was `1c654486fb9349a0c93d51582ab4c671e96a627c`.
This record concerns the blue0 branch alone. Combined integration
requires a separate review.

## What passed

Use the [frozen build procedure](verification.md#frozen-builds)
with the pinned compiler. The final AMD snapshot has 227 new
test runners with 748 reported cases, 227 corresponding examples
and 58 new optimized drivers. Those counts are subsets of the
following totals.

| Scope | Revision | Result |
|---|---|---|
| AMD source suite | `1c65448` | 927 test runners, 3,776 reported cases, 925 examples |
| AMD suite using only the compiled package | `1c65448` | Same 927 test runners and 925 examples, all 3,776 reported cases passed |
| AMD format and package | `1c65448` | 2,959 files unchanged, 1,635 unique exports imported from both source and package |
| AMD optimized drivers | `1c65448` | 324 built |
| AMD all 227 new pairs | `1c65448` | 748 cases under AddressSanitizer and again on generic x86-64, 908 ARM objects, 117 expected compile failures |
| AMD earlier clients | `1c65448` | 205 test runners, 824 reported cases under AddressSanitizer and again on generic x86-64 |
| AMD recent changes | `1c65448` | F417–F431 tested and run as examples against the package, 207 portability and diagnostic checks |
| Intel source suite | `c0c05a3` | Through F416, 912 test runners, 3,740 reported cases, 910 examples |
| Intel format and package | `c0c05a3` | 2,916 files unchanged, 1,624 unique exports, ten export and package checks |
| Intel affected clients | `1c65448` | 51 test runners with 161 cases, 53 examples, 32 package and export checks |

The totals count cases reported by native test suites. Three
standalone runners also have to succeed. Every top-level test and
example entry point must be reachable exactly once in its Pixi
dependency graph. The wave runner expands those two graphs and
uses one compiler thread per leaf. For a serial replay run the
two aggregate commands in the linked procedure.

For the additional 205 earlier runners, select clients mentioning
changed modules, their exports or dependent modules since the
starting revision. Exclude the 227 new runners. The selection is
conservative and includes some incidental name matches. One
earlier runner checks invariants without printing a case count.

The source and package runs reported identical test names and
counts per runner. Of 925 examples, 924 had byte-identical output.
The existing [wall timer](../../examples/wall_timer.mojo) printed
30 ns from source and 20 ns from the package. Its result depends
on the interval between live clock reads. All 227 new examples
also had byte-identical output across the two CPUs.

For the last Intel group we identified the changes since
`c0c05a3` and followed imports through 17 library modules,
including the URI and Graphviz clients of modified helpers.
The 104 selected source tasks included every new pair. Both
machines produced the same input file hashes and the same
8,857,587-byte package with SHA-256
`160988dfcc45a5e76e95fd066ed95217d3933c5acc9f2e81dedc2f2d9d4b0204`.
This second Intel run covers affected clients only.

### Cross-component package check

A separate AMD client exercised the following sequence for
n = 0…255 and widths 1, 2, 4, 8 and 16.

1. Split a Windows filename containing a UTF-8 character, n copies
   of q and a final `.bin`. Use the stem and extension as quoted
   ports on a two-edge DOT chain between canonical IPv4 and IPv6
   network names through a relay.
2. Parse with ports enabled, emit a flattened document and run
   BFS on its adjacency list. Save the document bytes, a table of
   vertex distances and n in one archive tuple.
3. Encode without padding and decode using the URL-safe alphabet,
   split input and short destination windows. Compare every byte.
   Decode the archive once with a one-item budget shortfall and
   once with the final byte missing. Both attempts must restore
   the cursor and the item budget.
4. Read the entire tuple, reparse with the scalar reader, check
   both endpoint names and ports, require identical output and
   compare the recovered distances with 0, 1, 2.

All 1,280 round trips and 2,560 intentional failures passed from
source and package, including separate generic x86-64 and address
sanitizer runs against the package. Both ARM object headers were
checked. ARM execution remains untested.

## Reading the comparison results

The AMD archive audit compared paired output files byte for byte.
Each of the 227 IDs has a matching control on its documented
overlap. Of 260 complete pairs, 253 matched exactly. The other
seven runs are retained to explain the following differences.

| Review | Interpretation |
|---|---|
| [URI editing](review-wave60.md) | Square brackets account for 30 raw spelling differences. The decoded bytes agreed. |
| [Program options](review-wave83.md) | All 4,096 token streams agreed. Kiln rejects 504 repeated scalar cases that Boost resolved using a final bare option. |
| [Comparator sorting](review-wave91.md) | The first scatter fixture reused previously grouped C++ input. Discard that run. All 15,480 records of the fresh-input comparison agreed. |
| [Help text](review-wave94.md) | Boost reserves one column. Matching usable widths gave 4,608 identical results. |
| [Property trees](review-wave96.md) | Kiln preserves ties. Breaking Boost ties by original position gave 7,840 identical permutations. |
| [Counted regex](review-wave97.md) | Two runs test different Boost modes. POSIX matched all whole spans with one subgroup tie difference. Ordinary mode agreed after suppressing adjacent empty hits after nonempty matches. |

All 58 new benchmark drivers have standalone results with
matching revisions and checksums on AMD and Intel. Their
[measurement protocol](verification.md#timings-and-storage)
and individual review tables distinguish reported costs from
complexity bounds. For example, the revised [IPv6 loop](review-wave105.md)
reduced large width-four counts on both CPUs, while the
[archive visitors](review-wave106.md) favored Boost.

The initial [signal benchmark](review-wave72.md) also exposed an
owner lifetime error in the driver. Its timings were discarded.
Use the revision keeping the signal alive through checksum
collection. The [Windows path controls](review-wave108.md) test
lexical semantics on Linux. No Windows filesystem calls were made.
The [reachable-graph comparison](review-wave93.md) uses the named
Boost overload because its three-argument overload failed to build.

When updating Mojo, revisit the [optional owner transfer](review-wave62.md),
[tuple arity check](review-wave66.md) and [parallel callback capture](review-wave75.md).
The pinned compiler determines the valid forms. Retain the scalar,
ownership and rollback regressions when revisiting specializations.

## Resume

The next operation is [F432](../../prompts/f-persistent.md#fifth-extension),
Windows extension replacement. Start with a failing native example
and test for the existing [filename rules](../windows-path.md#f431--stem-and-extension).
Check roots and separator runs, dotfiles, absent and empty suffixes,
Unicode and rejected NUL input against the lexical control and
independent fixtures. Finish wave 108 before starting the hash set
row. The queue currently reaches F460.
