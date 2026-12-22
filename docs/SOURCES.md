# Sources And Provenance

Upstream tools are not included in this repository:

- [RTK](https://github.com/rtk-ai/rtk)
- [RTK savings explanation](https://github.com/rtk-ai/rtk/blob/master/docs/guide/resources/savings-explained.md)
- [CodeGraph](https://github.com/colbymchenry/codegraph)
- [Headroom](https://github.com/headroomlabs-ai/headroom)

Official documentation used, read again on December 22, 2026 except where marked:

- [Claude Code hooks](https://code.claude.com/docs/en/hooks-guide) and [hooks reference](https://code.claude.com/docs/en/hooks)
- [Claude Code skills](https://code.claude.com/docs/en/skills): the size limit of the skill list
- [Claude Code subagents](https://code.claude.com/docs/en/sub-agents): the 15,000-token warning
- [Claude Code memory](https://code.claude.com/docs/en/memory): `CLAUDE.md`, `AGENTS.md` and the memory index
- [Claude Code model and context settings](https://code.claude.com/docs/en/model-config)
- [Thinking and cost](https://platform.claude.com/docs/en/build-with-claude/thinking-steering-and-cost) (September 2026)
- [Codex hooks](https://learn.chatgpt.com/docs/hooks) (September 2026)

The owner keeps the original dated reports, review boards and private evidence from September
and December. This repository summarizes them instead of publishing their private project
names, machine paths, logs or memory contents.

The guard and adapter are portable copies of the working local files. The adapter expects the
guard beside it, where the original pointed at a fixed path. The guard leaves out a few private
rules. The loopback host probe and the usage census were prepared during the September 12
verification. The census is a smaller reusable extract; the private analysis also measured Read
text, memory size and effort cohorts.

Install, version and licence decisions belong to the recipient. The repository does not
redistribute RTK, CodeGraph, Headroom, model weights or client binaries.
