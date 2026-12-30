"""Canonical, inclusive IP prefix values. No network access."""
from std.memory import bitcast
from std.sys import Endian
from .endian_batch import _reorder
from .ip_address import IPv4Address, IPv6Address


union IPPrefixError(Equatable, ImplicitlyCopyable, Writable):
    """The supplied signed prefix length lies outside the address width."""

    case invalid_length(Int)


trait _Layout:
    comptime Address: ImplicitlyCopyable & Deinitable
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


struct _Network[L: _Layout](Equatable, ImplicitlyCopyable):
    """An owned inclusive prefix with host bits cleared.

    All operations take constant time and space. Queries return values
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
