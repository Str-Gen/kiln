# F329–F332 · Command-line styles and callbacks

[Contract](../program-options.md#f329--named-positional-arguments) · [Boost.ProgramOptions controls](../references.md#program-options-extensions) · [Verification](verification.md)

## Resolution and delivery

Positional bindings count occurrences using bounded runs. The parser
distinguishes absence, a bare option with an implicit value and an
explicit supplied value. Long name guessing prioritizes an exact
match. An ambiguous prefix raises. A typed callback batch prepares
one list per binding using the converter's associated output type.
Only after all conversions succeed can the first callback run.

The controls agreed on 6,144 positional cases, all 4,096 implicit
token streams, 6,912 style cases and 1,920 notification traces.
On the implicit corpus, resolution agreed on 1,380 accepted and
2,212 rejected inputs. In 504 cases Boost accepted a repeated
scalar ending with a bare occurrence. Kiln rejects it consistently
with the [original rule](../program-options.md). Native tests
also check converter and callback order and a compile-time rejection
for the wrong callback argument type.

AMD at `e966945` passed 1,558 export checks, 828 runners with 3,466
cases, 826 examples, ten package and export checks, 103 portability
jobs and 299 optimized drivers. Intel passed the focused suites,
examples, package builds and package clients. See
`profiling/blue0/dec29/w83`.

## Parsing and complete notification

The [procedure](../references.md#option-style-timing-procedure)
keeps the input and declaration setup outside timing. All 40
variants agreed on checksums across hosts for 16 operation and
length pairs. Below are medians ± MAD in µs over 21 samples.
Parsing columns show native then Boost. Complete runs show
conversion widths 1, 16, 32 then Boost, including resolution
and the callback.

| Workload | AMD | Intel |
|---|---|---|
| Exact, 2,049 | 66.0±0.36 / 3406±3.9 | 82.2±0.74 / 3290±33 |
| Guess, 2,049 | 53.3±0.20 / 3580±11 | 68.2±0.54 / 3530±68 |
| Slash, 2,049 | 23.6±0.14 / 3949±4.7 | 27.2±0.41 / 3270±190 |
| Complete, 17 | 1.05±0.005 / 1.01±0.010 / 1.01±0.010 / 7.12±0.019 | 1.09±0.016 / 1.12±0.033 / 1.09±0.019 / 6.86±0.019 |
| Complete, 2,049 | 89.4±0.38 / 90.2±0.31 / 90.7±0.23 / 3589±5.7 | 110±0.64 / 111±0.73 / 110±0.77 / 3515±84 |

These are repeated occurrences of one small integer option in a
two-entry schema. The slash spelling is shortest. Wider converters
gave no consistent improvement for these short values. Boost retains
richer per-option metadata and builds a parser from the argument
vector on each call. The large gap on long argument lists does
not predict the cost of a typical mixed command line.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.73 | 350768 | 124060 | 12288 |
| AMD Boost | 1.42 | 276604 | 345091 | 11776 |
| Intel Mojo | 7.34 | 343768 | 124606 | 19596 |
| Intel Boost | 3.10 | 307760 | 350675 | 13792 |

Boost build costs exclude the separately compiled static library.
Both hosts recorded 116 and 188 aligned allocations in the reduced
native runs with one and two repetitions, respectively. Raw data is
under `profiling/F332/{amd,intel}/trial1`.
