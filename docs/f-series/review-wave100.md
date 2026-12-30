# F397–F400 · Cartesian products

[Contract](../cartesian.md) · [Controls](../references.md#cartesian-views) · [Verification](verification.md)

Borrow every factor with its own origin. A row is a coordinate
in a checked product size, with the rightmost axis varying fastest.
The product is zero whenever any factor is empty, even if a partial
product would overflow. Only a valid row can reach division or
remainder. Independent nested loops, move-only borrows, negative
strides, extreme sizes and invalidation probes cover these rules.
The Boost composition agreed on 1,089 pair shapes, 278,784 position
checks, 1,331 triple shapes and 155,232 pages.

A common page loop advances in complete inner runs, starting
anywhere and stopping at output capacity. A compile-time function
parameter selects full groups or the scalar tail using the same
captured inputs. This avoids separate partially specialized
closures on Mojo 1.3. Widths 1 through 64 in powers of two
cover short outputs, boundaries and misaligned windows.

AMD at `cb489d9` passed 1,613 exports, 896 runners with 3,691
cases, 894 examples, ten package and export checks, 134 portability
jobs and 316 optimized drivers. Intel passed the focused tests,
examples, builds and clients.

## Measured pages

The [procedure](../references.md#cartesian-page-timing-procedure)
gave 140 timing cells per CPU with matching checksums. Entries
show median ± MAD at widths 1 / 8 / 16 / 64 / Boost, in µs for
inner length 4,099 and ns for length 7. Pairs have seven outer
rows and triples have 21. Mode 2 fills a short page.

| Mode and length | AMD | Intel |
|---|---|---|
| 0 4099 | 11.9±0.015 / 2.72±0.015 / 1.13±0.015 / 0.977±0.02 / 32.4±0.18 | 8.71±0.021 / 2.1±0.018 / 3.3±0.037 / 2.3±0.011 / 39±3.7 |
| 1 4099 | 11.9±0.02 / 2.64±0.015 / 1.9±0.02 / 1.75±0.035 / 32.9±0.01 | 8.76±0.084 / 2.97±0.015 / 3.92±0.041 / 2.49±0.017 / 36±0.064 |
| 2 4099 | 1.72±0.0043 / 0.26±0.0027 / 0.155±0.0016 / 0.127±0.0029 / 4.79±0.051 | 1.15±0.0031 / 0.309±0.00043 / 0.212±0.0034 / 0.218±0.0011 / 5.03±0.01 |
| 3 4099 | 136±0.075 / 6.91±0.05 / 5.09±0.025 / 3.45±0.029 / 123±0.055 | 142±0.13 / 9.2±0.038 / 14.5±0.13 / 9.97±0.064 / 133±0.29 |
| 4 4099 | 136±0.14 / 9.43±0.08 / 6.79±0.035 / 5.83±0.066 / 131±0.07 | 142±0.066 / 11.6±0.04 / 20.9±1.3 / 13.1±0.092 / 142±0.42 |
| 0 7 | 31.7±0.075 / 33±0.031 / 33.4±0.045 / 32.6±0.045 / 55.4±0.21 | 75.9±1.8 / 73.2±8.2 / 82.5±7.6 / 72.8±8.6 / 135±11 |

For the large contiguous triple page width 64 took 3.45 µs on
AMD and width 8 took 9.2 µs on Intel. The scalar triple loop
trailed Boost in that case. Short rows can leave no full group
and the wider instantiations increase binary size. Width stays
explicit. Both allocation runs reported 600 aligned calls on
each host including setup, unchanged when doubling repetitions.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.13 | 350584 | 90280 | 12032 |
| AMD Boost | 0.60 | 224872 | 7097 | 12032 |
| Intel Mojo | 6.11 | 372832 | 95335 | 19400 |
| Intel Boost | 1.09 | 277904 | 6571 | 13784 |
