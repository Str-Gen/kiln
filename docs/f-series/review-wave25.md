# F097–F100 · Byte streams and newline filters

[API](../byte-streams.md) · [Boost setup](../references.md#boostiostreams-byte-devices) · [Driver](../../benchmarks/byte_streams.mojo)

## Cursor and chunk invariants

The standard library supplies spans, byte movement and file I/O.
Keep each device as a borrowed span and a count of committed
bytes. Bound every read and write before using `unsafe_memmove`.
The source advances by the shortest committed length for a tee.
Partial output never requires retaining a span across a call.

Exactly one of an unresolved input CR and a pending output LF can
exist. Flush an output LF first. Resolve a CR on the next byte or at
end. A short write during resolution consumes a following input LF
when present. Ordinary runs copy directly up to the next control
byte. Every iteration either progresses on at least one side or
returns immediately. The native tests compare to a simple batch
rewriter across splits and short destinations, including one-byte
windows during finalization.

For each complete group the LF and CR masks use low bits for
earlier lanes. The number of CRLF pairs is the population count of
`lf & ((cr << 1) | pending)`. Subtract that from the LF population
for lone LFs. Add the previous pending bit to the CR population and
subtract the pairs and the final CR bit for lone CRs. The final bit
becomes the only unresolved CR. The raw line total uses the LF
population unchanged. Use successively smaller widths down to eight
for tails, then scalar bytes. The forced width-one path remains
independent.

## External agreement

All 3,793 buffers agreed with Boost.Iostreams and a byte model that
canonicalizes pairs before lone CRs. Include all 3,280 words of
length zero through seven over CR, LF and A, all 256 individual
bytes and 257 shifted buffers. For buffer k from 0 through 256
generate 1 + 5k bytes and skip the first. Advance a 64-bit state
seeded at 20261227 by multiplying by 6364136223846793005 and
adding 1442695040888963407 modulo 2⁶⁴. Use its top byte. Force CR
at multiples of eleven and then LF at multiples of 23.

Count in 17-byte chunks with width 16. Convert in eleven-byte
chunks with width eight. Seek to one third of the length rounded
down and tee in blocks of seven. Compare counts, ending flags,
converted bytes and both copies. Compile probes also rejected
escaping a local source, an immutable sink and widths four and 128.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU use Mojo 1.3.0
(`421b1046`), default release build, and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use two
warmups and seven measurements in three fresh processes, with
max(2,16384//n) repetitions each. All 4,536 checksums agreed.
The table reports median ± MAD in ns per call. Period is the
spacing of injected breaks in the shifted input.

| Operation | n | Period | Scalar | Selected width | Boost |
|---|---:|---:|---:|---:|---:|
| Seek to three and copy | 37 | 5 | 3 ± 0 | — | 71 ± 0 |
| Seek to three and copy | 65,539 | 5 | 620 ± 10 | — | 1,402 ± 70 |
| Tee | 65,539 | 5 | 1,137 ± 14 | — | 2,093 ± 125 |
| Count and detect | 37 | 5 | 35 ± 0 | 11 ± 0 | 155 ± 1 |
| Count and detect | 1,027 | 5 | 797 ± 1 | 26 ± 1 | 3,067 ± 15 |
| Count and detect | 65,539 | 5 | 50,341 ± 130 | 1,226 ± 10 | 190,322 ± 1,418 |
| Convert to CRLF | 37 | 5 | 40 ± 0 | 47 ± 0 | 131 ± 2 |
| Convert to CRLF | 65,539 | 5 | 70,696 ± 30 | 66,094 ± 340 | 69,640 ± 236 |
| Convert to CRLF | 65,539 | 77 | 66,616 ± 30 | 6,635 ± 105 | 64,983 ± 771 |
| Convert to CRLF | 65,539 | 2,048 | 62,138 ± 40 | 2,729 ± 55 | 57,312 ± 195 |

Counting uses width 64 here. The first implementation fell back to
scalar for all 37 bytes at that width and took 31 ns. Smaller tail
groups reduce that cost. Conversion uses width 16. Width eight won
on long dense text. Scalar wins on short dense text. The Boost
adapter constructs array streams, checks newlines through EOF and
counts through a null sink. Conversion uses byte puts into fixed
output. Dispatch, buffering and pass counts differ. These results
apply to the specific pipelines. Native benchmark text measured
55,167 bytes.

## Integration

Eight focused tasks took 4.0 seconds with four workers. Eight
package clients took 3.9 seconds with five workers. Formatting
left 1,344 files unchanged. The package measured 5,069,880 bytes.
The lock stayed unchanged.

All 790 tasks passed in 298.6 seconds with seven workers. The
396 runners include 1,911 reported tests and three standalone
checks, alongside 394 examples. Generic x86-64 ran all eleven
focused tests. The eight clients and benchmark compiled for
generic Linux AArch64. Intel and Arm execution are pending.
