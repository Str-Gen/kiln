# Numeric address prefixes

## F417 · IPv4 prefixes

`IPv4Network(address, length)` owns a canonical prefix of an
[IPv4Address](ip-address.md). Lengths 0 through 32 count from
the most significant bit. Any other Int raises
`IPPrefixError.invalid_length(length)`. Construction removes all
host bits. Equality compares length and network, so two addresses
in the same prefix give equal values.

- `network()` and `last_address()` return the two inclusive
  endpoints. `netmask()` returns the high-bit mask as an address.
  `prefix_length()` returns the validated length.
- `contains(address)` includes both endpoints without any usable-host
  convention. A length of zero admits every address. A full length
  admits exactly one. `is_subnet_of(other)` means strict containment,
  excluding equal prefixes.

All operations including copies take O(1) time and space. The values
own their bits, borrow nothing and have no mutating operations.
No sockets, name resolution or interface state are involved.

## F418 · IPv6 prefixes

`IPv6Network(address, length)` accepts an IPv6Address and a
length from 0 through 128. It uses the same canonicalization,
typed length error, queries, strict inclusion, ownership and
constant bounds as IPv4Network. The first octet contains the
most significant bits. There is no scope ID. An IPv4-mapped
address still belongs to the IPv6 family. The two types cannot
be mixed in queries.

## F419 · Canonical text and short destinations

Both types accept `parse(text)` and `parse(bytes)`. Require an
unbracketed numeric address, one slash and a decimal length without
a sign or redundant leading zeros. Preserve address error offsets.
For an invalid suffix, `IPAddressError.invalid(i)` marks the first
invalid byte, including the first digit exceeding the width, or
end of input if the slash or length is missing. Parsing takes O(n)
time to locate the delimiter and O(1) scratch. No borrowed input
survives the call.

Writing via `String(prefix)` or `prefix.format_to(output)` uses
the canonical network's [address spelling](ip-address.md#output)
followed by a slash and the length. Reserve at most 18 bytes for
IPv4 or 43 for IPv6. Return the number of bytes, leave the suffix
intact and omit a terminator. On a short or empty span raise
`IPAddressError.output_full(required)` before any write. Rendering
takes bounded work and constant scratch, excluding the writer's
own costs.

## F420 · Batched membership

`count_matches[width](addresses)` returns how many borrowed
addresses belong to this prefix, counting repeated values.
`matches_into[width](addresses, output)` tests only the first
min(input length, output length) addresses and returns that
number. Write a byte for each in order, 1 for included and 0
for excluded. Preserve the output suffix. Each empty batch
returns zero. Input and output must be disjoint, and no spans
are retained. Neither operation changes the prefix or input.

Both methods take O(1 + number tested) time and O(width)
scratch. Use 1 for scalar (the default) or 2, 4, 8, 16 for
independent groups with a scalar tail. No additional alignment
is required. Each lane applies the same high-bit mask and
compares with the canonical network. The sum per group cannot
exceed 16 and the total is bounded by the input length.

For IPv6 vector groups, compare the two 64-bit halves separately.
Express the mask and network in the same byte order as the input
and require both comparisons to hold in each lane. This is equivalent
to comparing all 128 bits because applying the same byte permutation
to both operands commutes with bitwise AND and preserves equality.
Scalar membership continues to use a single UInt128 mask.
