# Scope actions and owned resources

[Always](../examples/scope_exit.mojo) · [Success](../examples/scope_success.mojo) · [Failure](../examples/scope_fail.mojo) · [Resource](../examples/unique_resource.mojo) · [Review](f-series/review-wave38.md)

Use a `with` block to run a non-raising action at a specific point
in control flow. Each action takes no arguments and returns no
value. It can capture local state.

```mojo
from datastructures import on_scope_fail


def main():
    var rolled_back = False

    def undo() {mut rolled_back}:
        rolled_back = True

    try:
        with on_scope_fail(undo):
            raise Error("cancelled")
    except:
        print(rolled_back)  # True
```

| Factory | Normal exit or early return | Error leaving the block | Unused guard dropped |
|---|---|---|---|
| `on_scope_exit` | Run | Run | Run |
| `on_scope_success` | Run | Skip | Skip |
| `on_scope_fail` | Skip | Run | Skip |

An error caught inside a block counts as normal completion if the
block then returns normally. An escaping error keeps its original
type and value. Nested actions run from the innermost block out.

All three factories return movable guards, armed once by default.
Moving a guard
transfers the obligation. Use `with on_scope_exit(cleanup) as control:`
to receive a `ScopeControl` borrowing the guard. Use `control.active()`
to inspect it and `control.disarm()` to cancel it. A named guard
also supports these operations outside the block. Disarming twice
has the same effect as disarming once. Entering a completed guard
again does nothing unless explicitly rearmed. A borrowed control
cannot outlive its owner.
An unused exit guard can drop at last use, earlier than the end of
the surrounding lexical scope.

## Typed resource policy

Implement `ResourcePolicy` with a movable, destructible `Resource`
type, a non-raising `valid(value)` predicate and a non-raising
`release(mut self, var value)` method. A policy can carry its own
state. Use `UniqueResource(policy^, value^)` to transfer both into
one owner. Only transfer a resource that the caller owns exclusively.

- `Bool(owner)` checks whether a valid resource is held.
  `owner.get()` borrows it for inspection or raises `ResourceError.empty`.
- `owner.reset()` runs the release policy on the current resource
  if present. `owner.reset(next^)` first performs the same cleanup
  and then tests and adopts a distinct replacement. An invalid
  value is destroyed normally without running the release policy.
- `owner.release()` transfers the optional resource to the caller
  and leaves the owner empty. The caller now handles any cleanup.
- Moving an owner transfers its policy and current resource.
  Dropping the owner releases the remaining resource if present.

End all borrows before reset, release, transfer or destruction.
These operations and context entry and exit cost O(1) time and
space beyond the stored state, user callbacks and resource operations.
No destructor can report an error through these interfaces.

## F357 · Rearm an action

Call `arm()` on a guard or its borrowed control to enable the next
exit. Arming twice has the same effect as arming once. The last
arm or disarm determines the state. Neither invokes the action.
Copies of a control refer to the same flag, which must stay alive
and in place while borrowed. The guard owns its action across
exits. Moving a guard transfers its current state.

Each block completion clears the flag before dispatch, including
an exit of the wrong kind. Explicitly arm a completed guard to
reuse it. Merely entering it again leaves it inactive. The usual
drop rules apply to a rearmed guard outside a block. All flag
operations take O(1) time and space and work before the first
entry as well as after any number of completed blocks.

## F358 · Start inactive

All three guard factories accept keyword-only `active`, defaulting
to true. With `active=False` the guard still owns its action and
captures. Construction does no work beyond storing the action and
one flag. The flag survives a move. An inactive guard performs no
action on block exit or destruction. Call `arm()` to enable it,
for example after acquisition succeeds. Entering a block leaves
the flag unchanged. This option adds O(1) work and no storage.

## F359 · Conditional cleanup

Supply a keyword-only `condition` to any guard factory to narrow
when an action runs. It must take no arguments, return Bool and
never raise. An armed guard checks the exit kind first. Only if it
matches does the guard call the condition, once, immediately before
the action. A false result skips the action. The flag is cleared
even when the condition is false. Use `arm()` for another attempt.
A guard dropped outside a block only tests its condition if it
is an armed exit guard. Calls to `active()` never test a condition.

The guard takes ownership of both callables. Captures must remain
valid through the last invocation or destruction of the guard.
Moving it transfers both callables and its flag. Exceptions leaving
a block always propagate. No work occurs on construction beyond
storing the callbacks and flag. Time and space are O(1) excluding
the callables and their effects. Without a condition all matching
exits run the armed action as before.

The two captures must respect Mojo's aliasing rules. For example,
the compiler rejects two mutable captures of the same local log
passed to a single guard. Use distinct counters or put shared
state in an owning handle such as the example's `ArcPointer`.

## F360 · Check a replacement before release

`owner.try_reset(candidate)` takes a mutable optional of the policy's
resource type. An empty candidate returns false without calling
the policy. For a present candidate call `valid` once. On false
leave both the owner and candidate intact. On true release the
previous resource if present, take the candidate, empty its slot
and return true. An empty owner can also accept a replacement.

The candidate must be exclusively owned and distinct from any
held resource. The validity decision must remain valid across
cleanup of the old one. End outstanding borrows before the call
and borrow again afterwards. The policy may observe validity
checks, including rejected ones. Normal destruction of a rejected
resource remains the caller's responsibility. The method is
non-raising, with O(1) time and storage outside resource and
policy operations. Use `reset` when replacement should always
discard the current value.
