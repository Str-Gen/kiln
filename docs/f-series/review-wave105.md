# F417–F420 · Numeric IP prefixes

[Contract](../ip-network.md) · [Controls](../references.md#numeric-ip-prefixes) · [Verification](verification.md)

Construction masks host bits once. A subnet must be strictly
longer and begin with the same bits. The endpoints include every
address covered by the prefix, even when both endpoints coincide.
A shared layout policy selects the address type and bit width.
The IPv6 SIMD path compares two 64-bit halves in memory order.
Applying the same byte permutation to both sides preserves AND
and equality. This avoids reversing every lane in the hot loop.

The Boost.Asio composition agreed on 8,448 IPv4 cases, 8,256
IPv6 cases, 16,704 formatted and reparsed prefixes and 8,772
batches. For IPv6 spelling the control uses Boost.URL. Native
fixtures also exercise malformed lengths, short destinations,
zero and full masks, shifted spans and every tail size.

At `01ebe36` AMD checked 1,627 exports and passed 916 test
leaves with 3,748 reported cases, 914 examples, ten package
and export jobs and 139 portability checks. All 321 drivers
built. The revised IPv6 loop at `ec110a6` passed the same
8,772 comparisons, the focused suite, packaged clients, generic
x86-64, address sanitization and both ARM object checks.

## Membership measurements

The [prefix procedure](../references.md#prefix-membership-timing-procedure)
gave matching checksums for all 96 cells per CPU. The table shows
medians ± MAD for widths 1 / 4 / 16 / Asio after the change,
in µs for 65,539 addresses and ns for seven. Modes 0 and 1
count IPv4 and IPv6 matches. Modes 2 and 3 write the flags.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 65539 | 17.3±0.015 / 7.57±0.005 / 5.04±0.0055 / 1.95±0.015 | 17.4±0.12 / 10.5±0.38 / 7.75±0.91 / 6.06±0.23 |
| 1 65539 | 17.6±0.14 / 13.8±0.041 / 14.9±0.095 / 300±0.51 | 21.9±0.21 / 20.6±0.42 / 27.7±0.34 / 73.1±2.9 |
| 2 65539 | 14.1±0.01 / 6.29±0.01 / 4.71±0.005 / 38.7±1.1 | 12.5±0.039 / 7.44±0.077 / 6.11±0.035 / 44.4±2.8 |
| 3 65539 | 16.6±0.04 / 12.8±0.03 / 13.1±0.065 / 297±0.54 | 22.8±0.16 / 15.8±0.23 / 22.7±0.068 / 72.3±0.53 |
| 0 7 | 1.92±0.0023 / 2.23±0.0043 / 2.74±0.0023 / 5.78±1.1 | 5.23±0.017 / 6.15±0.0026 / 7.29±0.0049 / 5.58±0.009 |
| 1 7 | 1.91±0.0023 / 1.79±0.0019 / 5.07±0.0043 / 31.9±0.017 | 5.36±0.29 / 6.15±0.0045 / 14.4±0.045 / 17.9±0.086 |
| 2 7 | 2.88±0.0021 / 3.95±0.0064 / 4.71±0.0043 / 4.58±0.019 | 8.01±0.66 / 9.71±0.14 / 10.7±0.69 / 16±0.1 |
| 3 7 | 9.96±0.18 / 5.67±0.0021 / 6.63±0.0043 / 32.5±0.011 | 6.55±0.049 / 13.2±0.67 / 12.7±0.75 / 25±0.32 |

For the change itself, alternate the two native binaries in
four fresh process pairs. Discard pair zero and retain seven
post-warmup samples per process. On AMD at width four and 65,539
IPv6 addresses, counting fell from 36.73 ± 0.03 to 13.79 ± 0.05 µs.
Writing fell from 35.93 ± 0.02 to 12.83 ± 0.04 µs. The same
paired Intel counts fell from 45.22 ± 0.44 to 20.16 ± 0.02 µs
and writes from 41.06 ± 0.35 to 15.39 ± 0.12 µs. The revised
width four beat scalar at this size on both hosts. On Intel,
width 16 still lost to scalar for large IPv6 counts. Short
batches favor different widths. Asio was fastest for large
IPv4 counts. On each CPU the reduced runs used 44 aligned
allocations at both repetition counts including setup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.37 | 341700 | 96260 | 12544 |
| AMD Boost | 0.93 | 226316 | 48496 | 12032 |
| Intel Mojo | 6.59 | 349540 | 96789 | 19456 |
| Intel Boost | 1.86 | 246460 | 44724 | 13780 |
