# F229–F232 · Byte regex captures

[Contract and invariants](../regex-captures.md) · [Boost cases](../references.md#boostregex-capture-groups) · [Verification](verification.md)

## Checking group priorities

- F229 counts syntactic groups in opening order. Check parent IDs,
  escaped and bracketed parentheses and 12,000 nested groups. All
  29,952 Boost rows for counts and source offsets matched.
- F230 uses ordered, tagged paths after fixing the outer range.
  All 59,040 full-match rows matched on the selected common grammar.
  [Two tie cases](../references.md#boostregex-capture-groups) explain
  differences with Boost modes. The independent small-language model
  checks 16,395 whole-input cases.
- F231 resets participation at each new hit. Check the first hit
  at every offset, disjoint results and the distinction between an
  entered empty group and a skipped one. All 13,116 sequences of
  matches and subgroup spans agreed with Boost.
- F232 checks the format before searching, then checks the exact
  byte budget before output. All 209,856 Boost replacements matched.
  The native suite separately checks malformed references, aliasing,
  binary data, byte limits and literal replacement compatibility.

At `651c337`, AMD passed 1,452 unique exports, 728 runners (3,125
tests), 726 examples, ten package and export checks, 51 portability
jobs and 273 optimized drivers. Intel passed the four pairs, existing
literal replacement checks, build and packaged examples. See
`profiling/blue0/dec29/w58/`. Follow-up gap filters at `4484a74`
and `69a583d` passed focused native and package checks on both hosts
and 12,720 additional Boost sequences each. Wave 59 includes the
updated scan and two new search regression tests.

## When the next candidate is far away

The [procedure](../references.md#regex-capture-timing-procedure) and
[driver](../../benchmarks/regex_captures.mojo) use 65,539 bytes in the
rows below. Times are median ± MAD microseconds per input. Alternate
original and filtered binaries on the same core, reversing their order
each round. Run the Boost binary after each pair. Discard the first
round and keep three, each with the usual sample warmup. All 37
workloads agreed on checksums across both builds, hosts and Boost.

| Host and operation | Original | Filtered | Boost |
|---|---:|---:|---:|
| AMD dense spans | 569±1 | 594±2 | 3016±6 |
| AMD dense captures | 1606±4 | 1639±5 | 3237±2 |
| AMD dense expansion | 1745±5 | 1784±8 | 5467±18 |
| AMD sparse spans | 408±0.5 | 2.11±0.005 | 18.1±0.05 |
| AMD sparse captures | 410±0.6 | 4.02±0.03 | 18.3±0.04 |
| AMD sparse expansion | 447±0.8 | 41.7±0.03 | 121±0.3 |
| Intel dense spans | 531±5 | 590±14 | 2294±93 |
| Intel dense captures | 1730±30 | 1768±25 | 2760±110 |
| Intel dense expansion | 1857±49 | 1873±23 | 4131±111 |
| Intel sparse spans | 420±0.9 | 2.44±0.06 | 17.0±0.3 |
| Intel sparse captures | 423±1 | 4.55±0.09 | 17.5±0.7 |
| Intel sparse expansion | 468±6 | 45.0±0.3 | 92.3±0.7 |

The existing required-byte precheck already rejected inputs with
no `a` in 0.33 µs on AMD and 0.60 µs on Intel for capture search.
Even one `a` could force a full reverse scan. Filtering candidate
ends after two empty frontiers brings sparse capture throughput to
16.3 GB/s on AMD and 14.4 GB/s on Intel in this cache-resident case.
The extra checks cost about 4% and 11% for dense spans respectively.
An earlier version probing even isolated gaps cost about 16% on Intel.
Dense captures cost about 2% more with the final filter, and expansion
still copies and hashes all unmatched bytes. These results depend on
the actual literals and spacing.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.55 / 2.94 | 91,628 / 202,457 | 14,336 / 12,032 |
| Intel | 6.67 / 7.30 | 93,613 / 208,599 | 21,776 / 13,772 |

Construction took 242±14 vs 215±2 ns on AMD and 235±2 vs 437±3 ns
on Intel for Kiln vs Boost. For allocation checks retain only lengths
17 and 257, one sample and no warmup. One and two repetitions of all
operations, including construction, gave 493 and 902 aligned allocations
on both hosts in both versions. The prepass reuses the visit table
and stack. Raw outputs are in `profiling/F232/{amd,intel}/trial1/`
and `trial3/`, with paired runs in each `paired2/` subdirectory.
