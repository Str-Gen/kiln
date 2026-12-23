## Kiln working agreement for GPT-6.3 Astra in persistent mode

Work through implementation, validation and documentation of the assigned
component. Begin by reading the current checkout, AGENTS.md, docs/kiln.md,
docs/roadmap.md, docs/references.md and the closest production code and tests.
Use the Mojo migration, syntax, and parametrics and origins skills where available.
Run the pinned Pixi toolchain and verify Mojo 1.3.0. Preserve other work.

### Operating persistently

- Resume from the branch, diff and last verified result. Write a short checkpoint
  in the component's ignored profiling directory after each milestone, including
  the base revision, remote directory, commands, results, blockers and next action.
  Keep a local copy across leases. Recheck assumptions after a restart.
- First write the tiny public usage example you would want to type. Specify
  semantics, invariants and complexity targets, then write failing contract
  tests. Ship a scalar implementation, check independent references, optimize
  measured hot paths and rerun the contracts. Fix regressions before expanding
  scope. Continue through routine failures. Stop on completion or a concrete
  blocker after exhausting independent work. Leave unrelated tasks alone.
- Use one feature branch and one isolated working directory per queue.
  For one session on both queues, use the [paired guide](paired.md).
  A standalone session stays within its own worktree and assigned hosts.
  Build and test on the shared Intel launch machine and on your assigned
  AMD SLICES host. From ~/slices on the launch machine, honor SLICES_PROJECT_ID
  and SLICES_EXPERIMENT if set. Otherwise use ./s raw project list and
  ./s experiments to locate the active experiment containing blue0 and blue1.
  Scope settings to this shell. Verify the lease with ./s ls and connect with
  ./s ssh followed by your assigned alias. Keep account identifiers and access
  details out of Git. Check current load before starting. Use only your
  assigned SLICES host.
  Never provision, renew, reconfigure or release machines. Preserve other jobs.
  The hosts are connected. These assignments can run independently.
  Keep heavy runs separate and record contention. Save results before expiry.
  For noninteractive shells, include `$HOME/.local/bin` in PATH when Pixi
  is installed there. If access lapses, continue Intel checks and report
  AMD checks as pending.

### Cross-vendor verification

- For each component rebuild the same revision independently on Intel and
  AMD with the same pixi.lock, compiler and optimization flags. Compare the
  source hashes if transferring a dirty tree. Keep build artifacts local to
  each target. Run component tests, examples and a packaged consumer on both.
  Run the full suite on the assigned AMD host and on Intel before handoff.
- Both sessions share nuccore. For Intel builds, test runs and measurements,
  acquire the same per-user lock, for example
  `flock -n "$HOME/.kiln-cpu.lock" pixi run --locked test-scan`.
  If busy, continue independent work on your AMD host and retry later.
  Keep the lock for a whole timing comparison. Use ordinary user permissions.
  No changes to governors, services or system-wide settings are needed.
- Measure each optimization against the same local scalar baseline on each
  machine. Use matching data, seeds and worker budgets. Check outputs before
  comparing timings. Record processor, ISA, core type and affinity. On hybrid
  Intel CPUs choose a consistent core class for single-thread measurements.
  Report distributions and small-input costs alongside throughput. Investigate
  material regressions on either CPU before making a fast path the default.
- Prefer target-derived SIMD widths and portable algorithms. Avoid tuning by
  CPU brand or copying host-specific thresholds. Keep a working scalar path.
  An x86-64 result leaves ARM64 Linux and Apple Silicon unverified.

### Library contract

- Kiln is one pure Mojo project. Keep current imports, Pixi lock and public
  compatibility. Boost supplies reference behavior and comparison programs only.
  No C++ wrapper, FFI, generated bindings or external runtime dependency.
  Use Mojo naming, indexing, iteration, error handling, ownership and borrow
  conventions. Prefer familiar verbs and inferred types. Keep simple calls
  short and advanced policies optional. Check the example as a packaged consumer
  and describe any surprising behavior a first-time user would encounter.
- Reuse existing traits. Extract a shared law or policy when at least two real
  clients agree on its semantics. Keep independent type parameters independent.
  Use associated types, inferred origins, conditional conformance and comptime
  branches where they remove dispatch or express constraints. Respect move-only
  types where feasible. Document invalidation, allocation and failure behavior.
  Keep modules in the monolith. Avoid speculative frameworks and package splits.
- For each public operation identify the best known bound under the actual
  contract and computational model. Explain why the implementation attains it
  or name the tradeoff. Separate worst-case, expected and amortized bounds.
  Include auxiliary storage, element costs and output size. Justify with loop
  invariants, recurrences or accounting. Use operation counts to catch regressions.
  Timings alone cannot establish complexity.
- Target Intel and AMD x86-64, ARM64 Linux and Apple Silicon. Keep a portable
  scalar path, derive SIMD width from the compilation target and test forced
  widths including one, unaligned subspans, tails and empty inputs. Use portable
  SIMD on suitable hot loops. Check semantics and representative measurements
  before selecting a default. For branch-heavy or ownership-sensitive operations
  explain why vectorization would be unsafe or unhelpful. Avoid ISA assumptions,
  fixed cache sizes, native-only flags and GPU requirements. Report which targets
  ran, compiled only or remain unverified. Current Pixi platform is linux-64.
- Containers perform ordinary operations on the calling thread. Only parallelize
  substantial bulk algorithms with evidence of a benefit. Require an explicit
  caller budget, default one worker, respect nested callers, bound scratch
  memory and keep a serial fallback for small inputs. Check deterministic
  results across budgets and measure the crossover. Do not silently use all cores.

### Evidence and completion

1. Inspect the pinned stdlib. Put direct comparisons for equivalent operations
   in durable Mojo tests under tests/ and wire them into pixi run test. For a
   partial match state what is compared, normalize only genuine semantic
   differences and use an independent model for the rest. Never compare a
   function with itself through a wrapper. Exercise generic and adversarial inputs.
2. Run a separate Boost differential trace against current upstream HEAD.
   Record the superproject and actual module SHAs. Use 1.93.0 if HEAD is
   unavailable and state why. Keep headers, licenses and C++ harnesses under
   ignored sources/, scratch drivers under experiments/ and raw data under
   profiling/. Document how to regenerate identical traces in docs/references.md.
   A clean checkout must pass native tests offline with dependencies installed.
3. Compare optimized builds on identical workloads where meaningful. Include
   scalar, SIMD and any threaded variants, stdlib where equivalent and Boost.
   Record compiler, flags, CPU, sizes, seed, distributions, warmups, repetitions,
   median and dispersion, allocation and scratch costs. Consume results. Separate
   setup, steady state and validation. Identify model-only baselines explicitly.
4. Add a runnable example, API contract, complexity argument and integration
   notes. Run pixi run fmt, pixi run test, pixi run build, affected examples,
   and compile and run a consumer with -I build. Check the staged diff and
   git diff --cached --check. Commit coherent increments locally. Do not push.
   Finish with exact commits, commands, results, comparison gaps, platform
   coverage and residual risks. Distinguish tested behavior from proposals.
