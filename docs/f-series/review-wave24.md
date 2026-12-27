# F093–F096 · Application options

[API and grammar](../program-options.md) · [Boost setup](../references.md#boostprogramoptions) · [Driver](../../benchmarks/program_options.mojo)

## Ordering and ownership

The pinned standard library supplies `Dict`, `List`, string spans
and optional values. Use separate dictionaries for long names and
single-byte aliases. Both point into a declaration list. Insert only
after checking the declaration and both keys. A sticky argument
advances one ASCII alias at a time until its first value-taking
option, so a suffix begins at a UTF-8 boundary even for a non-ASCII
value. Reuse Kiln's line reader for CR, LF and CRLF and its field
converters for typed reads.

A resolution slot records the first explicit source of a scalar.
An occurrence at that same priority is a duplicate. All later
sources lose. Composing slots append in input order. A negative
source index marks no explicit value, so a single final traversal
can apply defaults or report a missing requirement. All work is
local until return, including failed parses and failed resolution.
Neither failure alters the declarations.

Native checks include a shifted argument span, 99 sticky groups,
129 inputs shared with the INI dictionary reader, physical line
numbers after errors and all 256 masks of eight candidate sources.
They exercise missing values, invalid schema updates, incompatible
sources, copy independence, repeated entries, empty defaults and
conversion failures.

## External comparison

The two drivers generated 1,024 combinations of flags, attached and
separate values, positional arguments, sections and priorities. All
61,302 lines of normalized records, values, counts, default status
and positional output matched. Only the common grammar was compared.
Kiln restricts names, always rejects unregistered options, reserves
option-looking tokens after a pending value and reports positions
in the borrowed input. The Boost adapter maps positionals to one
declared vector. Kiln keeps them in encounter order separately.
The Boost config stream sees LF endings in this comparison. Kiln
also tests CR and CRLF.

## Measurements

Use Mojo 1.3.0 (`421b1046`), default release build, and g++ 13.3
C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` on
one pinned Threadripper PRO 9955WX logical CPU. Use input group
63 at n = 7, 37 and 193, two warmups and seven measurements in
three processes with max(2,16384//n) repetitions per sample.
All 504 checksums agreed. Below are medians ± MAD in ns per call.

| Operation | n | Kiln | Boost |
|---|---:|---:|---:|
| Declare n long names | 7 | 292 ± 1 | 782 ± 7 |
| Declare n long names | 193 | 7,567 ± 20 | 29,450 ± 70 |
| Parse arguments | 7 | 241 ± 1 | 5,630 ± 18 |
| Parse arguments | 193 | 3,225 ± 9 | 179,887 ± 298 |
| Parse settings | 7 | 1,177 ± 6 | 3,740 ± 10 |
| Parse settings | 193 | 24,807 ± 55 | 49,459 ± 80 |
| Resolve and read | 7 | 525 ± 2 | 4,325 ± 11 |
| Resolve and read | 193 | 4,254 ± 17 | 80,648 ± 284 |

Prebuild inputs and, except for declaration timing, the schema.
Parsing includes allocating output and summing value lengths.
Resolution uses prebuilt sources, validates a typed count and
consumes the combined list lengths. Boost includes an input
string stream for configuration and supports additional style,
type and notification machinery. The timings apply to these
specific operations. The native benchmark text was 120,143 bytes.

## Integration

Eight source tasks took 5.6 seconds with four workers. Eight
package clients took 5.2 seconds with five workers. Formatting
left 1,332 files unchanged. The package measured 5,036,833 bytes.
The lock stayed unchanged.

AMD passed 392 test runners and 390 examples. The 389 summaries
reported 1,900 cases, alongside three assertion programs. Generic
x86-64 ran all eleven focused cases. All eight clients and the
benchmark compiled for generic Linux AArch64. Intel and ARM
execution are pending.
