# Blue1 numerical roadmap after E264

Continue the [persistent queue](persistent.md#blue1--24-waves) on
`astra/blue1` after the [eight numerical waves](e-numerics.md).
The [implementation index](../docs/roadmap.md) links completed reviews.
Each row keeps the four IDs in the persistent table. Check the pinned
stdlib, exports and actual Boost headers before assigning a public API.
Record overlap substitutions in the worker checkpoint.

## Wave 67 · Weighted tails

[Boost.Accumulators statistics](https://github.com/boostorg/accumulators/tree/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics)
covers weighted ranks and whole-row means. The existing
[bounded tails](../docs/streaming-tails.md) handle unit weights.
Use independent sorted records, integral mass models and exact
binary-rational boundary checks.

| ID | Contract | Check |
|---|---|---|
| E265 | Bounded weighted lower and upper cuts | Include evicted mass, ignore valid zero weights, distinguish stable ties and missing ranks. |
| E266 | Weighted mean through the selected row | Include the whole crossing weight. Verify cancellation and full-exponent products. |
| E267 | Means of associated variates | Preserve each sample's columns and arrival order across replacements. Check columnwise and relative means. |
| E268 | Coherent interpolation | Include only the requested fraction of the last row. Check exact crossings and agreement under integer expansion. |

## Following priorities

Continue E269–E328 in [table order](persistent.md#blue1--24-waves).
Add detailed contracts here as gaps are checked. When four rows
remain, append eight new four-operation waves, keeping the IDs
unique and prioritizing recurring uses, prerequisites and strong
independent tests.
