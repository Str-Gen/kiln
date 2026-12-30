"""Single-threaded event delivery with connection-aware snapshots."""
from std.memory import ArcPointer
from .scope import on_scope_exit


enum SignalDeliveryError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid maximum depth or rejected nested delivery."""

    case invalid_depth
    case depth_limit


@fieldwise_init
struct _Status(Movable):
    var active: Bool
    var once: Bool
    var pending: Bool
    var blockers: Int
    var group: Int


@fieldwise_init
struct _Owner(Movable):
    # A negative count closes every link on owner destruction.
    var count: Int
    var depth: Int
    var limit: Int
    var pending: List[ArcPointer[_Status]]

    def finish(mut self):
        self.depth -= 1
        if self.depth or not len(self.pending):
            return
        for status in self.pending:
            # Immediate disconnect and one-shot callbacks may have won.
            if status[].active:
                status[].active = False
                self.count -= 1
        self.pending.clear()


@fieldwise_init
struct Connection(Copyable, Equatable, Movable):
    """Copyable identity of a single signal registration.

    Retain only status and owner bookkeeping. No callback or
    caller state is kept alive. Operations take O(1) time,
    amortized for deferred disconnection.
    """

    var _status: ArcPointer[_Status]
    var _owner: ArcPointer[_Owner]

    def __eq__(self, other: Self) -> Bool:
        """Compare identities even after disconnection."""
        return self._status is other._status

    def connected(self) -> Bool:
        """Check registration and owner lifetime, including blocked slots."""
        return self._status[].active and self._owner[].count >= 0

    def group(self) -> Int:
        """Return the last assigned group, including after disconnection."""
        return self._status[].group

    def blocked(self) -> Bool:
        """Return whether delivery would skip this connection."""
        return not self.connected() or self._status[].blockers > 0

    def pending_disconnect(self) -> Bool:
        """Check for a live link scheduled to disconnect after delivery."""
        return self.connected() and self._status[].pending

    def disconnect_after_delivery(self):
        """Disconnect at the end of the outermost call or now if idle.

        The listener remains eligible through nested calls unless
        disconnected immediately. Repeated requests are idempotent.
        """
        if not self.connected() or self._status[].pending:
            return
        if not self._owner[].depth:
            self.disconnect()
            return
        self._status[].pending = True
        self._owner[].pending.append(self._status.copy())

    def disconnect(self):
        """Disable delivery permanently. Repeated calls have no effect."""
        if self.connected():
            self._status[].active = False
            self._owner[].count -= 1


struct ScopedConnection(Movable):
    """Disconnect on drop or context exit. Use with for a lexical scope."""

    var _link: Connection
    var _armed: Bool

    def __init__(out self, link: Connection):
        """Share a connection and take responsibility for disconnecting it."""
        self._link = link.copy()
        self._armed = True

    def __init__(out self, *, deinit move: Self):
        self._link = move._link^
        self._armed = move._armed

    def __deinit__(deinit self):
        if self._armed:
            self._link.disconnect()

    def release(mut self) -> Connection:
        """Return the link and disarm the guard without disconnecting."""
        self._armed = False
        return self._link.copy()

    def __enter__(mut self):
        pass

    def __exit__(mut self):
        if self._armed:
            self._link.disconnect()
            self._armed = False

    def __exit__(mut self, err: Error) -> Bool:
        self.__exit__()
        return False


struct ConnectionBlock(Movable):
    """One independent vote to block a connection.

    Nest several guards. Only the last unblock allows delivery again.
    Use with for lexical lifetime, including when a callback raises.
    """

    var _link: Connection
    var _active: Bool

    def __init__(out self, link: Connection, *, initially_blocked: Bool = True):
        """Start blocked unless initially_blocked is false."""
        self._link = link.copy()
        self._active = initially_blocked
        if initially_blocked:
            self._link._status[].blockers += 1

    def __init__(out self, *, deinit move: Self):
        self._link = move._link^
        self._active = move._active

    def __deinit__(deinit self):
        self.unblock()

    def block(mut self):
        """Block this link once. Repeating the call has no effect."""
        if not self._active:
            self._link._status[].blockers += 1
            self._active = True

    def unblock(mut self):
        """Withdraw only this guard's block."""
        if self._active:
            self._link._status[].blockers -= 1
            self._active = False

    def blocking(self) -> Bool:
        """Test this guard, even after its connection expires."""
        return self._active

    def __enter__(mut self):
        pass

    def __exit__(mut self):
        self.unblock()

    def __exit__(mut self, err: Error) -> Bool:
        self.unblock()
        return False


@fieldwise_init
struct _Slot[C: Copyable & Deinitable](Copyable, Movable):
    var call: Self.C
    var link: Connection


struct Signal[
    State: Movable & Deinitable,
    Event: Movable & Deinitable,
    Result: Movable & Deinitable,
](Movable, Sized):
    """Own ordered callbacks, using caller-provided event and mutable state.

    Lower groups run first. Ties use insertion order unless prepended.
    A visit observes a snapshot of the order and checks current link
    state immediately before each call. Callbacks can connect, block,
    disconnect and start nested deliveries. Single-threaded only.
    """

    comptime Callback = def(
        mut Self, mut Self.State, Self.Event, Connection
    ) thin raises -> Self.Result
    comptime _Slots = List[_Slot[Self.Callback]]
    var _slots: ArcPointer[Self._Slots]
    var _owner: ArcPointer[_Owner]

    def __init__(out self):
        """Start empty in O(1)."""
        self._slots = ArcPointer[Self._Slots](Self._Slots())
        self._owner = ArcPointer(_Owner(0, 0, Int.max, []))

    def __init__(out self, *, max_depth: Int) raises SignalDeliveryError:
        """Limit synchronous deliveries on this owner to a positive depth."""
        if max_depth < 1:
            raise SignalDeliveryError.invalid_depth
        self._slots = ArcPointer[Self._Slots](Self._Slots())
        self._owner = ArcPointer(_Owner(0, 0, max_depth, []))

    def depth(self) -> Int:
        """Count active deliveries in O(1), including nested calls."""
        return self._owner[].depth

    def __init__(out self, *, deinit move: Self):
        self._slots = move._slots^
        self._owner = move._owner^

    def __deinit__(deinit self):
        self._owner[].count = -1
        self._owner[].pending = []

    def __len__(self) -> Int:
        """Count connected callbacks, including blocked ones, in O(1)."""
        return self._owner[].count

    def collect(mut self) -> Int:
        """Remove disconnected records, returning their count in O(n)."""
        var removed = len(self._slots[]) - len(self)
        if removed:
            var kept = Self._Slots(capacity=len(self))
            for slot in self._slots[]:
                if slot.link.connected():
                    kept.append(slot.copy())
            self._slots = ArcPointer[Self._Slots](kept^)
        return removed

    def disconnect_all(mut self):
        """Disable all current registrations, even mid-delivery, in O(n)."""
        for slot in self._slots[]:
            slot.link.disconnect()
        self._slots = ArcPointer[Self._Slots](Self._Slots())

    def connect(
        mut self,
        callback: Self.Callback,
        *,
        group: Int = 0,
        front: Bool = False,
        once: Bool = False,
    ) -> Connection:
        """Insert a noncapturing callback at the back or front of a group.

        Pass the signal, mutable caller state, borrowed event and current
        link to the callback. Allow repeated registrations. O(n) worst
        case. The new link is visible on the next or a nested delivery.
        With once, disconnect immediately before the first eligible call,
        even if the callback raises.
        """
        var n = len(self._slots[])
        if n >= 32 and len(self) <= n // 2:
            _ = self.collect()
        elif self._slots.count() > 1:
            self._slots = ArcPointer[Self._Slots](self._slots[].copy())
        var lo = self._position(group, front)
        var link = Connection(
            ArcPointer(_Status(True, once, False, 0, group)), self._owner.copy()
        )
        self._slots[].insert(lo, _Slot[Self.Callback](callback, link.copy()))
        self._owner[].count += 1
        return link^

    def _position(self, group: Int, front: Bool) -> Int:
        var lo = 0
        var hi = len(self._slots[])
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            var g = self._slots[][mid].link.group()
            if g < group or (g == group and not front):
                lo = mid + 1
            else:
                hi = mid
        return lo

    def reprioritize(
        mut self, link: Connection, group: Int, *, front: Bool = False
    ) -> Bool:
        """Move a live registration to the end or front of a group in O(n).

        Preserve identity, blocking and current snapshots. Return false
        without effect if the connection is inactive or belongs elsewhere.
        """
        if not link.connected() or not (link._owner is self._owner):
            return False
        for i in range(len(self._slots[])):
            if self._slots[][i].link == link:
                if self._slots.count() > 1:
                    self._slots = ArcPointer[Self._Slots](self._slots[].copy())
                var slot = self._slots[].pop(i)
                var pos = self._position(group, front)
                link._status[].group = group
                self._slots[].insert(pos, slot^)
                return True
        return False

    def visit(
        mut self,
        mut state: Self.State,
        event: Self.Event,
        consume: Some[def(var Self.Result) raises -> Bool],
    ) raises -> Bool:
        """Pass each owned result to consume in order, stopping on false.

        Return true on exhaustion, including empty input. Propagate
        errors without undoing earlier calls. O(n) scan and O(1)
        extra storage except callback work and changes to the signal.
        Outermost exit also drains k pending removals in O(k) time.
        Raise depth_limit before calling any slot beyond the limit.
        """
        var owner = self._owner.copy()
        if owner[].depth >= owner[].limit:
            raise SignalDeliveryError.depth_limit
        owner[].depth += 1

        # A callback may replace self. Balance the original owner.
        def finish() {owner}:
            owner[].finish()

        with on_scope_exit(finish):
            var snapshot = self._slots.copy()
            for slot in snapshot[]:
                if not slot.link.blocked():
                    if slot.link._status[].once:
                        slot.link.disconnect()
                    if not consume(slot.call(self, state, event, slot.link)):
                        return False
        return True

    def emit(
        mut self, mut state: Self.State, event: Self.Event
    ) raises -> Optional[Self.Result]:
        """Run all eligible callbacks, returning the last result if any."""
        var last = Optional[Self.Result]()

        def accept(var item: Self.Result) raises {mut last} -> Bool:
            last = item^
            return True

        _ = self.visit(state, event, accept)
        return last^
