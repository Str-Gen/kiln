"""Deterministic binary keys, finite IEEE data and integer selection streams."""

from std.memory import bitcast


def byte_keys(n: Int, mode: Int) -> List[List[UInt8]]:
    var out = List[List[UInt8]](capacity=n)
    for i in range(n):
        var t = i % 23 if mode == 2 else i
        var size = t % 19
        if mode == 1:
            size = 257 + i % 11
        elif mode == 2:
            size = t % 7
        elif mode == 3:
            size = i % 65
        elif mode == 4:
            size = 79
        var item = List[UInt8](capacity=size)
        for j in range(size):
            var b = UInt8(t * 97 + j * 37 + ((t + 11) * (j + 1)) % 251)
            if mode == 1 and j < 257:
                b = UInt8((j % 2) * 255)
            elif mode == 3:
                b = 0
            item.append(b)
        out.append(item^)
    return out^


def finite_values[dtype: DType](n: Int, mode: Int) -> List[Scalar[dtype]]:
    var out = List[Scalar[dtype]](capacity=n)
    var state = UInt64(20261224)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Scalar[dtype](Int(state >> 44) - 524288) / 16
        if mode == 1:
            x = Scalar[dtype](n // 2 - i)
        elif mode == 2:
            x = Scalar[dtype](Int(state >> 60) - 8)
        elif mode == 3:
            # Clear one exponent bit to exclude all NaNs and infinities.
            comptime if dtype == .float32:
                x = bitcast[dtype](UInt32(state >> 32) & UInt32(0xFEFFFFFF))
            else:
                x = bitcast[dtype](state & UInt64(0xFFDFFFFFFFFFFFFF))
            if x == 0:
                x = 0
        elif mode == 4:
            x = Scalar[dtype](i - n // 2)
        out.append(x)
    return out^


def readings(n: Int, mode: Int) -> List[Int]:
    var out = List[Int](capacity=n)
    var state = UInt64(20261224)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 0:
            out.append(Int(state >> 44) - 524288)
        elif mode == 1:
            out.append(n - i)
        elif mode == 2:
            out.append(Int(state >> 60) - 8)
        elif mode == 3:
            out.append(i)
        else:
            out.append(11)
    return out^
