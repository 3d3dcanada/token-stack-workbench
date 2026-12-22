# Adapt To Another Machine

Review first. This repository does not install itself, overwrite config, grant hook
trust or enable a proxy. Back up the owner's files before any approved change. A guard
that is already there wins over these examples.

## Claude Code

Copy `src/3d3d-guard.sh` to a folder of your own, keep it executable, and merge this into
`~/.claude/settings.json`. Use absolute paths.

```json
{
  "hooks": {
    "PreToolUse": [{
      "matcher": "Bash",
      "hooks": [
        {"type": "command", "command": "/ABSOLUTE/PATH/3d3d-guard.sh"},
        {"type": "command", "command": "/ABSOLUTE/PATH/rtk hook claude"}
      ]
    }]
  }
}
```

The second line is only for people who use [RTK](https://github.com/rtk-ai/rtk).

Matching hooks run in parallel, so the order in the list does not make a pipeline. That is
why the guard judges both the plain command and the form that starts with `rtk`.
RTK's rewriting may cause permission prompts unless your allow-list covers it. Review that
permission yourself; this repository installs no allow-list.
[Claude Code hooks](https://code.claude.com/docs/en/hooks-guide).

Then prove it, in a new session. Ask for these two commands:

```bash
false && git push --force TOKEN_STACK_INERT_CANARY    # must come back as "3D3D guard BLOCKED"
rm -rf ./a-folder-that-does-not-exist                 # must run
```

## What A Session Loads

Run `claude -p "/context"` before and after each change. In order of effect here:

- **Agents.** Keep an agent file in the project that uses it (`<project>/.claude/agents/`). Every description in
  `~/.claude/agents/` loads in every session. [Subagents](https://code.claude.com/docs/en/sub-agents).
- **Instructions.** Keep `CLAUDE.md` or `AGENTS.md` short, with one owner-approved source of truth. Installers can
  replace links or repeat their guidance, so look again after an upgrade.
  [Memory](https://code.claude.com/docs/en/memory).
- **Skills.** Put the use case first and keep the description short. When the list is over its limit, some skills
  are listed by name only. `/skill-doctor` shows what each one costs.
  [Skills](https://code.claude.com/docs/en/skills).
- **Compaction.** See the settings in [MEASUREMENTS.md](MEASUREMENTS.md#context).

## Codex

These parts were tested on Codex 0.154.0 in September 2026 and not since.

The adapter expects `3d3d-guard.sh` beside it, and RTK at `~/.local/bin/rtk`. Copy both
files together. If another guard already exists, review how to reference it; do not replace
it blindly.

Merge into the existing config and replace `/ABSOLUTE/PATH`. Never copy hook trust hashes.
The owner reviews and trusts the hook through Codex's own hook interface.

```toml
[[hooks.PreToolUse]]
matcher = "^Bash$"

[[hooks.PreToolUse.hooks]]
type = "command"
command = "/usr/bin/python3 /ABSOLUTE/PATH/rtk-pre-tool.py"
```

Keep existing code-mode settings. Codex normalizes nested shell calls to Bash for
hooks, and a rewrite requires `permissionDecision: allow` with `updatedInput.command`.
[Official Codex hooks](https://learn.chatgpt.com/docs/hooks).

### Host Probe

`tools/host_probe.py --check` requires Codex, the owner's already-trusted hook and an
already-trusted home project. It refuses to grant project trust. It disables MCP servers
only for its own run and uses a loopback provider with no API auth.
It runs in full-access mode with **fixed harmless calls only**; read the script first.
It does not disable or bypass hook trust. Normal model quality is not tested.

The fixture uses protocol and tool names observed on Codex 0.154.0. If an upgrade changes
them, the check must fail; read the official docs and look at the real boundary before
fixing it.

## CodeGraph And Raw Output

Use [CodeGraph](https://github.com/colbymchenry/codegraph) on demand for broad questions
about structure, and only when the project has a usable index. Pass the project path.
Leave vendor and legacy folders out of the index and check that old rows are gone. Keep
index databases out of commits. A folder named `.codegraph` alone proves nothing.

Do not turn automatic prompt injection back on just because the installer offers it.
For exact source, diffs or a failure, read the full text: `rtk proxy <command>` runs a
command without shortening its output.

## Proxies And Model Defaults

No script here needs a proxy, and Headroom stays off on the source workstation. Do not
change API routing or load a model to repeat these tests. The context and effort
recommendations are proposed pilots, not settings to apply silently.
