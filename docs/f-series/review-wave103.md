# F409–F412 · Breadth-first traversal events

[Contract](../bfs-events.md) · [Controls](../references.md#breadth-first-events) · [Verification](verification.md)

The FIFO order fixes discovery depth. A vertex changes from
unseen to gray before it is queued and becomes black after
its last outgoing event. Stopping at a visitor cuts this exact
sequence. A vertex at the depth limit still receives vertex
events without any adjacency access. Store a parent and
outgoing position only at first discovery, so every witness
steps one level closer to the root and even parallel edges
can be distinguished.

Boost.Graph matched 3,072 complete traces, 21,312 stopped
traces, 12,288 depth-limited traces and 12,288 predecessor
results. Native checks include throwing callbacks, unreadable
boundary rows and a 20,000-edge path. At `742d96a` AMD passed
1,619 unique exports, 908 test leaves with 3,727 cases, 906
examples, ten package and export checks, 136 portability jobs
and 319 optimized drivers. The second AMD archive for F321–F412
passed all 186 package and export checks and 664 portability
jobs. Intel passed the focused tests, examples, builds and clients.

## Measured traversals

All 60 cells per CPU agreed under the
[BFS event procedure](../references.md#bfs-event-timing-procedure).
Values are Kiln / Boost medians ± MAD in µs for 65,539 vertices
and ns for seven. Modes stream, collect, cancel, read ordinary
BFS state, read predecessor events and traverse to depth two.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 65539 | 616±6 / 1.03e+03±9.8 | 572±1.9 / 2.17e+03±22 |
| 1 65539 | 1.15e+04±1.4e+02 / 1.65e+04±1.2e+02 | 1.01e+04±1.2e+02 / 2.33e+04±3.6e+02 |
| 2 65539 | 148±1.4 / 299±7.8 | 353±3.9 / 701±70 |
| 3 65539 | 394±5.2 / 546±6.7 | 766±8.3 / 1.22e+03±42 |
| 4 65539 | 428±5.1 / 440±1.3 | 935±33 / 1.4e+03±32 |
| 5 65539 | 39.1±0.11 / 39.8±0.92 | 99.9±0.44 / 99.6±0.12 |
| 0 7 | 87.2±0.11 / 125±0.28 | 266±23 / 265±63 |

Collection dominated costs on both CPUs. A visitor avoids storing
an entire event list. The depth-two case was close, including on
Intel where the longer streaming traversal favored Kiln. On AMD
the two predecessor implementations were much closer than the
two streaming implementations. Each host recorded 843 then 892
aligned allocation calls in the reduced workload including setup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.51 | 320520 | 43640 | 122368 |
| AMD Boost | 1.62 | 425080 | 41314 | 81252 |
| Intel Mojo | 4.78 | 331028 | 44461 | 127588 |
| Intel Boost | 2.85 | 516060 | 45413 | 81536 |
