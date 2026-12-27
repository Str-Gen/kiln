# Numeric host addresses

These value types parse and format individual addresses. They perform
no name resolution, file operations or network access. Neither type
retains a reference to its input. Copies, comparisons and conversions
take bounded work and constant scratch.

| Type | Input | Value | Examples |
|---|---|---|---|
| `IPv4Address` | Four decimal octets | `value` is a UInt32, `octets()` returns four UInt8 lanes | [Read](../examples/ipv4_address.mojo) · [Write](../examples/format_ipv4.mojo) |
| `IPv6Address` | Eight groups after expansion, optional final dotted quad | `octets()` returns sixteen UInt8 lanes | [Read](../examples/ipv6_address.mojo) · [Write](../examples/format_ipv6.mojo) |

## Parsing

`IPv4Address.parse` and `IPv6Address.parse` take a string or byte span.
Pass the complete literal without surrounding whitespace, brackets,
a zone or a port. Use [URIView](url.md) to split a full URI. Its
bracketed IPv6 validation uses the same parser. An invalid address
raises `IPAddressError.invalid(i)`. The zero-based byte offset marks
where parsing failed. A missing group can be reported at the end.

For IPv4, require exactly four values from 0 to 255. Only a single
zero can start with zero. `IPv4Address(0xC0000201)` gives `192.0.2.1`
regardless of the target's byte order.

For IPv6, each group has one to four hexadecimal digits. A single
`::` can replace one or more groups, including the entire address.
A decimal IPv4 suffix occupies the last two groups. Exactly eight
groups must result after expansion. Construct from a vector of 16
octets in network order or map an IPv4 value using
`IPv6Address.from_ipv4`. Test that prefix with `is_v4_mapped()`.

## Output

`format_to(output)` takes an initialized mutable byte span and returns
the number of bytes written. The exact length suffices. No terminator
is added and the suffix keeps its original bytes. If the destination
is short, `IPAddressError.output_full(required)` reports the size before
any write. Reserve 15 bytes for any IPv4 address or 39 for IPv6.
Both types also work directly with a standard writer.

IPv6 uses lowercase digits and compresses the first longest run of
zero groups. Like the pinned Boost.URL implementation, it compresses
even a single zero. Only IPv4-mapped addresses use a dotted suffix in
the output. For example, `::ffff:c000:201` becomes `::ffff:192.0.2.1`
while `::192.0.2.1` becomes `::c000:201`.

[Parsing invariants and measurements](f-series/review-wave50.md)
