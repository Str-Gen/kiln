# F337–F340 · JSON Patch

[Contract](../json-patch.md) · [Boost.JSON controls](../references.md#json-patch-comparisons) · [Verification](verification.md)

## Equality and wire format

Equality uses decoded keys and decimal digits. A signed carry over
exponent columns avoids rounding and avoids constructing an integer
as large as the exponent. The test operation can guard later edits
in an atomic plan. The wire reader returns detached operations. The
writer shares its bounded quoting code with the property JSON writer.

Boost agreed on 63,504 shared equality cases, 8,320 pointer tests,
14,560 plan results and 2,056 encoded plans. The patch controls
compose existing JSON operations. The native suite separately
covers ambiguous members, equivalent decimal spellings, 30,000-digit
exponents, exact error locations and output capacity limits.

AMD at `762ae50` passed 1,576 export checks, 836 runners with 3,496
cases, 834 examples, ten package and export checks, 104 portability
jobs and 301 optimized drivers. Intel passed the focused suites,
examples, package builds and package clients. See
`profiling/blue0/dec29/w85`.

## Comparison, guards and plan conversion

The [procedure](../references.md#json-patch-timing-procedure)
gave matching checksums on both CPUs for 64 variants over 20 mode
and size pairs. Values are median ± MAD in µs over 21 samples at
n = 4,099. The first three rows show Mojo then Boost. Encoding
rows show widths 1, 16, 32, 64 then Boost.

| Workload | AMD | Intel |
|---|---|---|
| Object equality | 122±0.69 / 131±2.7 | 223±30 / 119±0.75 |
| Guards and copy | 528±2.2 / 299±4.1 | 607±43 / 245±1.5 |
| Decode guards | 1690±29 / 603±6.4 | 2130±51 / 531±14 |
| Plain paths | 627±5.5 / 199±0.95 / 204±1.5 / 195±1.4 / 842±1.8 | 616±4.3 / 239±1.9 / 235±2.2 / 232±1.4 / 1190±7.8 |
| Frequent quotes | 635±3.7 / 657±7 / 686±0.94 / 758±7.8 / 1060±7.2 | 633±5 / 800±31 / 817±5.9 / 927±5.3 / 1350±2.5 |

Native decoding into detached command documents cost more than
the Boost guard vector. Encoding long plain paths benefited from
wide scans. Dense escapes favored the scalar path on both hosts.
Boost builds the array representation during encoding, whereas
the native writer can emit the plan directly. The observations
apply to these plan representations and include result destruction.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 4.91 | 411868 | 208679 | 35072 |
| AMD Boost | 5.53 | 464792 | 438524 | 12032 |
| Intel Mojo | 9.82 | 443792 | 209498 | 42724 |
| Intel Boost | 14.60 | 520392 | 461536 | 13788 |

Both hosts recorded 896 and 1,243 aligned allocations at one and
two repetitions of the reduced native run. Raw data is under
`profiling/F340/{amd,intel}/trial1`.
