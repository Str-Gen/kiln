from datastructures import checked_float_cast


def main() raises:
    var count = UInt64(16_777_217)
    print(checked_float_cast[.float32](count))
    print(checked_float_cast[.float64](count))
    print(checked_float_cast[.float16](Int32(-65504)))
    try:
        _ = checked_float_cast[.float16](UInt16(65505))
    except e:
        print(e)
