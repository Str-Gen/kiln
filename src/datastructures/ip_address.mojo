"""Numeric host literals and bounded ASCII output. No name resolution."""
from std.collections import Array, ImmSpan, MutSpan, Span
from ._ascii_digits import _digits


union IPAddressError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed source byte offset or required destination length."""

    case invalid(Int)
    case output_full(Int)


struct _Text:
    var data: Array[UInt8, 43]
    var size: Int

    def __init__(out self):
        self.data = Array[UInt8, 43](fill=0)
        self.size = 0

    @inline(.always)
    def append(mut self, c: UInt8):
        self.data[self.size] = c
        self.size += 1

    @inline(.always)
    def dotted(mut self, word: UInt32):
        comptime for j in range(4):
            comptime if j:
                self.append(46)
            self.decimal(UInt8(word >> UInt32(24 - j * 8)))

    @inline(.always)
    def decimal(mut self, x: UInt8):
        if x >= 100:
            self.append(48 + x // 100)
        if x >= 10:
            self.append(48 + (x // 10) % 10)
        self.append(48 + x % 10)

    @inline(.always)
    def group(mut self, x: UInt16):
        var first = True
        comptime for j in range(4):
            var digit = UInt8((x >> UInt16(12 - 4 * j)) & 15)
            if not first or digit or j == 3:
                self.append((48 + digit) if digit < 10 else (87 + digit))
                first = False

    @inline(.always)
    def store(self, output: MutSpan[UInt8, _]) raises IPAddressError -> Int:
        if len(output) < self.size:
            raise IPAddressError.output_full(self.size)
        for i in range(self.size):
            output[i] = self.data[i]
        return self.size

    @inline(.always)
    def emit(self, mut writer: Some[Writer]):
        # SAFETY: the initialized prefix consists only of ASCII digits,
        # hexadecimal letters, dots, colons and an optional slash.
        writer.write(StringSpan(unsafe_from_utf8=Span(self.data)[: self.size]))


trait _Host(Deinitable, ImplicitlyCopyable):
    @staticmethod
    def parse(data: ImmSpan[UInt8, _]) raises IPAddressError -> Self:
        ...

    def _render(self) -> _Text:
        ...


def _quad(raw: ImmSpan[UInt8, _], base: Int) raises IPAddressError -> UInt32:
    var i = 0
    var word = UInt32(0)
    for part in range(4):
        if part:
            if i >= len(raw) or raw[i] != 46:
                raise IPAddressError.invalid(base + i)
            i += 1
        var start = i
        var x = 0
        while i < len(raw) and 48 <= raw[i] <= 57:
            if (i > start and raw[start] == 48) or i - start == 3:
                raise IPAddressError.invalid(base + i)
            x = x * 10 + Int(raw[i]) - 48
            if x > 255:
                raise IPAddressError.invalid(base + i)
            i += 1
        if start == i:
            raise IPAddressError.invalid(base + i)
        word = (word << 8) | UInt32(x)
    if i != len(raw):
        raise IPAddressError.invalid(base + i)
    return word


@fieldwise_init
struct IPv4Address(Equatable, Writable, _Host):
    """Own a network-order value with the first decimal octet in bits 31..24.

    Parse only four decimal octets without leading zeros. All operations
    take bounded time and constant scratch, retaining no references.
    """

    var value: UInt32

    @staticmethod
    def parse(data: ImmSpan[UInt8, _]) raises IPAddressError -> Self:
        """Read a complete dotted decimal address and report byte errors."""
        return Self(_quad(data, 0))

    @staticmethod
    def parse(text: StringSpan) raises IPAddressError -> Self:
        """Parse a complete string without trimming or accepting a port."""
        return Self.parse(text.as_bytes())

    def octets(self) -> SIMD[.uint8, 4]:
        """Return four octets, highest-order first."""
        var outp = SIMD[.uint8, 4](0)
        comptime for j in range(4):
            outp[j] = UInt8(self.value >> UInt32(24 - 8 * j))
        return outp

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value

    @inline(.always)
    def _render(self) -> _Text:
        var t = _Text()
        t.dotted(self.value)
        return t^

    def format_to(self, output: MutSpan[UInt8, _]) raises IPAddressError -> Int:
        """Write 7 to 15 bytes. No terminator or mutation on short output."""
        return self._render().store(output)

    def write_to(self, mut writer: Some[Writer]):
        """Write the decimal spelling."""
        self._render().emit(writer)


def _six(raw: ImmSpan[UInt8, _]) raises IPAddressError -> SIMD[.uint8, 16]:
    var n = len(raw)
    var i = 0
    var used = 0
    var gap = -1
    var words = SIMD[.uint16, 8](0)
    if n >= 2 and raw[0] == 58 and raw[1] == 58:
        gap = 0
        i = 2
    while i < n:
        if used == 8:
            raise IPAddressError.invalid(i)
        var start = i
        var x = UInt16(0)
        while i < n and raw[i] != 58 and raw[i] != 46:
            var v = _digits[1](raw[i])
            if v >= 16 or i - start == 4:
                raise IPAddressError.invalid(i)
            x = (x << 4) | UInt16(v)
            i += 1
        if start == i:
            raise IPAddressError.invalid(i)
        if i < n and raw[i] == 46:
            if used > 6:
                raise IPAddressError.invalid(start)
            var addr = _quad(raw[start:], start)
            words[used] = UInt16(addr >> 16)
            words[used + 1] = UInt16(addr)
            used += 2
            break
        words[used] = x
        used += 1
        if i == n:
            break
        if i + 1 < n and raw[i + 1] == 58:
            if gap >= 0 or used == 8:
                raise IPAddressError.invalid(i)
            gap = used
            i += 2
        else:
            i += 1
            if i == n:
                raise IPAddressError.invalid(i)
    if gap < 0:
        if used != 8:
            raise IPAddressError.invalid(n)
    else:
        if used >= 8:
            raise IPAddressError.invalid(n)
        # Shift the suffix right from the end, preserving unread words.
        for j in range(used - 1, gap - 1, -1):
            words[j + 8 - used] = words[j]
        for j in range(gap, gap + 8 - used):
            words[j] = 0
    var octets = SIMD[.uint8, 16](0)
    comptime for j in range(8):
        octets[j * 2] = UInt8(words[j] >> 8)
        octets[j * 2 + 1] = UInt8(words[j])
    return octets


@fieldwise_init
struct IPv6Address(Equatable, Writable, _Host):
    """Own 16 network-order octets. Literal syntax excludes brackets and zones.

    Accept one optional nonempty compressed gap and a final dotted quad.
    Use bounded time and constant scratch without retaining references.
    """

    var _bytes: SIMD[.uint8, 16]

    @staticmethod
    def parse(data: ImmSpan[UInt8, _]) raises IPAddressError -> Self:
        """Parse a complete unbracketed IPv6 literal."""
        return Self(_six(data))

    @staticmethod
    def parse(text: StringSpan) raises IPAddressError -> Self:
        """Read a complete literal as UTF-8 bytes."""
        return Self.parse(text.as_bytes())

    @staticmethod
    def from_ipv4(address: IPv4Address) -> Self:
        """Map one IPv4 address to ::ffff:a.b.c.d."""
        var data = SIMD[.uint8, 16](0)
        data[10] = 255
        data[11] = 255
        var v = address.octets()
        comptime for j in range(4):
            data[12 + j] = v[j]
        return Self(data)

    def is_v4_mapped(self) -> Bool:
        """Test the 80 zero bits followed by 16 one bits of a mapped address."""
        comptime for j in range(10):
            if self._bytes[j]:
                return False
        return self._bytes[10] == 255 and self._bytes[11] == 255

    def octets(self) -> SIMD[.uint8, 16]:
        """Return the sixteen octets by value."""
        return self._bytes

    def __eq__(self, other: Self) -> Bool:
        return self._bytes == other._bytes

    @inline(.always)
    def _render(self) -> _Text:
        var mapped = self.is_v4_mapped()
        var stop = 6 if mapped else 8
        var best = 0
        var gap = 0
        var run = 0
        var words = SIMD[.uint16, 8](0)
        comptime for j in range(8):
            words[j] = (UInt16(self._bytes[2 * j]) << 8) | UInt16(
                self._bytes[2 * j + 1]
            )
        for i in range(stop):
            run = run + 1 if words[i] == 0 else 0
            if run > best:
                best = run
                gap = i + 1 - run
        var t = _Text()
        var i = 0
        while i < stop:
            if best and i == gap:
                t.append(58)
                t.append(58)
                i += best
            else:
                if i and i != gap + best:
                    t.append(58)
                t.group(words[i])
                i += 1
        if mapped:
            t.append(58)
            t.dotted((UInt32(words[6]) << 16) | UInt32(words[7]))
        return t^

    def format_to(self, output: MutSpan[UInt8, _]) raises IPAddressError -> Int:
        """Write up to 39 lowercase bytes, leaving a short destination intact.
        """
        return self._render().store(output)

    def write_to(self, mut writer: Some[Writer]):
        """Compress the first longest run, including a lone zero as in Boost.URL.
        """
        self._render().emit(writer)
