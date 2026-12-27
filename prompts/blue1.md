# Kiln persistent session on blue1

For a single session handling both worktrees, start with the
[paired guide](paired.md). Its host mapping takes precedence in that mode.
The following instructions cover blue1 alone.

Stay on `astra/blue1`. Follow [shared.md](shared.md) for component contracts,
reference comparisons, review, and local commits. Work independently without
agents, a coordinator, access to blue0, or pushes.

## Active queue

Follow [E001–E144](e-series.md), [E145–E192](e-next.md),
[E193–E232](e-extensions.md) and [E233–E264](e-numerics.md),
preserving the per-ID and per-wave
acceptance requirements. Audit the combined baseline, previously delivered
D-series, C109–C128 plans and pinned stdlib before introducing new capabilities.
The [D-series](horizon/blue1.md) and its historical verification records remain
available for reference.

## Verification and recovery

- Use the launch machine for editing, Git, coordination and evidence storage.
  Perform compiler, tests and benchmarks independently on assigned AMD x86-64
  and Apple arm64 verification hosts. Use the same tracked tree and pinned Mojo
  1.3.0 compiler, preserve the Linux lock and record the separate Mac lock.
  The E-series supersedes the shared protocol's Intel requirement.
- Establish full baseline results. Verify current allocation, lease and load
  before using the assigned AMD host. Use private scratch directories and
  existing user-local tools. Keep access details and helpers outside Git.
- Record exact source trees, commands, results, open issues and next actions in
  ignored `profiling/blue1/E.md`. Preserve earlier checkpoints and pending Intel
  verification statuses. Resume the first unfinished ID.
- Review and commit verified increments locally. Continue through routine
  failures and perform independent verification when a host is unavailable.
  Record pending hardware checks and replay them when available. On
  exhaustion, audit new Boost operations and extend the roadmap when
  requested. Check for overlap with the [F-series](f-series.md) first.
