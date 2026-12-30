# F237–F240 · URI component setters

[Editor contract](../uri-editor.md) · [Boost cases](../references.md#boosturl-component-edits) · [Verification](verification.md)

## Checking spelling and boundaries

Each setter validates before publishing its new component. Native
tests reparse the result and distinguish an absent delimiter from
a present empty field. They check malformed escapes, delimiter
injection, paths that could introduce a scheme or authority, and
whether independent snapshots survive failed changes.

- F237 matched all 46,810 scheme trials with Boost.URL. On a
  separate dot-segment probe Boost removed an initial `./` from
  `./ab` and `./first:colon` when adding the scheme. Kiln retains
  it to keep path spelling stable.
- F238 matched 3,750 authority trials including removal, user info,
  port spelling and bracketed hosts.
- F239 matched 6,000 encoded path cases and 3,840 single raw bytes.
- F240 matched 6,000 encoded queries. For raw data, 3,810 of 3,840
  encoded spellings agreed. Kiln escapes both square brackets to
  satisfy the URIView grammar. All 3,840 decoded bytes agreed.

At `0204f55`, AMD passed 1,457 unique exports, 736 runners
(3,156 tests), 734 examples, ten package and export checks, 52
portability jobs and 275 optimized drivers. Intel passed the four
new pairs plus the path and query editor pairs, build and packaged
examples. See `profiling/blue0/dec29/w60/`.

## Cost of validation and copying

Run the [driver](../../benchmarks/uri_editor.mojo) with the
[timing procedure](../references.md#uri-editor-timing-procedure).
Each cell shows median ± MAD microseconds per operation at 65,539
input bytes per field. Rows use plain ASCII except for the last.
All widths and both Boost programs agreed on every checksum.

| Work | AMD scalar / 64 / Boost | Intel scalar / 64 / Boost |
|---|---:|---:|
| Parse | 74.5±0.77 / 49.9±0.4 / 65.5±0.1 | 91.4±0.29 / 61.8±0.21 / 46.3±1.5 |
| Set path | 22.5±0.05 / 12.6±0.05 / 73.2±0.04 | 28.6±0.04 / 13.2±0.05 / 77.5±1.3 |
| Set query | 22.6±0.2 / 8.78±0.48 / 72.7±0.03 | 28.0±0.12 / 13.7±0.03 / 75.2±0.37 |
| Build and render | 46.8±0.56 / 23.2±0.51 / 171±0.43 | 59.9±0.31 / 30.3±0.12 / 196±3.6 |
| Set escaped query | 22.8±0.03 / 8.63±0.18 / 70.6±0.03 | 33.6±0.73 / 13.7±0.07 / 83.8±0.31 |

At width 64, setting the long plain query processed about 7.5 GB/s
on AMD and 4.8 GB/s on Intel. The per-group checks can be expensive
at narrow widths. Width four took 113±0.17 and 115±0.1 µs on that
same input. At seven bytes, scalar / 64 / Boost query costs were
27.1±0.94 / 25.9±0.09 / 17.9±0.02 ns on AMD and
147±46 / 68.2±0.1 / 30±1.9 ns on Intel. The high spread of the small
Intel scalar samples limits conclusions there. The default stays
scalar and no single width wins for all workloads.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.99 / 1.92 | 160,490 / 113,017 | 12,288 / 12,032 |
| Intel | 7.91 / 4.90 | 152,738 / 129,919 | 19,724 / 13,768 |

For allocation checks keep sizes through 4,099, one sample and no
warmup. One and two repetitions yielded 950 and 1,358 Mojo aligned
allocations on each host. The difference is 408 per complete set
of parse, edit and render operations over those sizes, patterns and
widths. See `profiling/F240/{amd,intel}/trial1/`.
