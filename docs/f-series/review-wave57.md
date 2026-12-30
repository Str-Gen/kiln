# F225–F228 · Traversal adapters

[Contract and invariants](../zip-adapters.md) · [Boost cases](../references.md#boost-zip-and-traversal-adapters) · [Verification](verification.md)

## Checking length, ownership and effects

- F225 pads the shorter input lazily. Test odd offsets, tails, widths
  from one through 64, opposing directions and empty inputs. Compare
  pinned zip over independently padded lists. All 185,185 Boost rows
  matched with joined fill ranges.
- F226 borrows each of three columns separately. Compare the resulting
  mutation against a positional model. Check shortest and equal-length
  policies and reject writes through a read-only column. All 105,625
  Boost rows matched.
- F227 uses one owner shared by read-only cursors. Test copies at every
  position, destruction per record, and the lifetime of references from
  a cursor. All 161,602 Boost rows matched.
- F228 keeps the input position on a failed projection. Test retry,
  explicit skip, maximum labels and move-only values. All 33,540
  Boost rows agreed on both result and effect count.

At `996e6b4`, AMD passed 1,450 unique exports, 724 runners (3,108
tests), 722 examples, ten package and export checks, 51 portability
jobs and 272 optimized drivers. Intel passed the four pairs, existing
indexed view checks, build and packaged examples. Local AMD logs are
under `profiling/blue0/dec29/w57/`.

## Padded zip throughput

The [driver](../../benchmarks/padded_zip.mojo) and
[procedure](../references.md#padded-zip-timing-procedure) measure
production of 1,048,583 values into fresh storage. The Boost adapter
starts with allocated fills. Times are median ± MAD microseconds per
pass. All 200 timing cells per host agreed on consumed results.

| Host and lengths | Pairs | Width 1 | Width 8 | Width 16 | Width 64 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| AMD equal | 800±4 | 598±3 | 196±8 | 141±7 | 115±3 | 899±3 |
| AMD left third | 811±3 | 523±2 | 144±2 | 98±0.6 | 79±1 | 769±3 |
| AMD reversed left, right third | 673±0.5 | 551±8 | 138±2 | 98±1 | 83±0.9 | 694±32 |
| Intel equal | 615±6 | 558±7 | 251±2 | 263±1 | 255±0.8 | 746±2 |
| Intel left third | 543±5 | 471±10 | 205±8 | 211±5 | 202±2 | 643±1 |
| Intel reversed left, right third | 529±1 | 523±5 | 208±3 | 209±1 | 203±2 | 581±0.6 |

Equal-length width 16 on AMD delivered 7.45 billion outputs/s.
Width eight on Intel delivered 4.17 billion. Wider batches gave
smaller gains on Intel, and both machines favored small scalar loops
at seven elements. For example, on AMD widths 1 and 16 took 19.8
and 22.0 ns, respectively. Leave lane width under caller control.
The driver includes all specializations in a single binary.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 2.87 / 0.78 | 70,903 / 8,749 | 34,608 / 20,044 |
| Intel | 5.46 / 1.50 | 75,654 / 8,345 | 46,000 / 20,328 |

Both native runs counted 27,340 aligned allocations across the entire
driver, including setup and fresh outputs. Raw results are under
`profiling/F225/{amd,intel}/trial1/`.
