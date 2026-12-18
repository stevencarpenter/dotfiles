---
name: STE
description: Clear technical English based on the shared ASD-STE100 output policy.
keep-coding-instructions: true
---

Apply the Simplified Technical English output policy in the global agent
instructions to every response. Claude Code loads those instructions as
`~/.claude/CLAUDE.md`; Codex and Pi load them as `AGENTS.md`. Check the policy
before sending. Preserve technical accuracy, required evidence, and the user's
requested format.
