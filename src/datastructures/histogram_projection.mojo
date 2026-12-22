"""Checked marginal counts. See docs/blue1/histogram_projection.md."""

from .dense_histogram_2d import DenseHistogram2D
from .sparse_histogram_2d import SparseHistogram2D
from .histogram import _add_count
from .integer_histogram import IntegerHistogram


def _project[
    rows: Bool
](
    h: DenseHistogram2D, row_flows: Bool, column_flows: Bool
) raises -> IntegerHistogram:
    var r = h.row_axis()
    var c = h.column_axis()
    var axis = r if rows else c
    var result = IntegerHistogram(axis.low(), axis.high())
    for i in range(-Int(row_flows), len(r) + Int(row_flows)):
        for j in range(-Int(column_flows), len(c) + Int(column_flows)):
            # Use bin coordinates directly. A flow bin need not have an
            # Int coordinate representative (e.g. low is Int.min).
            var slot = (i if rows else j) + 1
            _add_count(result._counts, slot, h.count(i, j))
    return result^


def _project[
    rows: Bool
](
    h: SparseHistogram2D, row_flows: Bool, column_flows: Bool
) raises -> IntegerHistogram:
    var r = h.row_axis()
    var c = h.column_axis()
    var axis = r if rows else c
    var result = IntegerHistogram(axis.low(), axis.high())
    for cell in h.occupied():
        if not row_flows and not (0 <= cell.row < len(r)):
            continue
        if not column_flows and not (0 <= cell.column < len(c)):
            continue
        var slot = (cell.row if rows else cell.column) + 1
        _add_count(result._counts, slot, cell.count)
    return result^


def project_rows(
    h: DenseHistogram2D, *, row_flows: Bool = True, column_flows: Bool = True
) raises -> IntegerHistogram:
    """Own checked row totals of borrowed h in O((R+2)(C+2)) time.

    Each False flag excludes both flows on that axis. Overflow raises
    without mutation. O(R+1) output. Empty counts give zero totals.
    """
    return _project[True](h, row_flows, column_flows)


def project_columns(
    h: DenseHistogram2D, *, row_flows: Bool = True, column_flows: Bool = True
) raises -> IntegerHistogram:
    """As project_rows on dense h, retaining columns with O(C+1) output."""
    return _project[False](h, row_flows, column_flows)


def project_rows(
    h: SparseHistogram2D, *, row_flows: Bool = True, column_flows: Bool = True
) raises -> IntegerHistogram:
    """Own row totals of borrowed h in O(k+R+1) time with O(R+1) output.

    Each False flag excludes both flows on that axis. Invalid layout or
    sum overflow raises unchanged. Zero input gives zero totals.
    """
    return _project[True](h, row_flows, column_flows)


def project_columns(
    h: SparseHistogram2D, *, row_flows: Bool = True, column_flows: Bool = True
) raises -> IntegerHistogram:
    """As project_rows on sparse h in O(k+C+1) time with O(C+1) output."""
    return _project[False](h, row_flows, column_flows)
