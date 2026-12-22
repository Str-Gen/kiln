# Kiln persistent session on blue0

You own branch `astra/blue0` and SLICES host `blue0` exclusively.
Verify the branch. Stay in this worktree for the entire queue. Read
[shared.md](shared.md) and follow its working agreement for each assignment.
Work autonomously. Do not start a coordinator, spawn agents, access the
other SLICES host or wait for the other queue. Both sessions use nuccore
for Intel validation under the shared lock described in shared.md.

## Active queue · Kiln Horizon

Run C01 through C128 in wave order. The earlier numbered work is complete
on this branch. Preserve its implementations and checkpoints. The A-series
expansion is a planning input. Check what exists before relying on reuse.

Read the assignment definitions, independent checks and comparison limits
from the shared Git database without changing the branch.

```sh
git show 2bd2f7b4dfcb18e309aa2722190126d0dcaee324:prompts/horizon/README.md
git show 2bd2f7b4dfcb18e309aa2722190126d0dcaee324:prompts/horizon/blue0.md
```

| Wave | IDs | Scope |
|---|---|---|
| 1 | C01–C04 | Range operations |
| 2 | C05–C08 | Sorted and grouped data |
| 3 | C09–C12 | Text transformations |
| 4 | C13–C16 | Number and record codecs |
| 5 | C17–C20 | Structured data |
| 6 | C21–C24 | URL components |
| 7 | C25–C28 | Calendar arithmetic |
| 8 | C29–C32 | Descriptive statistics |
| 9 | C33–C36 | Distribution functions |
| 10 | C37–C40 | Interpolation |
| 11 | C41–C44 | Integration rules |
| 12 | C45–C48 | Dense linear algebra |
| 13 | C49–C52 | Sparse and structured storage |
| 14 | C53–C56 | Time stepping |
| 15 | C57–C60 | Streaming algorithms |
| 16 | C61–C64 | End-to-end workloads |
| 17 | C65–C68 | Sequence dynamic programming |
| 18 | C69–C72 | Scheduling and planning |
| 19 | C73–C76 | Partitioning sequences |
| 20 | C77–C80 | Streaming text |
| 21 | C81–C84 | Search and replace |
| 22 | C85–C88 | Record formats |
| 23 | C89–C92 | Ordering and selection |
| 24 | C93–C96 | Rolling analytics |
| 25 | C97–C100 | Statistical resampling |
| 26 | C101–C104 | Numerical stability |
| 27 | C105–C108 | Linear systems |
| 28 | C109–C112 | Iterative solvers |
| 29 | C113–C116 | Signal processing |
| 30 | C117–C120 | Raster operations |
| 31 | C121–C124 | Image analysis |
| 32 | C125–C128 | Batch processing |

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
5. Stop when the queue is complete or no authorized work can advance.
   Report commits, checks, outstanding blockers, architecture coverage and
   any integration notes for the person merging both branches.
