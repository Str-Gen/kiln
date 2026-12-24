"""Shared independent reference for integer text tests."""


def spelling[dtype: DType, //](value: Scalar[dtype], radix: Int) -> String:
    # Repeated single-digit division in a wider signed domain.
    comptime Wide = SIMD[DType.int128, 1]
    var x = Wide(value)
    var negative = x < 0
    if negative:
        x = -x
    var buffer = List[UInt8]()
    var alphabet = StringSpan("0123456789abcdefghijklmnopqrstuvwxyz").as_bytes()
    while True:
        buffer.append(alphabet[Int(x % Wide(radix))])
        x //= Wide(radix)
        if not x:
            break
    if negative:
        buffer.append(45)
    var result = List[UInt8]()
    for i in reversed(range(len(buffer))):
        result.append(buffer[i])
    # SAFETY: all characters come from the ASCII alphabet or minus sign.
    return String(unsafe_from_utf8=Span(result))
