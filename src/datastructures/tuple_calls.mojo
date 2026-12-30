"""Call ordinary functions with heterogeneous argument lists."""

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
        *Args: Movable & Deinitable
    ](f: Self.F, fields: Tuple[*Self.Ts], *prefix: *Args) raises -> Self.R:
        # Keep each pack borrowed. At depth i the pack is fields[0:i].
        comptime if Args.length == Self.Ts.length:
            # The compiler treats the two packs as distinct even at full
            # length. Prove element equality before refining the signature.
            comptime for i in range(Args.length):
                comptime assert Args[i] == Self.Ts[i]
            comptime Target = downcast[
                Self.F, def(*values: *Args) raises -> Self.R
            ]
            return _call(rebind[Target](f), *prefix)
        else:
            return Self.feed(f, fields, *prefix, fields[Args.length])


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
