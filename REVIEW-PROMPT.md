# Review This Token Stack

You are reviewing a sanitized record of a real Claude Code setup (and, until September 2026,
Codex) built to spend fewer tokens. Read README.md, docs/UPDATE-2026-12-22.md, docs/SETUP.md,
docs/VERIFICATION.md, docs/MEASUREMENTS.md and docs/HANDOFF.md, in that order, then read every
source and test file you will run.

First explain what each part does, what was corrected, and which results were measured
versus modeled. Do not assume this machine matches the source workstation. Check the current
official documentation for the installed client versions.

Then review the code and, within the owner's authorization, run local checks:

1. Run `python3 tests/test_guard.py`. Run `python3 tests/test_adapter.py` if RTK is installed.
2. Inspect the owner's actual hook configuration without printing credentials. Never
   replace it wholesale or copy a trust hash from elsewhere. Preserve an existing
   guard and its order. Owner trust and approval is a real gate.
3. Prove that the installed hook fires:
   - Claude Code: run `false && git push --force TOKEN_STACK_INERT_CANARY`. It must be denied.
     It does nothing if the guard is missing.
   - Codex, with the hook installed and trusted: run `python3 tools/host_probe.py --check`.
     It uses a local fixture and no provider model. Confirm the executed RTK rewrite, the
     successful result reaching the next request, and denial before nested execution.
     An invented outer `exec` hook payload is not proof of a deployed guard gap.
4. Review edge cases: malformed input, processor or guard errors, repeated rewriting,
   several commands in one line, heredocs and quoted examples. Do not execute dangerous
   commands: hand them to the guard as text, the way `tests/test_guard.py` does. The guard
   is a net for mistakes. Name its real limits without silently widening or weakening it.
5. Run the usage census self-test. With permission to read local transcripts, obtain
   deduplicated totals. Keep raw transcripts and personal configs private.
6. Run `claude -p "/context"` and name the largest parts a fresh session loads: agents,
   instruction and memory files, skills, tools. Look for skills listed without a description.
7. Cost context caps, effective effort, memory-index size, targeted reads and instruction
   overhead. Include summary, cache-rebuild and recovery costs and acceptance quality in any
   proposed A/B. Never translate local RTK estimates into subscription savings.
8. Do not install the alternatives listed as rejected, enable a proxy, load a GPU model,
   modify memory, change model defaults, publish, spend, commit or push without authorization.

Return a short verdict and a review file with:
- confirmed working behavior and exact test output;
- reproducible defects ranked by severity, with file/line references;
- portability problems and anything you could not verify;
- the smallest justified repair and the checks that would prove it;
- open decisions for the owner, with numerical tradeoffs rather than promises.

Do not call the work complete merely because config parsing or offline tests pass.
Do not report corrected history as a current defect. If implementation is requested later,
back up first, make focused changes, verify behavior and stop.
