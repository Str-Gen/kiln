# F425–F428 · Graphviz ports and document output

[Contract](../read-graphviz.md#f425--port-separators) · [Controls](../references.md#dot-port-controls) · [Verification](verification.md)

Only the name identifies a node. Each edge owns both endpoint
annotations, including both copies of a middle port in a chain.
On a reversed strict repeat the reader swaps the correspondence
before applying explicit changes. A single suffix stays ambiguous
until a layout engine can interpret it. The writer emits each
component separately so that embedded colons never split an ID.

The Boost.Graph tokenizer agreed on 2,048 inputs. The parser
agreed on 2,112 endpoints and 8,192 complete chains. Emitting
from its parsed records gave 8,192 identical documents, checked
again after parsing. The reference composition preserves port
information before Boost converts records to graph properties.
Native tests also cover strict updates, malformed endpoints and
backslash runs that cannot round-trip in quoted IDs.

At `b9b0023` AMD checked 1,635 exports and passed 924 test
runners with 3,770 reported cases, 922 examples, ten package
and export jobs and 141 portability checks. All 323 optimized
drivers built.

## Document measurements

The [port procedure](../references.md#dot-port-timing-procedure)
gave matching checksums for all 80 cells per CPU. Values are medians
± MAD for widths 1 / 32 / 64 / Boost composition, in µs for
4,099 edges and ns for one. Modes 0 and 1 parse and write short
ports, modes 2 and 3 parse and write the longer spelling.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 4099 | 1.17e+03±5.9 / 1.29e+03±11 / 1.18e+03±9.9 / 1.71e+04±20 | 1.08e+03±6.3 / 1.08e+03±4.5 / 1.08e+03±5.5 / 3.14e+04±1.9e+02 |
| 1 4099 | 298±5.4 / 313±3 / 312±2.4 / 127±0.52 | 289±5.4 / 296±3.3 / 297±2.5 / 249±5.8 |
| 2 4099 | 1.6e+03±27 / 1.36e+03±5.3 / 1.26e+03±5.8 / 3.22e+04±40 | 3.18e+03±93 / 2.7e+03±16 / 2.71e+03±19 / 7.04e+04±2.1e+03 |
| 3 4099 | 671±8 / 369±3.3 / 361±4.6 / 562±23 | 1.29e+03±12 / 818±3.6 / 820±6.4 / 916±9.9 |
| 0 1 | 841±13 / 888±3.5 / 883±4.7 / 1.87e+04±37 | 711±17 / 699±5.3 / 706±6.3 / 3.8e+04±8.7e+02 |
| 1 1 | 161±2.3 / 164±1.1 / 164±1.3 / 73.1±0.78 | 163±10 / 161±2.1 / 168±4.1 / 107±14 |
| 2 1 | 947±5 / 904±4.4 / 891±3 / 2.22e+04±65 | 795±5.8 / 729±5.3 / 734±5.3 / 4.73e+04±2.3e+03 |
| 3 1 | 264±1.9 / 194±1.3 / 190±1.5 / 206±2.1 | 250±4.7 / 199±4.3 / 196±1.8 / 303±10 |

Scalar was competitive with every width on short ports.
Extending the port by 256 bytes made wide scanning useful.
For 4,099 long-port edges the width-64 writer took about
54% of scalar time on AMD and 64% on Intel. The C++ composition
wrote short ports faster but parsed both inputs more slowly.
On each CPU the reduced runs used 1,888 and 2,788 aligned
allocations including setup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 5.02 | 386640 | 309769 | 22272 |
| AMD Boost | 4.45 | 605780 | 272160 | 12032 |
| Intel Mojo | 10.09 | 405676 | 309728 | 28132 |
| Intel Boost | 10.14 | 633760 | 277844 | 13788 |
