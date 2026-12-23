# Horizon waves 29–32 · Working memory

[Verification and comparison protocol](horizon.md)

The table gives the minimum and maximum peak resident set size
in KiB across three fresh AMD processes per fixture. Each used
the same final D128 package, compiled offline with Mojo 1.3.0
(421b1046), and the same standalone native Mojo consumer built
with `-O3 --fp-mode contract=off -I build`. The process includes
the Mojo runtime, input lists, temporary allocations and results.
The ranges describe these workloads and include allocator effects.
The individual contract pages give worst-case auxiliary space.

Build `experiments/D128/metrics.mojo` as `study`. Its SHA-256 is
`8cc4d4da8bccc0b0b6221e179c47fbd4a35399fcdad4dcb265bcee57c58609a7`.
Run each row sequentially with
`/usr/bin/time -f %M taskset -c 3 ./study ID`. Pass the ID without
the D prefix, keeping the final d in `128d`. Run the rows in table
order and repeat twice more. Keep input lists and any prebuilt
index live through output. Compare the printed results across all
three passes. The empty control invokes the executable with ID 0
and prints zero. Use its memory range for context without
subtracting it. Use 0-based IDs. Raw data and the exact driver
hash are recorded in `profiling/D128/amd/metrics/` and the local
ledger. Intel peak memory is unverified.

| ID | Input and operation | Peak KiB | Observed result |
|---|---|---:|---|
| 0 | Empty control | 10,752–11,008 | 0 |
| D113 | 256-clique, all (i,j) with j < i in ascending i,j | 13,056–13,568 | 2,763,520 probes, all triangles |
| D114 | Same clique | 13,312–13,568 | Vertex mean and transitivity both 1 |
| D115 | Path with 4,097 vertices in increasing order | 11,776–12,032 | Radius 2,048 and diameter 4,096 |
| D116 | Same path, unordered pairs | 11,264–11,520 | 8,390,656 pairs, total 11,461,636,096 |
| D117 | Left 65,537 and right 65,536 vertices, edges (i,i) and (i+1,i) in increasing i, matching (i,i) | 18,944–19,200 | 0 left, 65,536 right |
| D118 | Directed cycle on 65,537 vertices in increasing order | 16,896–17,664 | 65,537 edges in trail |
| D119 | Same cycle treated as undirected | 21,504–22,016 | 65,537 directed arcs |
| D120 | Same cycle with weight equal to edge ID | 39,424–39,680 | Add 65,536, remove 65,535 |
| D121 | Points (i,0) in increasing order, 65,537 records | 16,128 | IDs 0 and 1 |
| D122 | Same points | 17,408–17,664 | IDs 0 and 65,536 |
| D123 | 65,537 unit squares from (i,0) to (i+1,1) | 30,720 | Perimeter 131,076 |
| D124 | Same points as D121 | 14,080–14,336 | Radius 32,768 with two support IDs |
| D125 | 65,537 points at (0,0), query the origin | 26,624–27,136 | Height 17, 65,537 visits and hits |
| D126 | Same points, k = 8 at the origin | 26,368–26,624 | 65,537 visits, peak 16 pending boxes |
| D127 | Same points, cell width 8, radius zero at the origin | 15,616 | One cell, 65,537 tests and hits |
| D128 | 65,537 rectangles (0,2i) through (32,2i+1) | 20,736 | Peak 65,537 active, zero pairs, 65,537 node tests |
| D128d | 1,025 copies of the closed point box at (0,0) | 35,328–35,584 | Peak 1,025 active, 524,800 pairs, 1,058,819 node tests |

The last two rows separate active-set size from output size.
The second case emits every possible pair, even though its
active set is much smaller. In D126, equal distances require
considering every ID with the current pruning rule. A small
pending heap alone gives no bound on total visits.
