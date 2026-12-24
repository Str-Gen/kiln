"""Token distributions and length schedules for complete traversal and early exit."""


def needle(g: Int) -> List[UInt8]:
    comptime lengths = [0, 1, 1, 2, 3, 7, 8, 9, 33, 65, 2, 17]
    var m = 0
    comptime for k in range(12):
        if g == k:
            comptime count = lengths[k]
            m = count
    var y = List[UInt8](length=m, fill=97)
    for j in range(m):
        if g == 1:
            y[j] = 44
        elif g == 2:
            y[j] = 120
        elif g == 3:
            y[j] = StringSpan(",+").as_bytes()[j]
        elif g == 4:
            y[j] = 0 if j == 1 else 97
        elif g == 6:
            y[j] = StringSpan("a::b=+c!").as_bytes()[j]
        elif g == 7:
            y[j] = StringSpan("blah:boo+").as_bytes()[j]
        elif g == 8:
            y[j] = UInt8(97 + j % 2)
        elif g == 9:
            y[j] = 98 if j == 1 else 97
        elif g == 10:
            y[j] = StringSpan(" \t").as_bytes()[j]
        elif g == 11:
            y[j] = UInt8(79 * j + 19)
    return y^


def corpus(n: Int, g: Int, offset: Int) -> List[UInt8]:
    var y = List[UInt8](length=n + offset + 1, fill=126)
    var pat = needle(g)
    var state = UInt64(379)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var v = UInt8(97)
        if g == 1:
            v = 44
        elif g == 2:
            v = 43
        elif g == 3:
            v = StringSpan("a,,++o,+ ").as_bytes()[i % 9]
        elif g == 4:
            var u = state >> 62
            v = UInt8(255 if u == 0 else 0 if u == 1 else 97)
        elif g == 5 and i % 18 == 0:
            v = 46
        elif g == 6:
            v = pat[i % 8]
        elif g == 7:
            v = pat[i % 223] if i % 223 < 9 else 122
        elif g == 8:
            v = UInt8(97 + i % 2)
        elif g == 9 and n >= 65 and i == n - 64:
            v = 98
        elif g == 10:
            v = UInt8(
                120 if i % 71
                == 66 else 121 if i % 71
                == 67 else 9 if i % 2 else 32
            )
        elif g == 11:
            v = UInt8(state >> 56)
        y[i + offset] = v
    return y^


def schedule(g: Int) -> List[Int]:
    if g % 6 == 0:
        return [1]
    if g % 6 == 1:
        return [3]
    if g % 6 == 2:
        return [0, 2, 3, 0, 1, 0, 5]
    if g % 6 == 3:
        return [64, 33, 17, 1, 0, 8, 2, 4, 32]
    if g % 6 == 4:
        return [257]
    var sizes = List[Int]()
    for j in range(17 if g == 5 else 129):
        sizes.append((j * 11 + 3) % 23)
    return sizes^


def filling(mode: Int) -> List[UInt8]:
    if mode == 1:
        return List[UInt8]()
    if mode == 2:
        return [35]
    return [58, 58, 0, 43, 43]
