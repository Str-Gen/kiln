"""Flat models and access checks for borrowed matrices."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import MatrixView, MatrixError


def _check_const(
    data: ImmSpan[Int, _], rows: Int, cols: Int, pitch: Int
) raises:
    var view = MatrixView(data, rows, cols, row_stride=pitch, offset=1)
    var other = view.transpose()
    assert_equal(view.rows(), rows)
    assert_equal(view.cols(), cols)
    assert_equal(other.rows(), cols)
    assert_equal(other.cols(), rows)
    var twice = other.transpose()
    for i in range(rows):
        var direct = data[1 + i * pitch : 1 + i * pitch + cols]
        for j in range(cols):
            assert_equal(view[i, j], direct[j])
            assert_equal(other[j, i], direct[j])
            assert_equal(twice[i, j], direct[j])


def test_matrix_view_guarded_layouts() raises:
    for rows in range(10):
        for cols in range(12):
            for pad in range(5):
                var pitch = cols + pad
                var values = List[Int]()
                for k in range(2 + pitch * rows):
                    values.append(k)
                _check_const(values, rows, cols, pitch)
                var a = MatrixView(
                    Span(values), rows, cols, offset=1, row_stride=pitch
                )
                var b = a.transpose()
                for j in range(cols):
                    for i in range(rows):
                        b[j, i] = -a[i, j]
                assert_equal(values[0], 0)
                for k in range(1, len(values) - 1):
                    var guard_cell = (k - 1) % pitch >= cols
                    assert_equal(values[k], k if guard_cell else -k)
                assert_equal(values[len(values) - 1], len(values) - 1)


def test_matrix_view_stride_collision_oracle() raises:
    var flat = List[Int]()
    for k in range(33):
        flat.append(k)
    for n in range(1, 6):
        for m in range(1, 6):
            for a in range(-4, 5):
                for b in range(-4, 5):
                    var seen = List[Int]()
                    var valid = True
                    for i in range(n):
                        for j in range(m):
                            var pos = 16 + i * a + j * b
                            valid = (
                                valid
                                and pos >= 0
                                and pos < len(flat)
                                and pos not in seen
                            )
                            seen.append(pos)
                    var accepted = False
                    try:
                        var v = MatrixView(
                            Span(flat),
                            n,
                            m,
                            offset=16,
                            row_stride=a,
                            col_stride=b,
                        )
                        accepted = True
                        assert_true(valid)
                        for i in range(n):
                            for j in range(m):
                                assert_equal(v[i, j], seen[i * m + j])
                    except:
                        assert_true(not accepted and not valid)


def test_matrix_view_signed_slices_and_aliases() raises:
    var cells = List[Int]()
    for k in range(99):
        cells.append(k)
    var matrix = MatrixView(Span(cells), 9, 11)
    var s = matrix.slice(8, 1, 5, 4, row_step=-2, col_step=3)
    assert_equal(s.row_stride(), -22)
    assert_equal(s.col_stride(), 3)
    var t = s.transpose().slice(3, 4, 4, 3, row_step=-1, col_step=-2)
    for i in range(4):
        for j in range(3):
            assert_equal(t[i, j], 44 * j + 10 - 3 * i)
            t[i, j] = -t[i, j]
            assert_equal(matrix[4 * j, 10 - 3 * i], -(44 * j + 10 - 3 * i))
    var words: List[String] = ["a", "b", "c", "d"]
    var w = MatrixView(Span(words), 2, 2)
    var reversed_view = w.slice(1, 1, 2, 2, row_step=-1, col_step=-1)
    reversed_view[0, 0] = String("changed")
    assert_equal(w[1, 1], "changed")
    assert_equal(words[3], "changed")


def test_matrix_view_empty_and_checked_boundaries() raises:
    var flat: List[Int] = [2, 3, 7, 11, 13, 17]
    var v = MatrixView(Span(flat), 2, 3)
    var empty = v.slice(2, 3, 0, 0)
    assert_equal(empty.rows(), 0)
    assert_equal(empty.cols(), 0)
    var z = MatrixView(
        Span(flat), Int.max, 0, offset=len(flat), row_stride=Int.min
    )
    assert_equal(z.transpose().cols(), Int.max)
    var unit = MatrixView(
        Span(flat), 1, 1, row_stride=Int.min, col_stride=Int.max
    )
    assert_equal(
        unit.slice(0, 0, 1, 1, row_step=Int.max, col_step=Int.min)[0, 0], 2
    )
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = MatrixView(Span(flat), -1, 2)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(Span(flat), 2, 2, row_stride=1, col_stride=1)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = v.slice(0, 0, 2, 1, row_step=0)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = MatrixView(Span(flat), Int.max, Int.max)
    for bad in [Int.min, -1, Int.max]:
        with assert_raises(error=MatrixError.storage_bounds()):
            _ = MatrixView(Span(flat), 0, 1, offset=bad)
        with assert_raises(error=MatrixError.storage_bounds()):
            _ = MatrixView(Span(flat), 2, 3, row_stride=bad)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = v[bad, 1]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            v[0, bad] = 54
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = v.slice(0, 0, 1, 2, col_step=bad)
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = empty[0, 0]
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = v.slice(2, 0, 1, 1)
    assert_equal(flat[0], 2)
    assert_equal(flat[5], 17)


@fieldwise_init
struct _Entry(Movable):
    var field: Int


def test_matrix_view_noncopyable_and_interleaved() raises:
    var entries = List[_Entry]()
    for k in range(1100):
        entries.append(_Entry(k))
    # Interleaved columns are distinct even though the row spans overlap.
    var interleaved = MatrixView(
        Span(entries), 260, 2, row_stride=2, col_stride=513
    )
    var copy = interleaved
    copy[257, 1].field = 39
    assert_equal(entries[1027].field, 39)
    assert_equal(interleaved.transpose()[1, 257].field, 39)
    assert_equal(copy[256, 1].field, 1025)
    assert_equal(interleaved[257, 0].field, 514)
    # A displacement of two rows equals three columns.
    var valid = MatrixView(Span(entries), 2, 4, row_stride=6, col_stride=4)
    assert_equal(valid[1, 3].field, 18)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(Span(entries), 3, 4, row_stride=6, col_stride=4)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(
            Span(entries), 3, 4, offset=12, row_stride=-6, col_stride=4
        )
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = valid.slice(0, 0, Int.max, 2, row_step=Int.max)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = valid.slice(0, 0, -1, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
