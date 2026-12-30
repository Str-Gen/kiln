"""Direct integer weights with independent one-pixel border extension."""
from std.collections import ImmSpan
from datastructures import EdgeMode, GrayView


def pixels(image: GrayView[_]) raises -> List[Int16]:
    var out = List[Int16]()
    for y in range(image.height()):
        for x in range(image.width()):
            out.append(Int16(image[x, y]))
    return out^


def _edge(i: Int, n: Int, mode: EdgeMode) -> Int:
    if 0 <= i < n:
        return i
    if mode == EdgeMode.zero:
        return -1
    if n == 1:
        return 0
    if mode == EdgeMode.clamp:
        return 0 if i < 0 else n - 1
    return 1 if i < 0 else n - 2


def derivative[
    horizontal: Bool
](data: ImmSpan[Int16, _], w: Int, h: Int, mode: EdgeMode) -> List[Int16]:
    var out = List[Int16]()
    for y in range(h):
        for x in range(w):
            var total = 0
            for j in range(-1, 2):
                for i in range(-1, 2):
                    var xx = _edge(x + i, w, mode)
                    var yy = _edge(y + j, h, mode)
                    if xx >= 0 and yy >= 0:
                        var factor = (
                            i * (2 - abs(j)) if horizontal else j * (2 - abs(i))
                        )
                        total += factor * Int(data[yy * w + xx])
            out.append(Int16(total))
    return out^


def generated(n: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=n)
    var state = UInt64(20261230)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(UInt8(state >> 56))
    return data^
