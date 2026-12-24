---
name: capturing-session-knowledge
description: 'Captures durable project learnings that prevent repeated agent mistakes. Use when ending a session after discovering non-obvious project constraints, failure causes, or efficiency shortcuts.'
---

# Capturing Session Knowledge

Use this skill to distil what the session revealed that a fresh agent should
know before starting the next one. The goal is to avoid repeating mistakes and
to carry forward project-specific knowledge that is not obvious from the code.

## Mental model

Ask: _"What would I tell a fresh agent at the start of the next session to make
it faster and avoid the same traps?"_

Not: _"What did we do in this session?"_ — that belongs in commits and PRs.

## Target file

Write only to `docs/ai/project-learnings.md`.

This file is listed in the agent entrypoint files under **Read Next**, so every
session loads it automatically.

Never save durable knowledge only in `.tmp`, editor workspace storage, chat
session resources, or any other transient location. It must land in
`docs/ai/project-learnings.md` so the next session can read it.

Create the file if it does not exist yet:

```markdown
# Project Learnings

Project-specific learnings captured from agent sessions.
Each entry is an atomic, actionable insight to avoid past mistakes.
```

## What to capture

Each entry must be atomic and actionable:

- **Repeated preventable agent mistakes** — missing bootstrap/skill routing,
  wrong shell invocation, or a broad fallback after a focused command failed.
- **Errors with a known cause** — something that failed and why, so it is not
  retried blindly (e.g. "gradle deployFast fails on this module because X; use
  blade deploy instead").
- **Non-obvious working patterns** — what to do instead of the intuitive
  approach (e.g. "clearing OSGi cache is required after changing a
  portlet-model-hints.xml").
- **Project constraints discovered at runtime** — gotchas not visible in the
  code (e.g. "this workspace has two active nodes; changes must be deployed to
  both").
- **Efficiency shortcuts** — sequences or flags that save significant time.

## What NOT to capture

- The narrative of how an issue was resolved — that belongs in the commit
  message or PR description.
- Facts derivable on demand from `ldev context --json` or similar commands.
- Temporary workarounds that should become permanent code fixes.
- Issue-specific state (task IDs, branch names, specific file paths changed).
- Stable project structure or conventions — those belong in
  `docs/ai/project-context.md`.

## Format

One learning per section. Lead with the **situation** that triggers the rule,
then the **action** or **fact**. Keep each entry to 1–3 lines.

```markdown
## <short label>

<When / situation>: <what to do or know>.
```

E.g. `## OSGi cache after portlet-model-hints change` / "After editing
portlet-model-hints.xml, clear the OSGi cache before deploying or the change
will not take effect."

Do not write more than 5–6 new entries per session. Fewer, sharper entries are
more useful than an exhaustive log.

## When the learning is about `ldev` itself, not this project

Some learnings fail the "helps a fresh agent on this project" test but matter
more broadly: a shipped skill gave wrong or incomplete guidance, or a
command's `--help` didn't mention a step that turned out to be required.
Trapped in one project's `project-learnings.md`, that never reaches `ldev`'s
maintainer or any other project using the same skill.

`mordonez/ldev` is a **public** repository: draft the issue with neutral examples
instead of hosts, customer or project names, content or credentials. Show the user
the draft; once they approve it, open the form for them to submit:

```bash
gh issue create --repo mordonez/ldev --web --template skill_feedback.yml --title "[Skill]: <summary>"
```

No `gh`? Give the user https://github.com/mordonez/ldev/issues/new?template=skill_feedback.yml
