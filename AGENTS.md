# Persistent Astra sessions

For the 14-hour run follow [persistent mode](prompts/persistent.md) in each worker tree. Its schedule and verification cadence take precedence.

When asked to start or resume the persistent Kiln queue, check
`git branch --show-current` and `git status --short` before editing.
On `astra/blue0`, follow [prompts/blue0.md](prompts/blue0.md).
On `astra/blue1`, follow [prompts/blue1.md](prompts/blue1.md).
Each session works independently without a coordinator or subagents.
Test on the shared Intel launch machine and the assigned AMD host using
[the cross-vendor protocol](prompts/shared.md#cross-vendor-verification).
Other branches have no automatic queue. For setup see [prompts/README.md](prompts/README.md).

# Project contract

Build a CPU-first, pure Mojo library of common data structures and
algorithms that supplement the standard library, inspired by Boost's role in
C++. Prioritize recurring programming-challenge and general software needs.
Library code, examples, tests, and maintained benchmark drivers are native Mojo;
foreign implementations are external comparison targets, never runtime dependencies.
Keep the exact compiler pin and Pixi lockfile. Validate syntax with that compiler;
installed skills and online examples can describe newer or older releases.

## Two development tracks

- Common structures: establish clear APIs, invariants, correct asymptotic bounds,
  and scalar implementations first. SIMD is optional for this track.
- CPU SIMD structures/algorithms: retain a scalar baseline, test equivalent
  semantics, handle tails and alignment, and measure representative workloads.
  A vectorized loop alone is not evidence of a faster data structure.

Before choosing a structure or optimization, read [the roadmap](docs/roadmap.md)
for the stdlib inventory, priorities, complexity targets, and upstream references.
Inspect the pinned Mojo stdlib to understand overlap and useful building blocks.
Duplication is allowed; stdlib coverage does not block a selected target.
Document differences without requiring a performance advantage to justify it.

## Layout and references

- `src/datastructures/`: reusable library; `tests/`: durable library tests;
  `examples/`: runnable public API examples.
- `sources/`: gitignored upstream Boost C++ source checkouts and comparison
  harnesses. Keep upstream code and licenses here, outside the shipped library.
- `experiments/`: gitignored exploratory implementations and scratch artifacts.
- `profiling/`: gitignored traces, benchmark output, and machine-specific reports.
- `build/`: gitignored generated packages and binaries.

Keep experiment-specific tests in `experiments/<experiment>/tests/` and
profile-specific tests in `profiling/<profile>/tests/`. Run them locally within
their owning work area; exclude them from the global `tests/` scope and default
test task. Promote a test into `tests/` only when it verifies a lasting library
contract independently of the temporary experiment or profile.

Use CLRS, *Introduction to Algorithms*, as the starting curriculum and
algorithmic foundation: select useful topics, state invariants, and justify
correctness and asymptotic bounds. Record the edition when citing sections.
Translate algorithms into idiomatic Mojo APIs and record relevant stdlib overlap.

Test against the pinned Mojo stdlib wherever semantics overlap. Put direct
comparisons in the default native suite. For partial overlap identify the
exact operations covered and use an independent model for the rest.
Use Boost HEAD (record exact revisions) or 1.93.0 as the fallback for new
external comparisons. See [the Kiln assignments](prompts/README.md).

Use Boost C++ as the sole external implementation design and comparison target for now,
including SIMD work. If a component has no identified Boost counterpart, record
that gap and defer its external comparison instead of selecting another library.
Independent native correctness models remain appropriate for tests. Document
matching semantics and configurations before comparing performance.

Before introducing or updating a reference, read [references](docs/references.md).
Record upstream URL, exact revision, relevant files, license, and comparison
procedure in tracked documentation. Recreate ignored directories as needed;
a clean checkout must pass native tests without their contents.

## Git workflow

Adapted from [Modular's Git guidance](https://github.com/modular/modular/blob/main/.cursor/rules/git.mdc).

- Use short-lived feature/fix branches and pull requests; avoid direct commits
  to `main`. Keep branches current by merging or rebasing appropriately.
  Consider a release-branch model when releases require it.
- Commit working increments frequently and atomically. Use concise imperative
  subjects and explain the reason for non-obvious changes. Signing is optional.
- Before committing, inspect the staged diff, run `git diff --cached --check`,
  and complete the applicable validation below. Automate checks in CI when configured.
- Follow project formatting, module boundaries, interfaces, and documentation;
  minimize global state. Review correctness, tests, scope, and maintainability;
  address feedback constructively and collaborate on complex changes.
- Respect `.gitignore`; exclude generated files and secrets. Use environment
  variables or secret managers for credentials. Global ignores handle personal
  artifacts; Git LFS handles necessary large versioned assets.
- Prefer package management over submodules/subtrees unless their complexity is justified.
- Preserve local work when resetting or checking out files. Undo published
  changes with `git revert`; avoid rewriting shared history.
- Understand both sides of conflicts, coordinate with affected collaborators,
  and test resolutions. Use merge tools when helpful.
- Mark releases with annotated SemVer tags. Prune obsolete references carefully;
  use Git maintenance tools when needed.

## Implementation and acceptance

Use traits and compile-time parameters for element types, operations, identities,
comparators, capacities, and SIMD widths when the API benefits. Specialize with
`comptime` rather than runtime dispatch where appropriate; avoid needless
specializations and code-size growth. Prefer safe stdlib ownership primitives.

For metaprogramming design, read the [current manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming).
Use the pinned compiler to verify syntax from these sources. Consult the
mojo-syntax skill when writing Mojo and compile every new specialization
exercised by tests.

For each public operation, document bounds, preconditions, empty-input behavior,
ownership/mutation, and invalidation where relevant. Distinguish worst-case,
amortized, and expected complexity; state memory usage and algebraic assumptions.
Justify complexity from the algorithm and invariants, not elapsed-time plots.

Test boundary cases, adversarial inputs, and deterministic operation sequences
against an independent simple model or pinned reference. Include generic types
and scalar/SIMD equivalence where applicable. Integrate durable library test runners into
`pixi run test`. Run `pixi run fmt`, `pixi run test`, `pixi run build`, and affected
examples before completing changes.

For performance claims, record CPU/ISA, compiler and flags, reference revision,
input distributions and sizes, seed, warmup, repetitions, timing statistics, and
memory behavior. Compare optimized builds with matching semantics and consumed
results. Separate construction from steady-state operations. Store raw results
under `profiling/`; keep reproducible methodology and conclusions in tracked docs.
