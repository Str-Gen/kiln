"""Rearmable context actions and move-only resource ownership."""


from std.memory import Pointer


struct ScopeControl[o: MutOrigin](ImplicitlyCopyable):
    """Borrow the armed state for the lifetime of a with block."""

    var _active: Pointer[Bool, Self.o]

    def __init__(out self, *, _active: Pointer[Bool, Self.o]):
        self._active = _active

    def active(self) -> Bool:
        """Return whether the action is armed. O(1)."""
        return self._active[]

    def arm(self):
        """Enable this exit. Repeated calls have no further effect. O(1)."""
        self._active[] = True

    def disarm(self):
        """Suppress the action. Repeating this has no effect. O(1)."""
        self._active[] = False


comptime _ALWAYS = 0
comptime _SUCCESS = 1
comptime _FAIL = 2


struct _ScopeGuard[F: def(), mode: Int](Movable):
    var _action: Self.F
    var _armed: Bool

    def __init__(out self, var action: Self.F, active: Bool):
        self._action = action^
        self._armed = active

    def __init__(out self, *, deinit move: Self):
        self._action = move._action^
        self._armed = move._armed

    def __deinit__(deinit self):
        comptime if Self.mode == _ALWAYS:
            if self._armed:
                self._action()

    def active(self) -> Bool:
        """Return whether the action is armed. O(1)."""
        return self._armed

    def arm(mut self):
        """Enable the next exit, including after a completed block. O(1)."""
        self._armed = True

    def disarm(mut self):
        """Prevent invocation until explicitly armed again. O(1)."""
        self._armed = False

    def __enter__(mut self) -> ScopeControl[origin_of(self._armed)]:
        return ScopeControl(_active=Pointer(to=self._armed))

    def _finish(mut self, failed: Bool):
        if self._armed:
            self._armed = False
            if Self.mode == _ALWAYS or (Self.mode == _FAIL) == failed:
                self._action()

    def __exit__(mut self):
        self._finish(False)

    def __exit__[E: AnyType](mut self, error: E) -> Bool:
        self._finish(True)
        return False


def on_scope_exit[
    F: def()
](var action: F, *, active: Bool = True) -> _ScopeGuard[F, _ALWAYS]:
    """Run a non-raising action once on normal or exceptional exit.

    Use active=False to wait for arm(). Use with for lexical lifetime.
    Otherwise an armed guard runs on destruction at last use.
    Disarm through the guard or its borrowed control. O(1) plus the
    action and its captured state.
    """
    return _ScopeGuard[F, _ALWAYS](action^, active)


def on_scope_success[
    F: def()
](var action: F, *, active: Bool = True) -> _ScopeGuard[F, _SUCCESS]:
    """Run once when the with body finishes normally, including return.

    Start inactive with active=False. Move to transfer, disarm to cancel.
    Dropping an unused guard does nothing. O(1) plus the action
    and its captured state.
    """
    return _ScopeGuard[F, _SUCCESS](action^, active)


def on_scope_fail[
    F: def()
](var action: F, *, active: Bool = True) -> _ScopeGuard[F, _FAIL]:
    """Run once when an error leaves the with body and propagate that error.

    Start inactive with active=False. Move to transfer, disarm to cancel.
    Dropping an unused guard does nothing. O(1) plus the action
    and its captured state.
    """
    return _ScopeGuard[F, _FAIL](action^, active)


@fieldwise_init
struct _Conditional[F: def(), C: def() -> Bool](Movable, def()):
    var _action: Self.F
    var _condition: Self.C

    def __call__(self):
        if self._condition():
            self._action()


def on_scope_exit[
    F: def(), C: def() -> Bool
](var action: F, *, var condition: C, active: Bool = True) -> _ScopeGuard[
    _Conditional[F, C], _ALWAYS
]:
    """Filter normal or exceptional exits and armed drops.

    Own both callbacks. On a matching armed exit, test condition once
    before running action. Skip it on false. Both must be non-raising.
    O(1) time and storage excluding the callbacks and their effects.
    """
    return _ScopeGuard[_Conditional[F, C], _ALWAYS](
        _Conditional(action^, condition^), active
    )


def on_scope_success[
    F: def(), C: def() -> Bool
](var action: F, *, var condition: C, active: Bool = True) -> _ScopeGuard[
    _Conditional[F, C], _SUCCESS
]:
    """Filter normal exits, including early returns.

    Own both callbacks. On a matching armed exit, test condition once
    before running action. Skip it on false. Both must be non-raising.
    O(1) time and storage excluding the callbacks and their effects.
    """
    return _ScopeGuard[_Conditional[F, C], _SUCCESS](
        _Conditional(action^, condition^), active
    )


def on_scope_fail[
    F: def(), C: def() -> Bool
](var action: F, *, var condition: C, active: Bool = True) -> _ScopeGuard[
    _Conditional[F, C], _FAIL
]:
    """Filter escaping errors, preserving the original error.

    Own both callbacks. On a matching armed exit, test condition once
    before running action. Skip it on false. Both must be non-raising.
    O(1) time and storage excluding the callbacks and their effects.
    """
    return _ScopeGuard[_Conditional[F, C], _FAIL](
        _Conditional(action^, condition^), active
    )


enum ResourceError(Equatable, ImplicitlyCopyable, Writable):
    """A borrowed resource was requested from an empty owner."""

    case empty


trait ResourcePolicy(Deinitable, Movable):
    """Specify the resource type, validity test and non-raising cleanup."""

    comptime Resource: Movable & Deinitable

    def valid(self, value: Self.Resource) -> Bool:
        """Test whether value requires a release."""
        ...

    def release(mut self, var value: Self.Resource):
        """Consume and clean up one valid resource."""
        ...


struct UniqueResource[Policy: ResourcePolicy](Boolable, Movable):
    """Manage a resource under a typed, non-raising cleanup policy.

    Only adopt resources exclusively owned by the caller. End all
    borrows before reset, release, transfer or destruction. O(1) time
    and space per operation excluding policy and resource operations.
    """

    comptime Resource = Self.Policy.Resource
    var _policy: Self.Policy
    var _resource: Optional[Self.Resource]

    def __init__(
        out self, var policy: Self.Policy, var resource: Self.Resource
    ):
        """Adopt a valid resource. Discard invalid values without cleanup."""
        self._policy = policy^
        self._resource = None
        if self._policy.valid(resource):
            self._resource = resource^

    def __init__(out self, *, deinit move: Self):
        self._policy = move._policy^
        self._resource = move._resource^

    def __deinit__(deinit self):
        var policy = self._policy^
        var item = self._resource^
        if item:
            policy.release(item.take())

    def __bool__(self) -> Bool:
        """Check whether the owner holds a resource."""
        return Bool(self._resource)

    def get(
        self,
    ) raises ResourceError -> ref[self._resource.value()] Self.Resource:
        """Borrow for inspection. Raise empty when no resource is held."""
        if not self._resource:
            raise ResourceError.empty
        return self._resource.value()

    def release(mut self) -> Optional[Self.Resource]:
        """Pass ownership to the caller without running the release policy."""
        var result = Optional[Self.Resource]()
        swap(result, self._resource)
        return result^

    def reset(mut self):
        """Clean up the current resource if present and leave the owner empty.
        """
        if self._resource:
            self._policy.release(self._resource.take())

    def reset(mut self, var resource: Self.Resource):
        """Clean up first, then adopt a distinct resource if valid."""
        self.reset()
        if self._policy.valid(resource):
            self._resource = resource^

    def try_reset(mut self, mut candidate: Optional[Self.Resource]) -> Bool:
        """Check a distinct replacement before releasing the held resource.

        Leave both values intact on an empty or invalid candidate. On
        success, clean up the old value if present and take the candidate.
        End borrows first. O(1) time and space outside user operations.
        """
        if not candidate or not self._policy.valid(candidate.value()):
            return False
        self.reset()
        self._resource = candidate.take()
        return True
