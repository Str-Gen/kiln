# F197–F200 · Numeric URI host values

[API](../ip-address.md) · [Panel](../references.md#boosturl-numeric-host-values) · [Driver](../../benchmarks/ip_address.mojo)

## Representation

Use one UInt32 for IPv4 and sixteen UInt8 lanes for IPv6. Extract
octets with explicit shifts. No conversion relies on native endianness.
The IPv4 loop consumes at most three digits per octet and checks the
value before committing it. A common helper supplies source offsets
for embedded decimal suffixes.

IPv6 scans complete groups into eight UInt16 lanes, marking at most
one omitted run. A dotted suffix must fit into the last two groups.
Move the recorded suffix from right to left before filling the hole.
This never overwrites an unread group. A missing group without a gap
or a gap that would have zero length fails.

A left-to-right scan replaces the selected run only on a strictly
longer run. The temporary buffer holds at most 32 digits and seven
colons. A mapped address needs at most 22 bytes. Commit the initialized
prefix only after checking caller capacity. Boost's public `to_buffer`
requires space for its maximum length. Kiln accepts the exact length.

## Checks

All 360,448 fields agreed with Boost.URL, including parsed octets,
canonical output and acceptance of edited inputs. An independent
integer and octet model checked the represented values. The native
suite covers every octet, every eight-group zero mask, every capacity
of short and maximum-length fixtures, preserved guard bytes, mapped
values and agreement with the URI parser. Two compile probes reject
read-only output and an eight-lane IPv6 constructor.

## Timing

Median microseconds over 4,096 prebuilt addresses, CPU 3 on AMD
Threadripper PRO 9955WX. Three runs with two warmups and seven timed
batches per configuration. All 1,260 checksums matched over five
lengths, both native builds and Boost. A fixed 64-byte buffer suffices
for both writers.

| Operation | Boost | First native | Final native |
|---|---:|---:|---:|
| Parse IPv4 | 97.51 | 46.92 | 48.85 |
| Format IPv4 | 15.22 | 1005.33 | 41.76 |
| Parse IPv6 | 199.78 | 158.62 | 161.10 |
| Format IPv6 | 61.15 | 2149.35 | 196.88 |

The initial build passed the 39-byte temporary through the calling
convention one element at a time for small writer methods. A span
inside the method left that cost intact. Inlining the writer helpers
removed the repeated transfers. Boost still led both output tests.
