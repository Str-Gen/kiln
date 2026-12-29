"""Fixed-domain vertex properties independent of graph ownership."""

from std.collections import ImmSpan, Span
from std.sys import size_of
from .hash_map import HashMap
from .property_map import WritablePropertyMap
from ._fold_hash import _fold_hash


trait ReadableVertexMap(Sized):
    """Integer keys in [0,len(self)). The domain stays fixed.

    Reads must leave the map unchanged. Each successful read returns
    a copy of the value, or None for a valid key with no value.
    """

    comptime Value: Copyable & Deinitable

    def get(self, vertex: Int) raises -> Optional[Self.Value]:
        """Read a property. Reject vertices outside the domain."""
        ...


trait WritableVertexMap(ReadableVertexMap):
    """Readable vertex map supporting individual assignments."""

    def put(mut self, vertex: Int, var value: Self.Value) raises:
        """Consume a value, inserting or replacing it. Reject invalid keys."""
        ...


trait _GroupedVertexMap(WritableVertexMap):
    def _gather[
        width: Int
    ](self, vertices: ImmSpan[Int, _]) raises -> List[Self.Value]:
        ...


def _check_vertex(v: Int, count: Int) raises:
    if v < 0 or v >= count:
        raise Error("vertex outside the property map")


struct DenseVertexMap[T: Copyable & Deinitable](
    Copyable, Movable, WritablePropertyMap, WritableVertexMap
):
    """Own one value per vertex, with O(1) access plus copy costs.

    Copies take O(n) time and space under constant-time element copies.
    End all value and storage borrows before moving or replacing the map.
    """

    comptime Key = Int
    comptime Value = Self.T

    var _values: List[Self.T]

    def __init__(out self, var values: List[Self.T]):
        """Take the entire list in O(1). The list may be empty."""
        self._values = values^

    def __init__(out self, count: Int, *, fill: Self.T) raises:
        """Copy fill count times. Reject negative or overflowing sizes."""
        if count < 0 or count > Int.max // max(1, size_of[Self.T]()):
            raise Error("invalid dense vertex map length")
        self._values = List[Self.T](length=count, fill=fill.copy())

    def __len__(self) -> Int:
        """Return the domain size in O(1)."""
        return len(self._values)

    def get(self, vertex: Int) raises -> Optional[Self.T]:
        """Copy a valid entry in O(1) plus copying. Invalid IDs raise."""
        _check_vertex(vertex, len(self))
        return Optional[Self.T](self._values[vertex].copy())

    def put(mut self, vertex: Int, var value: Self.T) raises:
        """Replace one value in O(1). Consume the input even on a bad ID."""
        _check_vertex(vertex, len(self))
        self._values[vertex] = value^

    def at(ref self, vertex: Int) raises -> ref[self._values[0]] Self.T:
        """Lend a valid entry with owner mutability in O(1). Bad IDs raise."""
        _check_vertex(vertex, len(self))
        return self._values[vertex]

    def values(ref self) -> type_of(Span(self._values)):
        """Lend the entire storage in O(1), including an empty span."""
        return Span(self._values)


def _vertex_digest(vertex: Int) -> UInt64:
    return _fold_hash[1](UInt64(vertex))


struct SparseVertexMap[T: Copyable & Deinitable, probe_width: Int = 1](
    Copyable, Movable, WritablePropertyMap, _GroupedVertexMap
):
    """Own properties only for assigned IDs. Missing keys stay absent on read.

    Copy in O(C+1) time and space for table capacity C. End borrows
    before updates, removal, reservation, move or destruction. Width
    1, 8, 16, 32 or 64 selects the HashMap probe implementation.
    """

    comptime Key = Int
    comptime Value = Self.T
    comptime _Table = HashMap[Int, Self.T, _vertex_digest, Self.probe_width]

    var _count: Int
    var _table: Self._Table

    def __init__(out self, count: Int) raises:
        """Start empty in O(1). Require a nonnegative vertex count."""
        if count < 0:
            raise Error("negative vertex domain")
        self._count = count
        self._table = Self._Table()

    def __len__(self) -> Int:
        """Return the domain size, including missing keys, in O(1)."""
        return self._count

    def mapped_count(self) -> Int:
        """Return the number of assigned vertices in O(1)."""
        return len(self._table)

    def reserve(mut self, count: Int) raises:
        """Reserve for count live keys. Require 0 <= count <= len(self).

        Reject unrepresentable capacity. Same rehash bounds as HashMap.
        """
        if count < 0 or count > self._count:
            raise Error("property reservation outside vertex domain")
        self._table.reserve(count)

    def get(self, vertex: Int) raises -> Optional[Self.T]:
        """Copy an assignment or return None for an unassigned vertex.

        Invalid IDs raise. Expected O(1), worst O(C+1), plus copying.
        """
        _check_vertex(vertex, self._count)
        return self._table.get(vertex)

    def put(mut self, vertex: Int, var value: Self.T) raises:
        """Consume and assign a value. Invalid ID or capacity raises.

        Expected amortized O(1). Rehash bounds follow HashMap.
        """
        _check_vertex(vertex, self._count)
        _ = self._table.insert(vertex, value^)

    def at(
        ref self, vertex: Int
    ) raises -> ref[self._table._slots[0].entry.value().value] Self.T:
        """Lend a property. Invalid or absent vertices raise.

        Expected O(1), worst O(C+1). Owner mutability is preserved.
        """
        _check_vertex(vertex, self._count)
        return self._table.borrow_value(vertex)

    def _gather[
        width: Int
    ](self, vertices: ImmSpan[Int, _]) raises -> List[Self.T]:
        var result = List[Self.T](capacity=len(vertices))
        var src = vertices.unsafe_ptr()
        var i = 0
        while i <= len(vertices) - width:
            # SAFETY: this full block lies within the input span.
            var v = src.unsafe_load[width=width](i)
            if v.cast[.uint]().ge(UInt(self._count)).reduce_or():
                raise Error("vertex outside the property map")
            var digests = _fold_hash[width](v.cast[.uint64]())
            comptime if Self.probe_width > 1:
                comptime for j in range(width):
                    self._table._prefetch_home(digests[j])
            comptime for j in range(width):
                var value = self._table._get_hashed(Int(v[j]), digests[j])
                if not value:
                    raise Error("unassigned vertex property")
                result.append(value.take())
            i += width
        while i < len(vertices):
            result.append(self.at(vertices[i]).copy())
            i += 1
        return result^

    def remove(mut self, vertex: Int) raises -> Bool:
        """Erase one assignment. Return False for a hole. Invalid IDs raise.

        Expected amortized O(1). Rehash bounds follow HashMap.
        """
        _check_vertex(vertex, self._count)
        return self._table.remove(vertex)


def _check_layout_width[width: Int]():
    comptime assert width in (1, 2, 4, 8, 16), "invalid vertex width"


def _dense_gather[
    width: Int
](values: ImmSpan[Int, _], vertices: ImmSpan[Int, _]) raises -> List[Int]:
    var n = len(vertices)
    if n and not len(values):
        raise Error("vertex outside the property map")
    var valid = SIMD[.bool, width](fill=True)
    var tail_valid = True
    # SAFETY: fill every slot, even on invalid input. No partial
    # result escapes or is read before every request has been checked.
    var selected = List[Int](unsafe_uninit_length=n)
    var i = 0
    var ids = vertices.unsafe_ptr()
    var src = values.unsafe_ptr()
    var dst = selected.unsafe_ptr()
    while i <= n - width:
        # SAFETY: the span contains an entire group, possibly unaligned.
        var block = ids.unsafe_load[width=width](i)
        # A negative Int viewed as UInt exceeds any valid length.
        var ok = block.cast[.uint]().lt(UInt(len(values)))
        valid &= ok
        var safe = ok.select(block, SIMD[.int, width](0))
        # SAFETY: dense storage is nonempty here. All invalid lanes
        # use vertex zero, repeats are safe and i+width <= n.
        dst.unsafe_store[width=width](i, src.unsafe_gather[width=width](safe))
        i += width
    while i < n:
        var v = vertices[i]
        if v < 0 or v >= len(values):
            tail_valid = False
            v = 0
        # SAFETY: i<n, and v is valid or the same safe substitution.
        dst.unsafe_store(i, values[v])
        i += 1
    if not tail_valid or not valid.reduce_and():
        raise Error("vertex outside the property map")
    return selected^


def gather_vertex_properties[
    Map: ReadableVertexMap, //, width: Int = 1
](properties: Map, vertices: ImmSpan[Int, _]) raises -> List[Map.Value]:
    """Copy properties in request order. Reject missing or invalid keys.

    Both inputs stay unchanged. Allow repeats and an empty request.
    O(k) reads, O(k) owned result and O(width) extra space. Width
    1, 2, 4, 8 or 16 groups dense Int reads or sparse vertex hashes.
    Other maps use get.
    """
    _check_layout_width[width]()
    if len(vertices) > Int.max // max(1, size_of[Map.Value]()):
        raise Error("property output is too large")
    comptime if width > 1 and Map == DenseVertexMap[Int]:
        return rebind_var[List[Map.Value]](
            _dense_gather[width](
                rebind[DenseVertexMap[Int]](properties).values(), vertices
            )
        )
    elif width > 1 and conforms_to(Map, _GroupedVertexMap):
        return properties._gather[width](vertices)
    else:
        var result = List[Map.Value](capacity=len(vertices))
        for vertex in vertices:
            var value = properties.get(vertex)
            if not value:
                raise Error("unassigned vertex property")
            result.append(value.take())
        return result^


def scatter_vertex_properties[
    Map: WritableVertexMap, //
](
    mut properties: Map,
    vertices: ImmSpan[Int, _],
    values: ImmSpan[Map.Value, _],
) raises:
    """Assign borrowed values in input order. Later duplicates win.

    Check equal lengths and every vertex before mutation. On a subsequent
    put failure earlier writes remain. Empty is a no-op. Use O(k) checks,
    copies and writes with O(1) additional storage beyond map growth.
    """
    if len(vertices) != len(values):
        raise Error("vertex and property lengths differ")
    for v in vertices:
        _check_vertex(v, len(properties))
    for i in range(len(vertices)):
        properties.put(vertices[i], values[i].copy())
