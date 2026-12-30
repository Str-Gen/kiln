# F413–F416 · Incremental Base64

[Contract](../base64.md) · [Controls](../references.md#incremental-base64) · [Verification](verification.md)

A call drains pending output before accepting the next group.
Every incomplete group stays in the stream until more input
arrives or finish validates it. The SIMD path only commits
complete blocks. Padding or an invalid symbol restarts that
block in the scalar decoder, preserving the absolute error offset,
bytes already delivered and the unread suffix.

The pinned stdlib covers standard whole messages. The Beast
detail helper agreed on 2,064 messages each for standard encoding,
standard decoding and translated URL-safe round trips. Both
scalar and width-16 passes matched all 4,128 unpadded combinations.
Independent tests cover progress, bad padding, nonzero discarded
bits, invalid lanes and short destinations.

At `c0c05a3` both hosts passed the locked suite of 912 test
runners with 3,740 reported cases and 910 examples. Each checked
1,624 distinct exports and passed ten package and export jobs.
AMD also passed 137 portability checks and compiled 320 optimized
drivers. Intel formatted 2,916 files without changes.

## Measured conversions

All 120 cells per CPU agreed on valid messages under the
[Base64 procedure](../references.md#base64-timing-procedure).
Values are medians ± MAD at widths 1 / 8 / 16 / Beast, in µs
for 65,539 bytes and ns otherwise. Modes 0 and 1 encode and
decode padded standard input. Modes 2 and 3 do the same for
the unpadded URL alphabet, including translation in the control.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 65539 | 82.1±0.24 / 3.67±0.005 / 1.96±0.005 / 25.5±0.01 | 77.6±0.25 / 10.5±0.0045 / 5.28±0.019 / 35.4±6.5 |
| 1 65539 | 172±0.14 / 4.07±0.005 / 2.26±0.01 / 49.9±0.16 | 169±0.45 / 6.37±0.027 / 6.56±0.034 / 63.8±6.1 |
| 2 65539 | 81.2±0.045 / 3.66±0.005 / 1.96±0.005 / 26.3±0.015 | 81.2±0.11 / 10.5±0.01 / 5.24±0.013 / 102±7.7 |
| 3 65539 | 172±0.12 / 4.07±0.0055 / 2.25±0.01 / 56.8±0.07 | 171±0.19 / 6.35±0.022 / 6.5±0.018 / 48.8±2.5 |
| 0 23 | 27.3±0.2 / 31.8±0.42 / 31.2±0.084 / 10.9±0.028 | 34±0.084 / 76.8±0.42 / 59±0.11 / 16.8±1.8 |
| 1 49 | 143±0.12 / 14.9±0.06 / 14.1±0.11 / 46.5±0.066 | 133±0.31 / 15.2±0.11 / 15.1±0.23 / 74.8±9.4 |

Long inputs amortize block setup. At 23 bytes the encoder
cannot fill a single 16-group block, and scalar is cheaper than
width 16 on both machines. The best group size depends on the
CPU. For the long URL decode Intel
favored eight groups while AMD favored sixteen. The reduced
runs recorded 48 aligned allocations on each CPU at both
repetition counts, including buffer setup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.66 | 381420 | 131020 | 12032 |
| AMD Boost | 0.76 | 182416 | 35689 | 11776 |
| Intel Mojo | 7.29 | 401724 | 132467 | 19496 |
| Intel Boost | 1.50 | 206620 | 28179 | 13792 |
