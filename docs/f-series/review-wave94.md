# F373–F376 · Environment pairs, argument splitting and help

[Contract](../program-options.md#f373--environment-options-by-prefix) · [Boost.ProgramOptions controls](../references.md#environment-command-splitting-and-help-controls) · [Verification](verification.md)

## Observable behavior

Both environment forms consume explicit input in order. The
external control redirects the environment iterator to synthetic
entries for this executable alone. Neither implementation reads
user settings. All 32,768 prefix traces and 32,768 mapping traces
agreed. A present empty String in an Optional is a skip too.
Testing the Optional alone would retain an empty name. A failing
mapper stops before the next pair and returns no partial source.

The default splitter preserves empty quoted arguments and checks
matching delimiters. The toggle policy shares Boost's single quote
state and drops empty output words. All 299,593 toggle cases agreed,
including errors. Native tests exercise both policies across seven
widths. Grouped scans retain delimiter positions for subsequent
tokens and handle the last incomplete group separately.

The description layout counts Unicode code points and keeps labels
intact. The first ASCII comparison exposed a one-column difference
because Boost reserves the last byte of a line. With equal usable
widths all 4,608 common layouts agreed. The Unicode and very
narrow layout checks use independent native expectations.

AMD passed 1,601 exports, 872 test runners with 3,611 cases,
870 examples, ten package and export checks, 126 portability jobs
and 310 optimized driver builds at `4f19c3c`. Intel passed focused
tests, examples, builds and package clients.

## Costs

The [input procedure](../references.md#option-source-timing-procedure)
keeps schemas and inputs outside timing. At 4,099 items these are
median ± MAD in µs over 21 measured samples.

| Operation | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---:|---:|---:|---:|
| Prefix | 170±0.26 | 363±1.3 | 205±0.63 | 366±2.1 |
| Mapped | 77.6±0.39 | 358±1.1 | 84.1±1.5 | 373±3 |
| Short words, scalar | 107±0.07 | 99.4±2.8 | 128±3.8 | 140±0.91 |
| Short words, width 16 | 98.8±0.09 | 99.4±2.8 | 117±2.5 | 140±0.91 |
| Long words, scalar | 401±0.92 | 857±21 | 436±2.4 | 987±3.5 |
| Long words, width 16 | 325±0.61 | 857±21 | 341±1.1 | 987±3.5 |
| Help | 279±1.1 | 825±2.1 | 304±3.5 | 890±3.3 |

Boost splits each environment entry and uses a separate exact
lookup for validation. Mojo starts with name and value pairs.
The short-word control on AMD slightly beat native scalar.
Wider scans had the clearest benefit for long quoted words.
Width one stays the default. All 88 variants agreed on the
20 mode and size checksums.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.78 | 357864 | 143279 | 15360 |
| AMD Boost | 1.40 | 275976 | 455571 | 12032 |
| Intel Mojo | 7.23 | 369812 | 143410 | 23756 |
| Intel Boost | 2.93 | 307848 | 446701 | 13784 |

Boost build times cover the driver and link against the prebuilt
library. Reduced runs recorded 786 and 1,491 aligned calls in
Mojo on each CPU. See `profiling/F376/{amd,intel}/trial1` and
`profiling/blue0/dec29/w94`.
