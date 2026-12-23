# Kiln persistent session on blue1

You own branch `astra/blue1` and SLICES host `blue1` exclusively.
Verify the branch. Stay in this worktree for the entire queue. Read
[shared.md](shared.md) and follow its working agreement for each assignment.
Work autonomously. Do not start a coordinator, spawn agents, access the
other SLICES host or wait for the other queue. Both sessions use nuccore
for Intel validation under the shared lock described in shared.md.

## Active queue

Use the [Horizon review and verification protocol](horizon/README.md)
and [D01–D128](horizon/blue1.md) as published at `2bd2f7b`. Begin with
the B01–B32 quality audit. Continue through all 32 waves in order, with
a reviewed local increment per ID and a locked full native suite on
Intel and blue1 after each wave. Preserve earlier work and checkpoints.

## Execution and recovery

1. Inspect local commits, uncommitted changes and
   `profiling/blue1/horizon.md` before starting. Create the ignored local
   checkpoint if absent. Record assignment, last verified revision, remote
   scratch directory, commands, results, open issues and next action.
2. Resume the first unfinished ID and carry it through implementation,
   independent tests, comparisons, optimization, documentation and validation.
   Use a dedicated remote directory. Transfer only this worktree's project
   files and keep code and checkpoints on the launch machine across leases.
3. Commit verified increments locally on this branch. Refresh the checkpoint
   after each milestone. Continue immediately with the next assignment on
   success. Do not push, merge the other session, switch branches or change
   shared machine configuration. Preserve unrelated changes.
4. If work is blocked, try independent alternatives. Record the exact blocker
   and continue any unblocked assignments without marking unfinished work
   complete. Revisit deferred checks before finishing. If lease access is lost,
   preserve results, continue Intel tests and mark outstanding AMD checks.
5. Stop when the queue is complete or no authorized work can advance.
   Report commits, checks, outstanding blockers, architecture coverage and
   any integration notes for the person merging both branches.
