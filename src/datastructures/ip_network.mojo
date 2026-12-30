"""Canonical, inclusive IP prefix values. No network access."""
from std.collections import ImmSpan, MutSpan
from std.memory import bitcast
from std.sys import Endian
from .endian_batch import _reorder
from .ip_address import IPv4Address, IPv6Address, IPAddressError, _Text, _Host


union IPPrefixError(Equatable, ImplicitlyCopyable, Writable):
    """The supplied signed prefix length lies outside the address width."""

    case invalid_length(Int)


trait _Layout:
    comptime Address: _Host
    comptime word: DType
    comptime bits: Int

    @staticmethod
    def read(address: Self.Address) -> Scalar[Self.word]:
        ...

    @staticmethod
    def make(x: Scalar[Self.word]) -> Self.Address:
        ...


struct _V4(_Layout):
    comptime Address = IPv4Address
    comptime word = DType.uint32
    comptime bits = 32

    @staticmethod
    def read(address: IPv4Address) -> UInt32:
        return address.value

    @staticmethod
    def make(x: UInt32) -> IPv4Address:
        return IPv4Address(x)


struct _Network[L: _Layout](Equatable, ImplicitlyCopyable, Writable):
    """An owned inclusive prefix with host bits cleared.

    Except for the linear text scan, operations take constant time and space. Queries return values
    without retaining references or changing the prefix.
    """

    comptime Address = Self.L.Address
    comptime _Word = Scalar[Self.L.word]

    var _base: Self._Word
    var _length: Int

    def __init__(
        out self, address: Self.Address, length: Int
    ) raises IPPrefixError:
        """Clear host bits or reject a length outside 0 through the bit width.
        """
        if length < 0 or length > Self.L.bits:
            raise IPPrefixError.invalid_length(length)
        self._length = length
        self._base = Self.L.read(address) & Self._mask(length)

    @staticmethod
    @inline(.always)
    def _mask(n: Int) -> Self._Word:
        # Never shift by the full width, even for the universal prefix.
        return Self._Word.max << Self._Word(Self.L.bits - n) if n else 0

    @staticmethod
    def parse(data: ImmSpan[UInt8, _]) raises IPAddressError -> Self:
        """Parse address/length in O(n) time and O(1) space.

        Reject missing components, signs and leading zeros by byte offset.
        The input is never retained.
        """
        var sep = 0
        while sep < len(data) and data[sep] != 47:
            sep += 1
        var a = Self.Address.parse(data[:sep])
        if len(data) - sep < 2:
            raise IPAddressError.invalid(len(data))
        var length = 0
        for i in range(sep + 1, len(data)):
            var c = data[i]
            if c < 48 or c > 57 or (i > sep + 1 and not length):
                raise IPAddressError.invalid(i)
            length = length * 10 + Int(c) - 48
            if length > Self.L.bits:
                raise IPAddressError.invalid(i)
        # The digit loop has already validated the full length.
        try:
            return Self(a, length)
        except:
            raise IPAddressError.invalid(len(data) - 1)

    @staticmethod
    def parse(text: StringSpan) raises IPAddressError -> Self:
        """Parse a complete string without trimming. O(n) time and O(1) space.
        """
        return Self.parse(text.as_bytes())

    def _render(self) -> _Text:
        var t = self.network()._render()
        t.append(47)
        t.decimal(UInt8(self._length))
        return t^

    def format_to(self, output: MutSpan[UInt8, _]) raises IPAddressError -> Int:
        """Write canonical ASCII and return its size. A short span stays intact.
        """
        return self._render().store(output)

    def write_to(self, mut writer: Some[Writer]):
        """Write canonical network, slash and decimal length."""
        self._render().emit(writer)

    def prefix_length(self) -> Int:
        """Return the number of fixed high bits."""
        return self._length

    def netmask(self) -> Self.Address:
        """Return the high-bit mask as an address."""
        return Self.L.make(Self._mask(self._length))

    def network(self) -> Self.Address:
        """Return the least included address."""
        return Self.L.make(self._base)

    def last_address(self) -> Self.Address:
        """Return the greatest included address, setting all host bits."""
        return Self.L.make(self._base | ~Self._mask(self._length))

    def contains(self, address: Self.Address) -> Bool:
        """Include both endpoints. A zero length always matches."""
        return Self.L.read(address) & Self._mask(self._length) == self._base

    @inline(.always)
    def _matches[
        w: Int
    ](
        self, addresses: ImmSpan[Self.Address, _], i: Int, mask: Self._Word
    ) -> SIMD[.uint8, w]:
        comptime assert w in (1, 2, 4, 8, 16), "invalid IP prefix batch width"
        comptime if Self.Address == IPv6Address:
            # Compare the two native halves in place. Transform the fixed
            # mask and network once, without reordering individual inputs.
            var masks = bitcast[.uint64, 2](_reorder[Endian.big](mask))
            var base = bitcast[.uint64, 2](_reorder[Endian.big](self._base))
            var a = SIMD[.uint64, w](0)
            var b = SIMD[.uint64, w](0)
            comptime for j in range(w):
                ref address = rebind[IPv6Address](addresses[i + j])
                var halves = bitcast[.uint64, 2](address.octets())
                a[j] = halves[0]
                b[j] = halves[1]
            return (
                (a & masks[0]).eq(base[0]) & (b & masks[1]).eq(base[1])
            ).cast[.uint8]()
        else:
            var words = SIMD[Self.L.word, w](0)
            comptime for j in range(w):
                words[j] = Self.L.read(addresses[i + j])
            return (words & mask).eq(self._base).cast[.uint8]()

    def count_matches[
        width: Int = 1
    ](self, addresses: ImmSpan[Self.Address, _]) -> Int:
        """Count included addresses, including duplicates. Empty returns zero.

        O(n) time and O(width) scratch. Width is 1, 2, 4, 8 or 16.
        No input is changed or retained.
        """
        var mask = Self._mask(self._length)
        var hits = 0
        var i = 0
        comptime if width > 1:
            while len(addresses) - i >= width:
                hits += Int(
                    self._matches[width](addresses, i, mask).reduce_add()
                )
                i += width
        else:
            comptime assert width == 1, "invalid IP prefix batch width"
        while i < len(addresses):
            hits += Int(self.contains(addresses[i]))
            i += 1
        return hits

    def matches_into[
        width: Int = 1
    ](
        self, addresses: ImmSpan[Self.Address, _], output: MutSpan[UInt8, _]
    ) -> Int:
        """Write membership bytes up to the shorter length, returning that count.

        Use disjoint spans. Empty windows write nothing. Preserve the suffix.
        O(1 + count) time and O(width) scratch with the same widths as
        count_matches. Neither window is retained.
        """
        var n = min(len(addresses), len(output))
        var mask = Self._mask(self._length)
        var i = 0
        comptime if width > 1:
            while n - i >= width:
                # SAFETY: n bounds both windows and a complete group fits.
                output.unsafe_ptr().unsafe_store[width=width](
                    i, self._matches[width](addresses, i, mask)
                )
                i += width
        else:
            comptime assert width == 1, "invalid IP prefix batch width"
        while i < n:
            output[i] = UInt8(self.contains(addresses[i]))
            i += 1
        return n

    def is_subnet_of(self, other: Self) -> Bool:
        """Test strict inclusion. Equal prefixes return False."""
        return self._length > other._length and other.contains(self.network())

    def __eq__(self, other: Self) -> Bool:
        """Compare canonical network and length."""
        return self._length == other._length and self._base == other._base


comptime IPv4Network = _Network[_V4]
"""IPv4 prefix with length 0 through 32 and host bits cleared."""


struct _V6(_Layout):
    comptime Address = IPv6Address
    comptime word = DType.uint128
    comptime bits = 128

    @staticmethod
    def read(address: IPv6Address) -> UInt128:
        return _reorder[Endian.big](bitcast[.uint128, 1](address.octets()))

    @staticmethod
    def make(x: UInt128) -> IPv6Address:
        return IPv6Address(bitcast[.uint8, 16](_reorder[Endian.big](x)))


comptime IPv6Network = _Network[_V6]
"""IPv6 prefix with length 0 through 128 and host bits cleared."""
