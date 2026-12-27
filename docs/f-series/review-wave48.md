# F189–F192 · Unicode recovery

[API](../stream-text.md#f189f192--unicode-recovery) · [Panel](../references.md#boostnowide-unicode-recovery) · [Driver](../../benchmarks/unicode_recovery.mojo)

## Source progress

On a legal UTF-8 lead, the Nowide policy consumes attempted
continuations through the first failing byte or the end of input.
A complete sequence yielding an overlong, surrogate or out-of-range
value consumes only its lead. Decoding then retries every following
byte. An illegal lead consumes one byte. A high UTF-16 surrogate
consumes its attempted partner even when the second unit is a
non-surrogate. A lone low surrogate or invalid UTF-32 unit consumes
one unit. This policy never changes how valid sequences decode.

Determine the entire scalar and encoded width before changing a
destination cell. Both sides advance together or neither advances.
A complete ASCII vector proves one-to-one conversion and both spans
have room for it. The next scalar can therefore be retried after
every short write. The work is O(1+consumed units), scratch is
O(width), and no allocation or pointer escapes the call.

## Verification

All 1,638,059 output lengths and units matched Nowide on 8,192
inputs. Independently re-encode scalar results into UTF-16 and
check both UTF-8 outputs by strict decoding and encoding. Native
tests round-trip all 1,112,064 legal scalar values, compare standard
`StringSpan.codepoints()` on mixed strings, exercise every capacity
of short fixtures and check the untouched suffix. Existing validation
and maximal-subpart cases still pass. Compile probes reject width
three and a read-only destination.

## Timing

Median nanoseconds over 4,096 source units on AMD Threadripper PRO
9955WX, CPU 3. Reuse initialized buffers. The Boost buffer has one
additional cell for its terminator. Three runs with two warmups
and seven measured batches gave 5,670 stable checksums over five
lengths, both native builds and Boost.

| Source and direction | Boost | Width 1 | Width 4 | Width 8 | Width 16 |
|---|---:|---:|---:|---:|---:|
| ASCII to UTF-32 | 1532 | 2281 | 486 | 223 | 120 |
| ASCII to UTF-8 | 1590 | 1885 | 488 | 238 | 158 |
| Mostly ASCII to UTF-32 | 1858 | 2782 | 603 | 591 | 671 |
| Mostly ASCII to UTF-8 | 1850 | 2186 | 1072 | 1472 | 1485 |
| Arbitrary bytes to UTF-32 | 1936 | 2344 | 3318 | 3646 | 3918 |
| Arbitrary words to UTF-8 | 4975 | 6966 | 7298 | 8726 | 7984 |

Writing each UTF-8 length explicitly cut scalar ASCII encoding
from 6,357 to 1,885 ns. A preliminary check on the first byte
slowed long ASCII runs and was dropped. Irregular values often
fail the complete-block test, making Boost faster than every
native width for the last two workloads.
