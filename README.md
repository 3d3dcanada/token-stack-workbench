# Token Stack Workbench

[![Checks](https://github.com/3d3dcanada/token-stack-workbench/actions/workflows/checks.yml/badge.svg)](https://github.com/3d3dcanada/token-stack-workbench/actions/workflows/checks.yml)
[![Licence: Apache-2.0](https://img.shields.io/badge/licence-Apache--2.0-blue.svg)](LICENSE)

**Measure and check a coding agent setup that spends fewer tokens, and prove that its safety hook really fires.**

This is the cleaned-up record of a Linux workstation where Claude Code runs every day. It holds a command guard with its test lists, a
tool that counts the tokens you really used, the measurements behind each recommendation, and a review prompt you can hand to another
person or agent before you copy anything.

Built by [3D3D](https://3d3d.ca) with Claude and Codex. Last updated December 22, 2026.

> The main lesson: **test what executes.** A hook listed in a config file is not proof that it runs, rewrites or blocks anything.

## What It Found

| | Before | After |
|---|---:|---:|
| Tokens a fresh Claude Code session loads | 71.7k | 39.4k |
| Dangerous commands the guard missed, of 67 | 19 | 0 |
| Harmless commands the guard stopped, of 51 | 21 | 0 |

What made a session lighter: agent files kept inside the project that uses them, rules moved out of the memory index, and an index of one
line per item. The full story is in [docs/UPDATE-2026-12-22.md](docs/UPDATE-2026-12-22.md).

From the September study of 75 sessions and 13,231 requests ([docs/MEASUREMENTS.md](docs/MEASUREMENTS.md)):

- **Count by request ID.** Adding up every content block overstated output tokens 2.81 times.
- **Earlier compaction is the largest modelled saving.** Holding the same requests to 200k tokens removes 54.84% of input, before the cost
  of summaries and cache rebuilds. This was modelled, not run.
- **Keep the full reads you need.** Reading the right lines and rereading less beat adding another automatic context layer.
- **RTK's counters are estimates,** not money saved.

## Quick Start

You need Linux, Bash, Python 3.11 or newer and Git. Read the code before you run it. Nothing here installs itself or edits your settings.

```bash
git clone https://github.com/3d3dcanada/token-stack-workbench.git
cd token-stack-workbench
python3 tests/test_guard.py                          # the guard against both lists; nothing on them is run
python3 tools/usage_census.py --self-test
python3 tools/usage_census.py --since 2026-12-01     # your own Claude Code history, totals only
```

See what a fresh session of yours loads:

```bash
claude -p "/context"
```

To connect the guard and [RTK](https://github.com/rtk-ai/rtk) to Claude Code, follow [docs/SETUP.md](docs/SETUP.md). Then prove that the
guard fires. Ask Claude Code to run this line, which does nothing even if the guard is missing:

```bash
false && git push --force TOKEN_STACK_INERT_CANARY
```

It must come back as `3D3D guard BLOCKED`.

## What Is Inside

| Path | What it is |
|---|---|
| `src/3d3d-guard.sh` | A hook that stops a short list of commands you cannot undo: wiping home or system folders, disk wipes, force pushes, repository deletion, power off. It also stops inline Python that could run for ever. |
| `tests/test_guard.py` | The two lists for the guard: 67 commands that must stop and 51 that must pass. |
| `tools/usage_census.py` | Counts recorded usage from your own transcripts, once per request, without printing their contents. |
| `src/rtk-pre-tool.py` | For Codex: check, guard, shorten through RTK, guard again. It blocks the command when any of its own steps fails. |
| `tests/test_adapter.py` | Tests for the Codex adapter. They need RTK at `~/.local/bin/rtk`. |
| `tools/host_probe.py` | For Codex: runs the real local program against a scripted endpoint and checks that the rewrite and the denial happen. No model calls. |
| `tests/test_host_validation.py` | Tests for the probe's own checks. |
| `REVIEW-PROMPT.md` | One prompt that walks a reviewer through the whole setup. |

The Codex parts date from September 2026 and Codex 0.154.0. Codex is no longer used on the source workstation, so the probe has not been
run since then. The adapter's own tests pass with RTK 1.4.0.

## Limits

- The guard reads the command it is given. It does not see inside a script file, a variable that holds a path, an alias, encoded text or
  another program's own delete call. It is a safety net for mistakes, not a sandbox.
- It lets you delete a folder inside your home, such as `~/Documents`, and it does not stop `git reset --hard` or deleting a remote branch.
- It can still stop a harmless command. Inline Python, Node, Perl or Ruby that can start programs is judged by its words, so a dangerous
  command quoted inside that code is refused.
- When the guard cannot read its input, it lets the command through. The Codex adapter does the opposite and blocks.
- Never copy hook trust hashes from another machine, and keep a guard you already have.

This repository holds no transcripts, memory, credentials, customer records or personal settings.

## Documentation

1. [REVIEW-PROMPT.md](REVIEW-PROMPT.md): start here if you are reviewing.
2. [docs/UPDATE-2026-12-22.md](docs/UPDATE-2026-12-22.md): what changed in December and why.
3. [docs/SETUP.md](docs/SETUP.md): connecting it on another machine.
4. [docs/MEASUREMENTS.md](docs/MEASUREMENTS.md): the September numbers and how they were counted.
5. [docs/VERIFICATION.md](docs/VERIFICATION.md): what was proven, when, and what was not.
6. [docs/HANDOFF.md](docs/HANDOFF.md): the September history: what was installed, corrected and rejected.
7. [docs/SOURCES.md](docs/SOURCES.md): the official documentation used.

## Contributing

Fixes and ideas are welcome. [How to send one](https://github.com/3d3dcanada/.github/blob/main/CONTRIBUTING.md). Report a security problem [in private](../../security/advisories/new).

## Licence

Apache License 2.0. See [LICENSE](LICENSE). RTK, CodeGraph, Claude Code, Codex and every other dependency keep their own licences; nothing
here grants rights to them.

Copyright 2026 3D3D.
