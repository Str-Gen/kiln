from datastructures import checked_float_cast, FloatCastMode


def main() raises:
    var cents = UInt64(16_777_217)
    try:
        _ = checked_float_cast[.float32, .exact](cents)
    except err:
        print(err)
    print(checked_float_cast[.float64, FloatCastMode.exact](cents))
    print(checked_float_cast[.float16, .saturating](Int32(-80_000)))
