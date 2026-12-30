"""Independent exact arithmetic and standard library hex digits."""
from std.memory import bitcast
from std.testing import assert_equal
from datastructures import hex_float_string


def model[d: DType](x: Scalar[d]) -> String:
    var value = abs(Float64(x))
    var text = String()
    if bitcast[.uint64](Float64(x)) >> 63:
        text += "-"
    var e = 0
    var floor = -126 if d == DType.float32 else -1022
    if value != 0:
        while value >= 2:
            value *= 0.5
            e += 1
        while value < 1 and e > floor:
            value *= 2
            e -= 1
    text += hex(Int(value), prefix="")
    value -= Float64(Int(value))
    if value != 0:
        text += "."
        while value != 0:
            value *= 16
            var digit = Int(value)
            text += hex(digit, prefix="")
            value -= Float64(digit)
    text += "p"
    if e >= 0:
        text += "+"
    text.write(e)
    return text^


def check[d: DType](x: Scalar[d]) raises:
    var expected = model(x)
    var upper = expected.upper()
    comptime for w in [1, 4, 8]:
        assert_equal(hex_float_string[w](x), expected)
        assert_equal(hex_float_string[w, True](x), upper)
