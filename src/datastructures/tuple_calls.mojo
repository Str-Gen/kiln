"""Call ordinary functions with heterogeneous argument lists."""

from std.builtin._enum import __TupleLike
from std.builtin.rebind import downcast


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
