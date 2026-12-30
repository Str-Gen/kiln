# Kiln persistent session on blue0

For a single session handling both worktrees, start with the
[paired guide](paired.md). The following instructions cover blue0 alone.

You own branch `astra/blue0` and SLICES host `blue0` exclusively.
Verify the branch. Stay in this worktree for the entire queue. Read
[shared.md](shared.md) and follow its working agreement for each assignment.
Work autonomously. Do not start a coordinator, spawn agents, access the
other SLICES host or wait for the other queue. Both sessions use nuccore
for Intel validation under the shared lock described in shared.md.

## Active queue · F-series

The merged baseline contains all 128 C assignments. Verify this against
[the component index](../docs/horizon.md#components) and current source.
Resume the first unfinished item in [F001–F040](f-series.md),
then continue into [F041–F080](f-continuation.md),
[F081–F120](f-next.md), [F121–F168](f-extensions.md) and
[F169–F208](f-adapters.md). For the 14-hour queue use the
[persistent waves](persistent.md#blue0--24-waves) followed by the
[blue0 continuation](f-persistent.md).
For an older checkout still missing C work, finish those IDs in order first.

For the older work see the [Horizon audit and verification rules](horizon/README.md)
and [C assignments](horizon/blue0.md). The [A-series](expansion/blue0.md)
is a planning input. Check current exports before relying on reuse.

## Implement and verify

Begin with the preliminary audit. For each ID write a public example,
a contract and failing native tests, then a scalar implementation.
Review the staged diff and record evidence separately for native behavior,
stdlib overlap, Boost comparisons, measurements and platform coverage.
Commit verified increments locally with their IDs. After each wave run
the full locked offline suite on both hosts using clean candidate sources,
including the examples, maintained drivers and package consumers for the
affected work. Preserve the compiler pin and lockfile. Only native Mojo
belongs in the library, tests, examples and maintained benchmarks.

## Execution and recovery

1. Inspect local commits, uncommitted changes and
   `profiling/blue0/horizon.md` before starting. Keep raw results in
   `profiling/<ID>/{intel,amd}/`. Create the ignored local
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
5. On exhaustion, audit new Boost operations and extend the roadmap as
   described in the F-series. Honor the user's stopping condition.
   Report commits, checks, outstanding blockers, architecture coverage and
   any integration notes for the person merging both branches.
