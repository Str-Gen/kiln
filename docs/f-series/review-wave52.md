# F205–F208 · Graph augmentation and clustering

[Augmentation](../graph-augmentation.md) · [Clustering](../betweenness-clustering.md) · [Tree sampling](../random-spanning-tree.md) · [Reference cases](../references.md#boostgraph-augmentation-and-clustering)

## Correctness

- F205 reduces the component count by exactly one per added link.
  Exhaustive simple graphs, interleaved components, loops and parallel
  edges check label independence. All 33,868 Boost rows matched.
- F206 uses the current rotation at each cut. Tests recompute faces
  and remove vertices to check connectivity, including adjacent cuts
  and loops separating branches. For 46,234 trees, augmented edge
  counts, articulation counts, connectivity and planarity agreed with
  Boost. Bypass endpoints may differ. Tests check the updated rotation
  independently.
- F207 recomputes edge scores after each removal. An independent
  shortest-path counting model checks multigraphs, ties resolved by
  original ID, disconnected graphs and stop traces.
  All 5,120 Boost traces matched with scores rounded to nine decimals.
- F208 checks that each parent edge joins its child to a chain ending
  at the root. All 3,640 MT19937 parent arrays and draw counts matched
  Boost. Replay, exhausted budgets and rejection sampling have separate
  native coverage. The triangle frequency check is a smoke test.
  Truncation can bias the distribution of completed trees.

The [frozen checks](verification.md) at `d5fadf0` passed on AMD with
1,428 exports, 704 test runners (3,041 tests), 702 examples, ten
package and export checks, 37 portability jobs and 266 optimized
benchmark builds. Intel passed the four focused pairs, build and
packaged examples. Local logs are under `profiling/blue0/dec29/w52/`.

## End-to-end operation costs

The [driver](../../benchmarks/graph_augmentation.mojo) at `5428677`
uses this [procedure](../references.md#graph-timing-panel). All
18 shared cases and eight additional planar cases produced stable
checksums across both CPUs. Inputs are ready before timing. Boost
has adjacency lists and Kiln takes edge lists, so graph preparation
costs differ inside the timed API calls. The planar operation returns
a new embedding. Boost only adds edges.

Microseconds per call, median ± MAD.

| Input | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Connect 4,097 isolates | 12.2 ± 0.45 | 106 ± 1.4 | 14.7 ± 0.23 | 115 ± 1.8 |
| Three chains, 4,097 vertices | 155 ± 5.4 | 58.4 ± 0.42 | 141 ± 1.9 | 108 ± 2.0 |
| Connected path, 4,097 vertices | 158 ± 4.3 | 72.8 ± 0.18 | 133 ± 2.2 | 113 ± 2.0 |
| Augment a path, 4,097 vertices | 670 ± 16 | — | 620 ± 6.3 | — |
| Augment a star, 4,097 vertices | 482 ± 0.63 | — | 504 ± 6.6 | — |
| Two cuts on a 257-vertex path | 1,028 ± 1.5 | 1,026 ± 2.7 | 1,037 ± 5.6 | 1,002 ± 28 |
| Sample a 257-vertex cycle | 215 ± 0.51 | 192 ± 2.1 | 224 ± 1.3 | 256 ± 1.8 |

On the seven-vertex cycle sampling took 945 ± 14 ns on AMD and
832 ± 2.8 ns on Intel, versus 252 ± 1.9 and 334 ± 20 ns in Boost.
Construction costs matter for small graphs. The scalar loops follow
dependent graph links, update ordered rotations or consume random
words in sequence. These cases do not justify a SIMD or parallel API.

| Machine and driver | Build s | Build peak KiB | Text bytes | Run peak KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.87 | 349788 | 124505 | 14336 |
| AMD Boost | 1.78 | 468576 | 38371 | 12032 |
| Intel Mojo | 7.60 | 349436 | 128648 | 21812 |
| Intel Boost | 2.07 | 554792 | 41777 | 13700 |

For separate allocation checks on both CPUs restrict the driver to n = 65
and one sample, with one and then two repetitions. The aligned
allocation counts on each CPU were 5,250 and 7,048. The extra pass through the
seven cases therefore requested 1,798 allocations, including temporary
graph storage and results. The full timing workloads were run separately.
See `profiling/F205/{amd,intel}/trial1/` locally.
