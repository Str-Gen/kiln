"""Call ordinary functions with heterogeneous argument lists."""

from std.builtin._enum import __TupleLike
from std.builtin.rebind import downcast, rebind_var
from std.builtin.variadics import ParameterList


@inline(.always)
def _call[
    R: Movable, *Args: Movable & Deinitable, F: def(*values: *Args) raises -> R
](f: F, *values: *Args) raises -> R:
    return f(*values)


struct _Unpack[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
]:
    @staticmethod
    @inline(.always)
    def feed[
        P: __TupleLike, *Args: Movable & Deinitable
    ](f: Self.F, fields: P, *suffix: *Args) raises -> Self.R:
        # Complete a borrowed suffix by prepending the missing fields.
        comptime if Args.length == Self.Ts.length:
            # The compiler treats the two packs as distinct even at full
            # length. Prove element equality before refining the signature.
            comptime for i in range(Args.length):
                comptime assert Args[i] == Self.Ts[i]
            comptime Target = downcast[
                Self.F, def(*values: *Args) raises -> Self.R
            ]
            return _call(rebind[Target](f), *suffix)
        else:
            comptime i = Self.Ts.length - Args.length - 1
            comptime assert type_of(fields[i]) == Self.Ts[i]
            return Self.feed(f, fields, rebind[Self.Ts[i]](fields[i]), *suffix)


def unpack[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
](f: F, fields: Tuple[*Ts]) raises -> R:
    """Invoke f once with every field borrowed in order, even with zero fields.

    Forward the result or error. No fields are moved or invalidated. For
    arity k the unrolled expansion uses at most O(1+k²) reference slots
    and work before inlining, excluding f. No heap storage is needed.
    """
    return _Unpack[R, *Ts, F=F].feed(f, fields)


struct TuplePermutation[*order: Int]:
    """A zero-based compile-time permutation of all tuple positions."""

    comptime _Field[
        *Ts: Movable & Deinitable, idx: Int
    ]: Movable & Deinitable = Ts[idx]
    comptime _Result[*Ts: Movable & Deinitable] = Tuple[
        *Self.order.MapToType[Self._Field[*Ts, idx=_]]()
    ]

    @staticmethod
    def apply[
        *Ts: Movable & Deinitable
    ](var fields: Tuple[*Ts]) -> Self._Result[*Ts]:
        """Consume fields and return them in order, preserving their types.

        Reject non-permutations at compile time. Empty input yields an
        empty tuple. O(1+k) field transfers and temporary slots for k
        fields. Borrows into the old tuple expire with the transfer.
        """
        comptime assert (
            Self.order.length == Ts.length
        ), "wrong permutation length"
        comptime for i in range(Self.order.length):
            comptime assert (
                0 <= Self.order[i] < Ts.length
            ), "invalid field index"
            comptime for j in range(i):
                comptime assert (
                    Self.order[i] != Self.order[j]
                ), "duplicate field index"

        return Self._extract(fields^)

    @staticmethod
    def _extract[
        *Ts: Movable & Deinitable
    ](var fields: Tuple[*Ts]) -> Self._Result[*Ts]:
        # Both callers supply distinct in-bounds indices. Partial
        # selections leave the omitted values owned by their slots.
        comptime Cell[
            T: Movable & Deinitable
        ]: Movable & Deinitable & Defaultable = Optional[T]
        var slots = Tuple[*Ts.Map[Cell]()]()

        def store[i: Int](var field: Ts[i]) {mut slots}:
            rebind[Optional[Ts[i]]](slots[i]) = Optional[Ts[i]](field^)

        fields^.consume_elements(store)
        comptime Result = Self._Result[*Ts]

        def take[i: Int]() {mut slots} -> Result.Ts[i]:
            ref slot = rebind[Optional[Result.Ts[i]]](slots[Self.order[i]])
            return slot.take()

        return Result(init_with=take)


struct TupleSlice[first: Int, stop: Int]:
    """A contiguous zero-based half-open slice of tuple fields."""

    comptime _Index[i: Int]: Int = Self.first + i
    comptime _Valid[n: Int] = 0 <= Self.first <= Self.stop <= n
    # Keep an invalid range out of the return type's field lookup.
    comptime _Selection[n: Int] = TuplePermutation[
        *ParameterList.Tabulate[
            Self.stop - Self.first if Self._Valid[n] else 0,
            Self._Index[_],
        ]()
    ]

    @staticmethod
    def apply[
        *Ts: Movable & Deinitable
    ](var fields: Tuple[*Ts]) -> Self._Selection[Ts.length]._Result[*Ts]:
        """Consume the tuple and transfer fields in [first, stop) in order.

        Require 0 <= first <= stop <= arity at compile time. Drop
        unselected fields once. Empty slices return the empty tuple.
        Use O(1+arity) time and inline slots. End all input borrows
        before transfer.
        """
        comptime assert Self._Valid[Ts.length], "invalid tuple slice"
        return Self._Selection[Ts.length]._extract(fields^)


comptime _Arity[P: __TupleLike] = TypeList[
    Trait=AnyType, P.__element_types
].length
comptime _Remaining[
    P: __TupleLike, *Ts: Movable & Deinitable, i: Int
]: Movable & Deinitable = Ts[_Arity[P] + i]
comptime _Suffix[P: __TupleLike, *Ts: Movable & Deinitable] = TypeList.Tabulate[
    Ts.length - _Arity[P], _Remaining[P, *Ts, i=_]
]


@fieldwise_init
struct _Bound[
    R: Movable,
    *Ts: Movable & Deinitable,
    F: def(*values: *Ts) raises -> R,
    P: __TupleLike & Movable & Deinitable,
](Movable, def(*suffix: *_Suffix[P, *Ts]()) raises -> R):
    var _f: Self.F
    var _prefix: Self.P

    def __call__(self, *suffix: *_Suffix[Self.P, *Self.Ts]()) raises -> Self.R:
        return _Unpack[Self.R, *Self.Ts, F=Self.F].feed(
            self._f, self._prefix, *suffix
        )


def bind_front[
    R: Movable,
    *Ts: Movable & Deinitable,
    F: def(*values: *Ts) raises -> R,
    P: __TupleLike & Movable & Deinitable,
](var f: F, var prefix: P) -> _Bound[R, *Ts, F=F, P=P]:
    """Own f and its leading tuple. Require exact types, from zero to all.

    Store p leading fields inline with O(1+p) transfers. Borrow them and
    the remaining arguments on every call, forwarding results and errors
    as in unpack. Call even a fully bound adapter explicitly to invoke f.
    """
    comptime assert _Arity[P] <= Ts.length, "too many bound fields"
    comptime assert P == Tuple[*Ts.Slice[0, _Arity[P]]()], "wrong prefix types"
    return {f^, prefix^}


@fieldwise_init
struct _Fused[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
](Movable, def(Tuple[*Ts]) raises -> R):
    var _f: Self.F

    @inline(.always)
    def __call__(self, fields: Tuple[*Self.Ts]) raises -> Self.R:
        return unpack(self._f, fields)


def fused[
    R: Movable, *Ts: Movable & Deinitable, F: def(*values: *Ts) raises -> R
](var f: F) -> _Fused[R, *Ts, F=F]:
    """Own f in a unary callable accepting a borrowed tuple, possibly empty.

    Construction takes one move with inline storage. Each invocation has
    the same bounds, lifetime, result and error behavior as unpack.
    """
    return {f^}


@fieldwise_init
struct _Joint[A: __TupleLike, B: __TupleLike, oa: ImmOrigin, ob: ImmOrigin](
    Copyable, Movable, Sized
):
    """Two borrowed tuples, indexed as one."""

    var _left: Pointer[Self.A, Self.oa]
    var _right: Pointer[Self.B, Self.ob]
    comptime Fields = TypeList._Concat[
        Self.A.__element_types, Self.B.__element_types
    ]()

    def __len__(self) -> Int __accesses(none Self.oa, none Self.ob):
        """Return the combined arity in O(1)."""
        return Self.Fields.length

    def __getitem_param__[i: Int](self) -> ref[Self.oa, Self.ob] Self.Fields[i]:
        """Borrow field i in O(1) for a constant 0 <= i < len(self)."""
        comptime assert 0 <= i < Self.Fields.length
        comptime if i < _Arity[Self.A]:
            return rebind[Self.Fields[i]](self._left[][i])
        else:
            return rebind[Self.Fields[i]](self._right[][i - _Arity[Self.A]])


def tuple_join[
    oa: ImmOrigin, ob: ImmOrigin, A: __TupleLike, B: __TupleLike
](ref[oa] left: A, ref[ob] right: B) -> _Joint[A, B, oa, ob]:
    """Borrow two possibly empty tuples in left-to-right order.

    O(1) time and storage. Keep both owners alive and unchanged through
    the final use of the view or its fields. Neither operand is consumed.
    """
    return {Pointer(to=left), Pointer(to=right)}


comptime _At[P: __TupleLike, i: Int] = TypeList[
    Trait=AnyType, P.__element_types
]()[i]


def tuple_pairs[
    A: __TupleLike,
    B: __TupleLike,
    F: def[i: Int](left: _At[A, i], right: _At[B, i]) raises,
](left: A, right: B, visit: F) raises:
    """Visit borrowed field pairs in order, stopping at the first error.

    Require equal arity n at compile time. No calls on empty tuples.
    Keep prior effects on failure. O(1+n) time and O(1) runtime storage
    outside visit. No fields are moved or invalidated.
    """
    comptime assert _Arity[A] == _Arity[B], "unequal tuple arities"
    comptime for i in range(_Arity[A]):
        visit[i](rebind[_At[A, i]](left[i]), rebind[_At[B, i]](right[i]))


def tuple_fold[
    A: __TupleLike,
    S: Movable & Deinitable,
    F: def[i: Int](var state: S, x: _At[A, i]) raises -> S,
](row: A, var seed: S, step: F) raises -> S:
    """Consume one state, borrowing each field in order until the first error.

    Return the original seed on empty input. Effects survive failure.
    O(1+n) time and constant state slots, excluding step. No field moves.
    """
    comptime for i in range(_Arity[A]):
        seed = step[i](seed^, rebind[_At[A, i]](row[i]))
    return seed^


struct TupleFold[*States: Movable & Deinitable]:
    """The state types for all prefixes of a heterogeneous tuple."""

    @staticmethod
    def apply[
        A: __TupleLike,
        F: def[i: Int](
            var acc: Self.States[i], x: _At[A, i]
        ) raises -> Self.States[i + 1],
    ](row: A, var seed: Self.States[0], step: F) raises -> Self.States[
        Self.States.length - 1
    ]:
        """Borrow n fields in order and consume the seed. Require n+1 states.

        Return the seed unchanged for no fields. Stop on failure with
        prior effects retained. O(1+n) time and stack before inlining,
        measured in states and excluding callback work. No field moves.
        """
        comptime assert Self.States.length == _Arity[A] + 1, "wrong state count"
        return Self._fold[0](row, seed^, step)

    @staticmethod
    @inline(.always)
    def _fold[
        k: Int,
        A: __TupleLike,
        F: def[i: Int](
            var acc: Self.States[i], x: _At[A, i]
        ) raises -> Self.States[i + 1],
    ](row: A, var state: Self.States[k], step: F) raises -> Self.States[
        Self.States.length - 1
    ]:
        comptime if k + 1 == Self.States.length:
            return rebind_var[Self.States[Self.States.length - 1]](state^)
        else:
            var updated = step[k](state^, rebind[_At[A, k]](row[k]))
            return Self._fold[k + 1](row, updated^, step)
