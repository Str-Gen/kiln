"""Reproducible paths for nearest-vertex, traversal and subdivision costs."""
from datastructures import IntPoint


def path(group: Int, n: Int, offset: Int) -> List[IntPoint]:
    # The first element is padding for a shifted borrowed slice.
    var p = List[IntPoint](capacity=n + 1)
    p.append(IntPoint(0, 0))
    for i in range(n):
        var u = i + offset
        var x = 11 * i + offset
        var y = (u * 53 + u * u * 7) % 97 - 48
        match group:
            case 1:
                y = 2 * x + (1 if u % 7 == 3 else 0)
            case 2:
                y = 70 if u % 2 else -70
            case 3:
                x = (u * 53 + 21) % 257
                y = (u * 47 + 13) % 91
            case 4:
                x = u // 7 * 5
                y = u // 7 % 11
            case 5:
                x = offset
                y = 4
            case 6:
                x = -1000000000 if u % 2 else 1000000000
                y = 1000000000 - u * 7919
            case 7:
                x = (u * 131 + 3) % 59 - 29
                y = (u * 157 + 37) % 29 - 14
            case 8:
                if i == n - 1:
                    x = offset
                    y = (offset * 53 + offset * offset * 7) % 97 - 48
            case 9:
                x = 3 * i
                y = 4 * i + offset
            case 10:
                var j = n - i - 1 if offset else i
                x = 11 * j
                y = (j * 53 + j * j * 7) % 97 - 48
            case 11:
                x = (i * i * 31 + 173 * i + 19 * offset * i + 7) % 4093
                y = (i * 167 + 97 * offset * i + 13) % 1021
            case _:
                pass
        p.append(IntPoint(x, y))
    return p^


def tolerance(group: Int) -> Float64:
    if group == 6:
        return 1093821.125
    if group == 9:
        return 0
    return 1 if group == 4 else 13.125


def limit(group: Int) -> Float64:
    if group == 6:
        return 700000000
    return 5 if group == 9 else 21.25
