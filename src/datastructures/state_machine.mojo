"""Single-region hierarchical state machines with checked event replay."""

from std.collections import Deque


enum StateError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid configuration or dispatch. User callbacks can also raise."""

    case invalid_state
    case invalid_child
    case invalid_signal
    case invalid_capacity
    case frozen
    case not_started
    case already_started
    case queue_full
    case invalid_limit
    case replay_pending


enum StateHistory(Equatable, ImplicitlyCopyable, Writable):
    """The direct child or the complete path down to the saved leaf."""

    case shallow
    case deep


def _history_mode(shallow: Bool) -> Optional[StateHistory]:
    if shallow:
        return StateHistory.shallow
    return None


enum DispatchStatus(Equatable, ImplicitlyCopyable, Writable):
    """Disposition of the submitted event, before automatic replay."""

    case transitioned
    case deferred
    case unhandled


@fieldwise_init
struct DispatchReport(ImplicitlyCopyable):
    """Primary disposition, number replayed and ready backlog after replay."""

    var status: DispatchStatus
    var replayed: Int
    var ready: Int


@fieldwise_init
struct StateEntry(ImplicitlyCopyable):
    """One nested entry in a pending external transition.

    Source and target are the rule endpoints. Previous and leaf are
    the old and resolved leaves. History is the requested policy.
    State identifies the current entry. A root has depth zero.
    """

    var state: Int
    var depth: Int
    var rule: Int
    var source: Int
    var target: Int
    var previous: Int
    var leaf: Int
    var history: Optional[StateHistory]


trait StateActions(Deinitable, Movable):
    """Event contract and synchronous callbacks. Only signal is required.

    Keep the signal stable and nonnegative. Events are borrowed by
    callbacks. Do not reenter the machine. External effects survive errors.
    """

    comptime Event: Movable & Deinitable

    def signal(self, event: Self.Event) -> Int:
        """Return the event kind without side effects."""
        ...

    def allow(mut self, rule: Int, event: Self.Event) raises -> Bool:
        """Decide whether a guarded rule matches. By default accept."""
        return True

    def enter(mut self, state: Int) raises:
        """Called from outer to inner states."""
        pass

    def enter_transition(mut self, entry: StateEntry, event: Self.Event) raises:
        """Enter with the triggering event. By default call enter.

        The event is borrowed for this call. Start always uses enter.
        A failure aborts remaining entries and prevents commitment.
        """
        self.enter(entry.state)

    def leave(mut self, state: Int) raises:
        """Called from inner to outer states."""
        pass

    def transition(mut self, rule: Int, event: Self.Event) raises:
        """Called between exits and entries."""
        pass

    def unmatched(mut self, event: Self.Event) raises:
        """Called once when no level accepts the event."""
        pass


@fieldwise_init
struct _Rule(ImplicitlyCopyable):
    var signal: Int
    var id: Int
    var target: Int
    var guarded: Bool
    var history: Optional[StateHistory]


struct _Node(Movable):
    var parent: Int
    var depth: Int
    var initial: Int
    var last: Int
    var last_leaf: Int
    var holds: Bool
    var leaving: Bool
    var rules: List[_Rule]

    def __init__(out self, parent: Int, depth: Int):
        self.parent = parent
        self.depth = depth
        self.initial = -1
        self.last = -1
        self.last_leaf = -1
        self.holds = False
        self.leaving = False
        self.rules = []


@fieldwise_init
struct _Held[T: Movable & Deinitable](Movable):
    var owner: Int
    var event: Self.T

    def take(deinit self) -> Self.T:
        return self.event^


@fieldwise_init
struct _Decision(ImplicitlyCopyable):
    var status: DispatchStatus
    var owner: Int


struct StateMachine[Actions: StateActions](Movable):
    """Own a state tree, ordered rules, actions and bounded event queues.

    Add states and rules before the first successful start. Only one
    leaf and its ancestors are active. External transitions exit through
    the source and enter the target. Stop explicitly for exit callbacks.
    See docs/state-machine.md for ordering, failures and time bounds.
    """

    comptime Event = Self.Actions.Event
    var actions: Self.Actions
    var _nodes: List[_Node]
    var _path: List[Int]
    var _leaf: Int
    var _rules: Int
    var _frozen: Bool
    var _capacity: Int
    var _held: Deque[_Held[Self.Event]]
    var _ready: Deque[Self.Event]

    def __init__(
        out self, var actions: Self.Actions, *, capacity: Int = 64
    ) raises StateError:
        """Create a stopped machine. Capacity bounds all pending events."""
        if capacity < 0:
            raise StateError.invalid_capacity
        self.actions = actions^
        self._nodes = []
        self._path = []
        self._leaf = -1
        self._rules = 0
        self._frozen = False
        self._capacity = capacity
        self._held = Deque[_Held[Self.Event]](shrink=False)
        self._ready = Deque[Self.Event](shrink=False)

    def _check(self, i: Int) raises StateError:
        if i < 0 or i >= len(self._nodes):
            raise StateError.invalid_state

    def _building(self) raises StateError:
        if self._frozen:
            raise StateError.frozen

    def add_state(
        mut self, parent: Optional[Int] = None
    ) raises StateError -> Int:
        """Append a state and return its index. The first child is initial."""
        self._building()
        var id = len(self._nodes)
        var depth = 0
        if parent:
            var p = parent.value()
            self._check(p)
            depth = self._nodes[p].depth + 1
            if self._nodes[p].initial < 0:
                self._nodes[p].initial = id
        self._nodes.append(_Node(parent.or_else(-1), depth))
        return id

    def set_initial(mut self, parent: Int, child: Int) raises StateError:
        """Select an immediate child for default descent."""
        self._building()
        self._check(parent)
        self._check(child)
        if self._nodes[child].parent != parent:
            raise StateError.invalid_child
        self._nodes[parent].initial = child

    def connect(
        mut self,
        source: Int,
        signal: Int,
        target: Int,
        *,
        guarded: Bool = False,
        history: Bool = False,
    ) raises StateError -> Int:
        """Append an external transition, returning its zero-based rule ID.

        Set guarded to consult actions.allow. Set history to restore the
        target's most recent immediate child, then follow initial states.
        """
        return self._connect(
            source,
            signal,
            target,
            guarded,
            _history_mode(history),
        )

    def connect(
        mut self,
        source: Int,
        signal: Int,
        target: Int,
        *,
        history: StateHistory,
        guarded: Bool = False,
    ) raises StateError -> Int:
        """Append a rule that restores a direct child or a full leaf path.

        Missing history follows initial children. Reentering an active
        target uses the configuration being exited.
        """
        return self._connect(source, signal, target, guarded, history)

    def _connect(
        mut self,
        source: Int,
        signal: Int,
        target: Int,
        guarded: Bool,
        history: Optional[StateHistory],
    ) raises StateError -> Int:
        self._building()
        self._check(source)
        self._check(target)
        if signal < 0:
            raise StateError.invalid_signal
        var id = self._rules
        self._nodes[source].rules.append(
            _Rule(signal, id, target, guarded, history)
        )
        self._rules += 1
        return id

    def defer_event(mut self, state: Int, signal: Int) raises StateError:
        """Append a rule that holds matching events until state exits."""
        self._building()
        self._check(state)
        if signal < 0:
            raise StateError.invalid_signal
        self._nodes[state].rules.append(_Rule(signal, -1, -1, False, None))

    def state(self) -> Optional[Int]:
        """Return the active leaf, or None when stopped."""
        if self._leaf < 0:
            return None
        return self._leaf

    def remembered(
        self, state: Int, history: StateHistory = StateHistory.deep
    ) raises StateError -> Optional[Int]:
        """Get a saved leaf or child ID in O(1), including while stopped.

        Return None before the first departure or after clearing.
        Reject an unknown state. Ignore any new active configuration.
        """
        self._check(state)
        ref node = self._nodes[state]
        var id = node.last_leaf if history == StateHistory.deep else node.last
        if id < 0:
            return None
        return id

    def clear_history(
        mut self, state: Int, history: Optional[StateHistory] = None
    ) raises StateError:
        """Forget one or both records of a valid state in O(1).

        Preserve all other states, active configuration and queued events.
        The next departure of a direct child records both histories again.
        """
        self._check(state)
        ref node = self._nodes[state]
        if not history or history.value() == StateHistory.shallow:
            node.last = -1
        if not history or history.value() == StateHistory.deep:
            node.last_leaf = -1

    def clear_history(mut self):
        """Forget all saved paths in O(states) without callbacks."""
        for i in range(len(self._nodes)):
            ref node = self._nodes[i]
            node.last = -1
            node.last_leaf = -1

    def _remember(mut self, state: Int) -> Int:
        var parent = self._nodes[state].parent
        if parent >= 0:
            self._nodes[parent].last = state
            self._nodes[parent].last_leaf = self._leaf
        return parent

    def is_active(self, state: Int) raises StateError -> Bool:
        """Check the active ancestry, including the leaf itself."""
        self._check(state)
        var node = self._leaf
        while node >= 0:
            if node == state:
                return True
            node = self._nodes[node].parent
        return False

    def pending(self) -> Int:
        """Count held and ready events."""
        return len(self._held) + len(self._ready)

    def ready(self) -> Int:
        """Count events available for replay."""
        return len(self._ready)

    def _resolve(self, var target: Int, history: Optional[StateHistory]) -> Int:
        if history:
            var deep = history.value() == StateHistory.deep
            ref node = self._nodes[target]
            var child = node.last_leaf if deep else node.last
            # Reentry can restore the child being exited right now.
            var i = self._leaf
            while i >= 0:
                if self._nodes[i].parent == target:
                    child = self._leaf if deep else i
                    break
                i = self._nodes[i].parent
            if child >= 0:
                target = child
        while self._nodes[target].initial >= 0:
            target = self._nodes[target].initial
        return target

    def _boundary(self, source: Int, target: Int) -> Int:
        # Find the least common ancestor, including a virtual root.
        var left = source
        var right = target
        while self._nodes[left].depth > self._nodes[right].depth:
            left = self._nodes[left].parent
        while self._nodes[right].depth > self._nodes[left].depth:
            right = self._nodes[right].parent
        while left != right:
            left = self._nodes[left].parent
            right = self._nodes[right].parent
        if left == source or left == target:
            return self._nodes[left].parent
        return left

    def _prepare_entry(mut self, var leaf: Int, boundary: Int):
        self._path.clear()
        while leaf != boundary:
            self._path.append(leaf)
            leaf = self._nodes[leaf].parent

    def _enter_transition(
        mut self,
        source: Int,
        rule: _Rule,
        leaf: Int,
        boundary: Int,
        event: Self.Event,
    ) raises:
        self._prepare_entry(leaf, boundary)
        for i in range(len(self._path) - 1, -1, -1):
            var state = self._path[i]
            var entry = StateEntry(
                state,
                self._nodes[state].depth,
                rule.id,
                source,
                rule.target,
                self._leaf,
                leaf,
                rule.history,
            )
            self.actions.enter_transition(entry, event)

    def _leave(mut self, boundary: Int) raises:
        var state = self._leaf
        while state != boundary:
            self.actions.leave(state)
            state = self._nodes[state].parent

    def start(mut self, state: Int, *, history: Bool = False) raises:
        """Enter from the top. Freeze configuration on the first success."""
        self._start(state, _history_mode(history))

    def start(mut self, state: Int, *, history: StateHistory) raises:
        """Enter the saved child or leaf, falling back to initial states."""
        self._start(state, history)

    def _start(mut self, state: Int, history: Optional[StateHistory]) raises:
        if self._leaf >= 0:
            raise StateError.already_started
        self._check(state)
        var leaf = self._resolve(state, history)
        self._prepare_entry(leaf, -1)
        for i in range(len(self._path) - 1, -1, -1):
            self.actions.enter(self._path[i])
        self._leaf = leaf
        self._frozen = True

    def stop(mut self) raises:
        """Exit all active states, record history and discard pending events.

        A stopped machine stays stopped. Callbacks run before committing.
        """
        if self._leaf < 0:
            return
        self._leave(-1)
        var i = self._leaf
        while i >= 0:
            self._nodes[i].holds = False
            i = self._remember(i)
        self._leaf = -1
        self._held = Deque[_Held[Self.Event]](shrink=False)
        self._ready = Deque[Self.Event](shrink=False)

    def _commit(mut self, leaf: Int, boundary: Int) raises:
        # Complete all callbacks before changing history or queues.
        var i = self._leaf
        var release = False
        while i != boundary:
            if self._nodes[i].holds:
                self._nodes[i].leaving = True
                self._nodes[i].holds = False
                release = True
            i = self._remember(i)
        # A parent can keep many events across child transitions.
        # Touch payloads only when at least one deferrer exits.
        if release:
            # Rotate once backwards. Prepend the released subsequence in
            # FIFO order while retaining the other deferrers' original order.
            for _ in range(len(self._held)):
                var item = self._held.pop()
                if self._nodes[item.owner].leaving:
                    self._ready.appendleft(item^.take())
                else:
                    self._held.appendleft(item^)
            i = self._leaf
            while i != boundary:
                self._nodes[i].leaving = False
                i = self._nodes[i].parent
        self._leaf = leaf

    def _handle(mut self, event: Self.Event) raises -> _Decision:
        var signal = self.actions.signal(event)
        if signal < 0:
            raise StateError.invalid_signal
        var source = self._leaf
        while source >= 0:
            for j in range(len(self._nodes[source].rules)):
                var rule = self._nodes[source].rules[j]
                if rule.signal != signal:
                    continue
                if rule.target < 0:
                    if self.pending() >= self._capacity:
                        raise StateError.queue_full
                    return _Decision(DispatchStatus.deferred, source)
                if rule.guarded and not self.actions.allow(rule.id, event):
                    continue
                var boundary = self._boundary(source, rule.target)
                var leaf = self._resolve(rule.target, rule.history)
                self._leave(boundary)
                self.actions.transition(rule.id, event)
                self._enter_transition(source, rule, leaf, boundary, event)
                self._commit(leaf, boundary)
                return _Decision(DispatchStatus.transitioned, -1)
            source = self._nodes[source].parent
        self.actions.unmatched(event)
        return _Decision(DispatchStatus.unhandled, -1)

    def replay(mut self, limit: Int) raises -> Int:
        """Replay up to limit ready events. Return the number processed.

        A failing event returns to the front for retry. Earlier successful
        events remain committed. Side effects of callbacks are visible.
        """
        if limit < 0:
            raise StateError.invalid_limit
        if self._leaf < 0:
            raise StateError.not_started
        var done = 0
        while done < limit and len(self._ready):
            var event = self._ready.popleft()
            var decision: _Decision
            try:
                decision = self._handle(event)
            except e:
                self._ready.appendleft(event^)
                raise e^
            if decision.status == DispatchStatus.deferred:
                self._nodes[decision.owner].holds = True
                self._held.append(_Held[Self.Event](decision.owner, event^))
            done += 1
        return done

    def dispatch(
        mut self, var event: Self.Event, *, replay_limit: Int = 1024
    ) raises -> DispatchReport:
        """Consume one event and replay at most replay_limit released events.

        Require a started machine and no ready backlog. New input is
        consumed even on error. Use replay to drain pending work.
        """
        if replay_limit < 0:
            raise StateError.invalid_limit
        if self._leaf < 0:
            raise StateError.not_started
        if self.ready():
            raise StateError.replay_pending
        var decision = self._handle(event)
        if decision.status == DispatchStatus.deferred:
            self._nodes[decision.owner].holds = True
            self._held.append(_Held[Self.Event](decision.owner, event^))
        var done = self.replay(replay_limit) if self.ready() else 0
        return DispatchReport(decision.status, done, self.ready())
