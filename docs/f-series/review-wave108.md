# F429–F431 · Windows filename views

[Contract](../windows-path.md#f429--filename) · [Controls](../references.md#windows-filename-controls) · [Verification](verification.md)

This is a partial wave. F432, replacing an extension, remains
the next operation in the [queue](../../prompts/f-persistent.md).

The reverse scan stops at the relative boundary. It cannot
split a drive, UNC share or UTF-8 code point because both
separators are ASCII and the root parser has already located
the first relative byte. Filename and parent report different
slices for trailing separators. The shared POSIX and Windows
dot search excludes the first byte and preserves dot-dot.
Every result borrows from the original owner.

All three controls agreed with Boost.Filesystem v4 on 16,875
spellings each. This is a lexical Windows configuration on
Linux. The comparison uses ASCII and performs no filesystem
operations. Native tests also cover Unicode, comparison with
the pinned path helpers where semantics match, direct addresses
and all seven widths. The POSIX path suite passed after extracting
the common dot search.

At `1c65448` the full AMD build checked 1,635 exports, 927 test
leaves with 3,776 reported cases and 925 examples. All 32 package
and export jobs, 207 portability checks and 324 optimized driver
builds passed. This run checked the last fifteen pairs against
the package, including the revised IPv6 loop.

## View measurements

At `1c65448` the [leaf procedure](../references.md#windows-leaf-timing-procedure)
gave matching checksums for all 60 cells per CPU. Values are medians
± MAD in ns at widths 1 / 32 / 64 / Boost. Modes 0, 1 and 2
read the filename, the parent or both stem and extension.
Here n is the length of each repeated run in the final name.
The filename has 2n + 6 ASCII bytes.

| Mode and n | AMD | Intel |
|---|---|---|
| 0 4099 | 1.64e+03±3.8 / 88.9±1.2 / 51.4±0.12 / 1.78e+03±6.3 | 1.7e+03±13 / 67.6±0.88 / 60.6±0.38 / 1.33e+03±3.1 |
| 1 4099 | 1.65e+03±7.5 / 90.1±1.2 / 53.9±0.12 / 1.6e+03±2.6 | 1.69e+03±23 / 70.4±1 / 62.4±0.88 / 990±5.5 |
| 2 4099 | 4.86e+03±8.8 / 227±1.2 / 140±1.1 / 9.9e+03±31 | 5.51e+03±27 / 183±2.1 / 177±1.2 / 6.09e+03±15 |
| 0 17 | 11.9±0.0052 / 4.89±0.01 / 11.4±0.01 / 16.2±0.22 | 18.3±0.3 / 4.33±0.0073 / 18.4±0.68 / 10.6±0.014 |
| 1 17 | 13±0.0099 / 7.09±0.011 / 13.2±0.01 / 19.2±0.2 | 19.5±0.64 / 5.68±0.031 / 20.7±0.41 / 13.6±0.011 |
| 2 17 | 33.4±0.016 / 15.2±0.094 / 34.1±0.021 / 83.4±2.3 | 46.3±3.1 / 13±0.052 / 50.1±0.86 / 76.1±0.17 |

At n = 17 the entire name fits below 64 bytes. Width 32 can
use a complete block and outperformed width 64 for all three
queries on both hosts. At n = 4,099 the gap between widths 32
and 64 was much smaller on Intel than on AMD. Both machines
recorded 15 aligned allocations at each repetition count,
including setup. The control returns owned wide paths, so its
time includes different representation and copy costs.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.86 | 338288 | 71448 | 12032 |
| AMD Boost | 1.16 | 231392 | 18638 | 12032 |
| Intel Mojo | 4.90 | 344020 | 71727 | 17288 |
| Intel Boost | 4.27 | 294536 | 35400 | 13788 |
