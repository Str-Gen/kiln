# F285–F288 · Signal delivery

[Contracts](../signal-delivery.md) · [Boost fixtures](../references.md#boostsignals2-delivery) · [Verification](verification.md)

## Order, eligibility and lifetime

An active emission keeps its snapshot order. Link status stays
shared across snapshots. Reordering changes the next snapshot,
while disconnection changes eligibility immediately. A one-shot
link disconnects before its callback runs, so a recursive delivery
cannot visit it twice. A deferred removal instead remains eligible
until the outer call exits. The depth counter and pending queue
belong to the original owner even when a callback replaces it.

Each of the four 32,768-step traces agreed with Boost.Signals2
including nested calls, live counts and connection masks. Boost
uses reconnection for priority changes, an extended slot for
one-shot delivery and a driver-managed queue for deferred removal.
Native tests also cover retained link identity, scope exit,
blocked slots, owner replacement and errors at nested depths.

At `34bd2f0` AMD passed 1,510 unique exports, 784 runners
(3,306 tests), 782 examples, ten package and export checks,
76 portability checks and 287 driver builds. See
`profiling/blue0/dec29/w72/`. Intel passed the four focused pairs,
two prior pairs, build and the packaged examples.

## Single-threaded delivery costs

Run the [driver](../../benchmarks/signal_delivery.mojo) under
the [signal procedure](../references.md#signal-delivery-timing-procedure).
The initial setup checksum exposed an ownership error in the driver.
The signal's last use preceded the connection check, so the owner
could already have died. Discard that trial. At `f71b5eb` an explicit
use keeps the owner alive through the check. All 24 checksums agreed
on each host. The next AMD wave also built this corrected driver.

Values are medians ± MAD over 21 samples per batch. Only setup,
one-shot and deferred cases include construction and destruction.
The nested case delivers three events. Reordering changes one
priority twice and emits twice.

| Batch | Listeners | Unit | AMD Mojo | AMD Boost | Intel Mojo | Intel Boost |
|---|---:|---|---:|---:|---:|---:|
| Emit | 1 | ns | 20.7±0.034 | 35.5±0.14 | 30±4.7 | 34±0.3 |
| Reorder | 1 | ns | 48.2±0.56 | 449±0.86 | 71.5±8.8 | 481±4.9 |
| Setup | 1,027 | µs | 91.3±1.6 | 196±1.3 | 109±1.2 | 215±0.89 |
| Emit | 1,027 | µs | 1.38±0 | 9.1±0.32 | 1.53±0.024 | 8.01±0.21 |
| Nested | 1,027 | µs | 4.08±0 | 22.5±0.11 | 4.13±0.028 | 22.8±0.73 |
| Reorder | 1,027 | µs | 3.27±0.02 | 15.3±0.11 | 3.44±0.11 | 15.7±0.34 |
| One-shot | 1,027 | µs | 92.4±1.3 | 211±0.95 | 107±2.1 | 282±2 |
| Deferred | 1,027 | µs | 99.3±1.3 | 247±0.58 | 116±1.6 | 297±1.8 |

Here n counts ordinary listeners before any extra listener and
relay. These scalar results apply to the specific callback and
group layout, using a dummy mutex in Boost. Kiln's priority update
preserves the original identity. Its ordered list still needs
linear movement, even in cases where these measurements favor it.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.36 | 320312 | 40351 | 12032 |
| AMD Boost | 1.67 | 344228 | 70978 | 12032 |
| Intel Mojo | 4.39 | 328936 | 41025 | 19324 |
| Intel Boost | 3.52 | 408828 | 73988 | 13792 |

On both hosts the reduced workload made 1,221 aligned allocation
requests, 2,136 when doubling every mode and 1,221 when doubling
only the three prepared operations. See `profiling/F288/{amd,intel}/trial2`.
