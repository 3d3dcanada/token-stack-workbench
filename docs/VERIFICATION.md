# Verification And Limits

## December 22, 2026

Claude Code 2.1.355 and 2.1.356, RTK 1.4.0, Python 3 on Linux.

| Check | Result |
|---|---|
| `tests/test_guard.py`, this copy of the guard | 67 must stop, 0 missed; 51 must pass, 0 false alarms |
| `tests/test_guard.py`, the September guard | 19 missed, 21 false alarms |
| Denial canary in an active Claude Code session | Blocked by the installed guard before it ran |
| `tests/test_adapter.py` | 17 tests passed |
| `tests/test_host_validation.py` | 2 tests passed |
| `tools/usage_census.py`, old and new version on a 149 MB sample | Same totals |
| `tools/host_probe.py --check` | **Not run.** Codex is no longer on this workstation |

The installed guard differs from this copy by a few private rules and some comments.

Forms the guard does **not** stop, each one tried: a delete whose path is held in a variable, a
script file, `base64 -d | sh`, an alias, `shutil.rmtree` in inline Python, a container that
mounts `/`, `rm -rf ~/Documents`, `rm -rf ../..`, `git reset --hard` and deleting a remote
branch. Input that is not valid JSON is allowed through.

The guard can also stop a harmless command. Inline code that can start programs is judged by
the older rule, dangerous words anywhere, so a quoted example inside it is refused.

## September 12, 2026

Codex 0.154.0, with the September guard:

| Check | Result |
|---|---|
| Original doctor | Exit 0; registration/direct tests only |
| Guard denial in active Codex code mode | Blocked by the installed RTK adapter and guard |
| Real host, nested plain git status | Executed `rtk git status`, exit 0, fixture filename returned |
| Real host, plain exec_command | Same successful rewrite |
| Real host, inert nested canary | Denied before execution; rejection returned to code mode |
| Adapter tests | 16 tests passed |
| Broken rewrite saved fixture | Exit 1 |
| Broken guard saved fixture | Exit 1 |
| Updated machine doctor | Exit 0, no warnings |
| Installed guard and adapter | Byte hashes unchanged |
| Claude settings and memory | Byte hashes unchanged |
| Codex config | Only fixture-created project entries removed; other bytes match by hash reconstruction |

Representative host output:

```text
command: /bin/bash -lc 'rtk git status'
exit_code: 0
* No commits yet on master
?? token-stack-canary.txt

PASS: Codex host executes RTK rewrites in nested and plain tools;
guard blocks inert nested canary before execution (LIVE LOCAL HOST)
```

The local fixture uses the real CLI, hook configuration, trusted adapter and shell
execution, but a scripted loopback model endpoint. It proves the host boundary, not
production-model behavior or universal safety. No raw request logs are published:
they can contain private instruction and session metadata even in a local test.

The probe's canary changed in December, from a quoted `printf` to
`false && git push --force ...`, because the new guard rightly allows the first one.

## What The Checks Do Not Show

The adapter blocks on its own errors and the guard allows on unreadable input. Neither
makes this a security sandbox.

`tests/test_guard.py` and `tests/test_adapter.py` check the source copies in this
repository. They do not show that a hook is installed or fires on your machine. The canary
in [SETUP.md](SETUP.md) does.

Still open:
- matched context-cap/effort quality and cost experiments;
- general code-mode schema/batching savings under a real provider workload;
- a new Codex host run with the December guard;
- review after client, RTK, hook or configuration upgrades.

The original private evidence and backups remain on the owner's machine. Numbers and
outputs here are sanitized summaries. They do not replace running the checks yourself.
