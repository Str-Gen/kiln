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
