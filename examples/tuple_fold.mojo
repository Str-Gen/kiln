"""Fold a record into a label, then change accumulator type per field."""

from std.builtin.rebind import rebind_var
from datastructures import TupleFold, tuple_fold


def main() raises:
    comptime Row = Tuple[String, Int]
    var row = Row("job", 42)

    def label[i: Int](var s: String, field: Row.Ts[i]) raises -> String:
        comptime if i == 0:
            s += rebind[String](field)
        else:
            s += String(rebind[Int](field))
        return s^

    print(tuple_fold(row, String("#"), label))
    comptime Chain = TupleFold[Int, String, Tuple[String, Int]]

    def step[
        i: Int
    ](var s: Chain.States[i], field: Row.Ts[i]) raises -> Chain.States[i + 1]:
        comptime if i == 0:
            var text = rebind[String](field) + String(rebind[Int](s))
            return rebind_var[Chain.States[i + 1]](text^)
        else:
            var out = (rebind[String](s).copy(), rebind[Int](field))
            return rebind_var[Chain.States[i + 1]](out^)

    print(Chain.apply(row, 7, step))
