"""Time packing separately from scalar and packed three-valued operations."""

from std.benchmark import black_box, keep
from datastructures import TriBool, TriBoolColumn
from value_inputs import step, state, code
from value_timing import header, measure


def packed[width: Int](result: TriBoolColumn) -> UInt64:
    keep(result)
    return UInt64(result.count[width](.true_value)) + 2 * UInt64(
        result.count[width](.unknown)
    )


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        var a = List[TriBool](capacity=n)
        var b = List[TriBool](capacity=n)
        var s = UInt64(109)
        for i in range(n):
            s = step(s)
            a.append(state(i // 3 if i < 9 else Int(s % 3)))
            b.append(state(i % 3 if i < 9 else Int((s >> 32) % 3)))
        var x = TriBoolColumn(a)
        var y = TriBoolColumn(b)
        for sample in range(-2, 7):

            def build() raises {a} -> UInt64:
                return packed[1](TriBoolColumn(black_box(a)))

            measure(0, n, 0, sample, build)
            comptime for mode in [1, 2, 3, 4]:

                def plain() raises {a, b} -> UInt64:
                    var result = List[TriBool](capacity=len(a))
                    ref left = black_box(a)
                    ref right = black_box(b)
                    for i in range(len(a)):
                        comptime if mode == 1:
                            result.append(left[i] & right[i])
                        elif mode == 2:
                            result.append(left[i] | right[i])
                        elif mode == 3:
                            result.append(left[i].logical_equal(right[i]))
                        else:
                            result.append(~left[i])
                    keep(result)
                    var sum = UInt64(0)
                    for v in result:
                        sum += UInt64(code(v))
                    return sum

                measure(mode, n, 0, sample, plain)
                for turn in range(4):
                    comptime for j in range(4):
                        if (turn + sample + 2) % 4 == j:
                            comptime w = 1 << j

                            def column() raises {x, y} -> UInt64:
                                ref lhs = black_box(x)
                                ref rhs = black_box(y)
                                comptime if mode == 1:
                                    return packed[w](lhs.logical_and[w](rhs))
                                elif mode == 2:
                                    return packed[w](lhs.logical_or[w](rhs))
                                elif mode == 3:
                                    return packed[w](lhs.logical_equal[w](rhs))
                                else:
                                    return packed[w](lhs.logical_not[w]())

                            measure(mode, n, w, sample, column)
