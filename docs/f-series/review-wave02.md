# F005–F008 · Wire text

The [hex codec](../hex-codec.md) and [integer APIs](../integer-text.md)
share ASCII digit classification and case selection. URL escapes, UUIDs
and JSON use the same classification, retaining their own error locations.
[Trimming](../ascii-trim.md) preserves the input lifetime and mutability.
All operations take bytes, so delimiters, invalid sequences and offsets
are independent of a text encoding.

## Correctness

The [Boost procedure](../references.md#byte-text-panels) fixes the
header revisions, states and output format. C++ and Mojo produced
byte-identical traces on Intel. The native tests separately verify
mixed case, invalid digit positions, signed minima, short-buffer
preservation, offset spans, tail masks, interior bytes and user-defined
predicates. The 38 tests covering JSON, URL handling and records also
passed after adopting the common digit classifier.

| Operation | Matched rows | SHA-256 |
|---|---:|---|
| Hex | 65,750 | `e8eb6dd0259cfbf6fc025c79e782d26a2fee791df58c33354aa0c8ba0dc80bf2` |
| Parse | 75,880 | `6a7656d8095a81305516ca651114dbc151a7824a1739db741919084e8f950076` |
| Format | 71,680 | `54b700df010b7c86546914b8a48defcf13bcbbf3ff6faf6b7114ca611c6a9ef7` |
| Trim | 4,352 | `2cdd71872dc3e8a5fb9055f2c34aae5e18cb00054ae84190167dbb1463d7094e` |

Seven negative compilations require rejection of an unsupported hex
width, a floating parse target, an unsupported output width, an invalid
trim width, an incompatible predicate, mutation of an immutable view and
return of a local buffer's view with an unrelated caller origin.

## Measurement method

Use the [Intel build and sampling procedure](review-wave01.md#measurement-procedure)
with the four drivers below. The CPU is an Intel Core Ultra 7 255H,
logical P core 3 with AVX2, powersave governor. Use Mojo 1.3.0
(421b1046) with `-O3 --fp-mode contract=off -I build` and host defaults,
and G++ 16.2.1 with `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Pin each process to CPU 3. Use three processes per implementation,
rotating order, two discarded and seven retained samples per configuration.
The tables report median ns with median absolute deviation over 21
samples. Use the same UInt64 recurrence and seed as the correctness
panel. All generation and reusable input preparation precedes timing.

- [Hex](../../benchmarks/hex_codec.mojo) takes 8, 31, 64, 1,025,
  65,539 or 1,048,579 high bytes of the generator, at offset one.
  Encode lowercase or decode its lowercase spelling from offset one.
  Allocate and consume a fresh result each time. Boost uses a sized
  string for encoding or byte vector for decoding. Run max(4, floor(262144/n))
  repetitions. Divide time by total binary bytes in either direction.
  Consume length and the first and last byte of each result.
- [Parsing](../../benchmarks/integer_parse.mojo) uses 8,192 UInt64
  values at each radix 2, 7, 8, 10, 16 and 36. Reset the seed for
  each case. Test values modulo 1,000, full values, full values after
  96 zeros and full values after 96 ones. Each field starts at offset
  one and has a semicolon terminator. Sum the value and consumed length
  on success or the full prefix length on overflow, modulo 2⁶⁴.
- [Formatting](../../benchmarks/integer_format.mojo) uses the same
  radices, 32,768 short or full values, a 72-byte buffer and a 64-byte
  writable span at offsets 1 through 8 in rotation. Include neither
  allocation nor buffer reset in each conversion. Consume the length
  and first and last byte of each result. Both integer reference
  programs use Boost.Charconv. Report ns per field.
- [Trimming](../../benchmarks/ascii_trim.mojo) takes 19, 65, 513,
  4,097 or 65,539 bytes at offset one. Fill with x, then use matching
  runs of length 0, 5, floor(n/3) or n at both ends. Pad with 9
  through 13 cyclically on the left and spaces on the right. When the
  runs overlap the field consists entirely of whitespace. Each side
  borrows a range and sums the resulting lengths across
  max(16, floor(1048576/n)) calls. Compare `StringSpan.strip`,
  Boost `trim_copy` in the classic locale and `trim_copy_if` with
  the six ASCII bytes. Report ns per field.

## Intel observations

All 11,424 retained rows matched checksums recomputed independently
from the seed and grammar. These include the earlier integer kernels.
There were large shifts in absolute process speed between runs, even
on the pinned core. Read the tables as observations for this run.
Width comparisons within the same process have less of that uncertainty.

| Hex, ns per binary byte | Scalar | Width 8 | Width 16 | Width 32 | Boost |
|---|---:|---:|---:|---:|---:|
| Encode 8 | 1.438 (0.003) | 1.400 (0.007) | 1.717 (0.005) | 1.717 (0.002) | 2.445 (0.171) |
| Decode 31 | 1.484 (0.051) | 0.821 (0.028) | 1.017 (0.030) | 1.488 (0.029) | 2.649 (0.004) |
| Encode 1,048,579 | 0.477 (0.004) | 0.070 (0.001) | 0.051 (<0.001) | 0.072 (0.001) | 2.307 (0.002) |
| Decode 1,048,579 | 1.025 (0.005) | 0.147 (0.002) | 0.091 (<0.001) | 0.078 (0.001) | 11.539 (0.077) |

| Integers, ns per field | Scalar | Width 8 | Width 16 | Width 32 | Boost |
|---|---:|---:|---:|---:|---:|
| Parse decimal, short | 7.02 (0.04) | 7.92 (0.03) | 7.79 (0.05) | 7.89 (0.04) | 6.50 (0.05) |
| Parse decimal, full | 37.52 (0.09) | 19.41 (0.06) | 18.24 (0.05) | 19.23 (0.10) | 23.63 (0.06) |
| Parse decimal, padded | 274.56 (0.45) | 66.41 (0.05) | 56.42 (0.07) | 64.27 (0.26) | 176.65 (0.25) |
| Parse decimal, overflow | 278.24 (0.31) | 69.42 (0.16) | 58.67 (0.08) | 63.21 (0.12) | 98.93 (0.15) |
| Format decimal, short | 10.42 (0.11) | 9.81 (0.03) | 9.68 (0.04) | 9.65 (0.09) | 8.10 (0.07) |
| Format decimal, full | 47.79 (0.20) | 22.32 (0.10) | 22.56 (0.24) | 22.35 (0.15) | 23.56 (0.07) |
| Format binary, full | 63.73 (2.95) | 38.73 (4.13) | 32.93 (1.89) | 29.18 (2.50) | 55.45 (0.20) |
| Format base 7, full | 149.05 (0.13) | 148.55 (0.11) | 149.06 (0.17) | 148.36 (0.12) | 138.43 (0.06) |
| Format hex, full | 21.08 (0.08) | 13.81 (0.35) | 12.24 (0.09) | 21.04 (0.13) | 26.05 (0.00) |

The initial parser precomputed cutoff and remainder by division,
classified the scalar tail arithmetically and only tried full groups
of the requested width. Its full decimal median at width 16 was
28.65 (0.08) ns. An intermediate implementation widened the multiply
but left long scalar fields expensive. The final implementation also
uses a compile-time digit table and retries groups of eight. The
96-one overflow case at width 16 rose slightly from 56.65 (0.20) ns.

The initial formatter used a general divisor for the decimal count
and scalar remainder. Full decimal output at width eight took
40.89 (0.12) ns. The final block count and constant divisors help
here. Decimal extraction groups stay eight digits wide. The
power-of-two path shifts from the original value, allowing overlapping
stores. Base seven still uses the general scalar fallback at every width.

| Trim, ns per field | Scalar | Width 8 | Width 32 | Width 64 | Stdlib | Boost predicate |
|---|---:|---:|---:|---:|---:|---:|
| 19 bytes, pad 5 | 7.05 (0.15) | 4.33 (0.15) | 6.69 (0.04) | 6.70 (0.06) | 16.24 (0.01) | 6.92 (0.01) |
| 65,539 bytes, pad 5 | 12.38 (0.69) | 6.69 (0.38) | 6.50 (0.19) | 7.88 (0.31) | 22.69 (1.31) | 11.75 (0.25) |
| 65,539 bytes, all spaces or controls | 24511 (54) | 7295 (28) | 2096 (16) | 1900 (2) | 71514 (68) | 37365 (357) |

The classic-locale Boost overload took 97,131 (99) ns for the last
row. The predicate overload is closer to the Kiln contract. A narrow
trim can suit a long string with short padding. Keep all widths
explicit and scalar defaults available for short inputs.

## Integration

All 19 new contract tests passed on host and generic Linux x86-64.
The four examples and the four existing consumers of shared digit
logic produced identical source and package output. AArch64 Linux
code generation succeeded for each new test, example and driver,
with an additional Cortex-A78 build for each driver. AMD and native
ARM runs remain open.

The isolated Intel snapshot left 996 files unchanged under formatting,
built a 3,994,873-byte package and passed all 304 test tasks and
302 example tasks. The 301 suite summaries cover 1,506 cases with
no failures or skips. Three assertion-only tasks completed as well.
The original linked-deque test still emits an unused loop variable
warning. There were no warnings in the new runners.
