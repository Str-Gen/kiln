# Statistical resampling

[Source](../src/datastructures/resampling.mojo) ·
[example](../examples/resampling.mojo) ·
[tests](../tests/test_resampling.mojo) ·
[driver](../benchmarks/resampling.mojo)

Run `pixi run test-resampling` and `pixi run example-resampling`.
Follow the [verification protocol](horizon.md#verification-method).
Tables give median nanoseconds per call (MAD) on AMD CPU 3,
seven batches after two warmups. Prepare fixtures and validate
results outside timing. Byte counts exclude allocator overhead.
Intel verification is pending under the shared lock.

## C97 · Single-pass reservoir

`Reservoir[T](k)` reserves k owned slots for a nonnegative,
representable k. `push` copies the first k observations and
then asks the caller for one independent uniform integer in
[0,i) on observation i, counting from one. Replace that slot
when the draw is below k. Zero capacity consumes no draws.
A bad draw leaves the sample and count unchanged. External
state consumed by a callback cannot be restored. Reject counts
beyond Int.max. Reset drops the sample. `take` transfers all
k items in slot order and restarts with a fresh reservation,
or fails without change on a short stream.

Every size-k subset of the first i−1 items has equal probability
by induction. A subset excluding i survives with probability
(i−k)/i. A subset including i has i−k possible predecessors,
each requiring one specific draw of probability 1/i. Hence all
subsets are equally likely after the update. Slot order is
not a uniform permutation. Expect O(1) work per push given a
constant-cost draw and element copy, with O(k) reserved storage
and at most two k-slot buffers at transfer.

The native tests enumerate all equally weighted draw leaves
through seven observations and every k, check subset counts,
and exercise rejection and String lifetimes. The pinned random
module does not expose this reservoir interface.
[Boost.Random](references.md#c97--reservoir-draws) agreed on
419,466 draws and final sample entries on AMD.

The reservoir had the lower median in 14 of 15 groups. The
full swap model won at n=65,539 with half-size sampling.

| k | AMD reservoir | AMD full |
|---|---:|---:|
| 1 | 2.49e+04 (1.7e+02) | 4.37e+04 (30) |
| 17 | 2.58e+04 (55) | 4.16e+04 (5.4e+02) |
| 32,769 | 8.04e+04 (7.2e+02) | 3.79e+04 (1.8e+02) |
