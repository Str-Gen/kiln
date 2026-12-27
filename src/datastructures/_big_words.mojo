"""Unsigned base-2^32 magnitudes in little-endian word order."""


def _trim(mut words: List[UInt32]):
    while words and words[len(words) - 1] == 0:
        _ = words.pop()


def _compare_words(a: List[UInt32], b: List[UInt32]) -> Int:
    if len(a) != len(b):
        return 1 if len(a) > len(b) else -1
    for i in range(len(a) - 1, -1, -1):
        if a[i] != b[i]:
            return 1 if a[i] > b[i] else -1
    return 0


def _sum_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    # The caller puts the longer argument first.
    var result = List[UInt32](capacity=len(a) + 1)
    var carry = UInt64(0)
    for i in range(len(b)):
        carry += UInt64(a[i]) + UInt64(b[i])
        result.append(UInt32(carry))
        carry >>= 32
    for i in range(len(b), len(a)):
        carry += UInt64(a[i])
        result.append(UInt32(carry))
        carry >>= 32
    if carry:
        result.append(UInt32(carry))
    return result^


def _difference_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    # Requires a >= b. The high bit of the wrapped difference
    # distinguishes a borrow since both digits fit in 32 bits.
    var result = List[UInt32](capacity=len(a))
    var borrow = UInt64(0)
    for i in range(len(a)):
        var digit = UInt64(a[i]) - borrow
        if i < len(b):
            digit -= UInt64(b[i])
        result.append(UInt32(digit))
        borrow = digit >> 63
    _trim(result)
    return result^


def _pair_words(a: List[UInt32]) -> List[UInt64]:
    var outbuf = List[UInt64](capacity=(len(a) + 1) // 2)
    for i in range(0, len(a) - 1, 2):
        outbuf.append(UInt64(a[i]) | (UInt64(a[i + 1]) << 32))
    if len(a) % 2:
        outbuf.append(UInt64(a[len(a) - 1]))
    return outbuf^


def _paired_product(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    # The same bound used by the single-word loop, with B=2^64.
    # Pack explicitly, independent of host alignment and byte order.
    var x = _pair_words(a)
    var y = _pair_words(b)
    var z = List[UInt64](length=len(x) + len(y), fill=0)
    for i in range(len(x)):
        var digit = UInt128(x[i])
        if digit == 0:
            continue
        var carry = UInt128(0)
        for j in range(len(y)):
            carry += digit * UInt128(y[j]) + UInt128(z[i + j])
            z[i + j] = UInt64(carry)
            carry >>= 64
        z[i + len(y)] = UInt64(carry)
    return _unpair_words(z)


def _unpair_words(z: List[UInt64]) -> List[UInt32]:
    var words = List[UInt32](capacity=2 * len(z))
    for value in z:
        words.append(UInt32(value))
        words.append(UInt32(value >> 32))
    _trim(words)
    return words^


def _product_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    if not a or not b:
        return List[UInt32]()
    if len(a) >= 12:
        return _paired_product(a, b)
    var result = List[UInt32](length=len(a) + len(b), fill=0)
    for i in range(len(a)):
        var coefficient = UInt64(a[i])
        if coefficient == 0:
            continue
        var carry = UInt64(0)
        # With B=2^32, (B-1)^2 + (B-1) + (B-1) = UInt64.max.
        for j in range(len(b)):
            carry += coefficient * UInt64(b[j]) + UInt64(result[i + j])
            result[i + j] = UInt32(carry)
            carry >>= 32
        result[i + len(b)] = UInt32(carry)
    _trim(result)
    return result^


def _multiply_add_word(mut words: List[UInt32], factor: UInt32, addend: UInt32):
    var carry = UInt64(addend)
    for i in range(len(words)):
        carry += UInt64(words[i]) * UInt64(factor)
        words[i] = UInt32(carry)
        carry >>= 32
    if carry:
        words.append(UInt32(carry))


@inline(.always)
def _divide_word(mut words: List[UInt32], divisor: UInt32) -> UInt32:
    # Each new numerator uses a remainder strictly below divisor.
    var carry = UInt64(0)
    var d = UInt64(divisor)
    for i in range(len(words) - 1, -1, -1):
        var numerator = (carry << 32) | UInt64(words[i])
        words[i] = UInt32(numerator // d)
        carry = numerator % d
    _trim(words)
    return UInt32(carry)
