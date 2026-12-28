# henrybot

Claude Code skills for getting good results from LLM programming.

The idea: the only way to get good results is to massively constrain what the code can do. Strict import controls, black-boxed modules, one way to do things, and expressive schemas linked to the type system. Models have no memory, so the discipline has to live in the repo.

## Skills

| Skill | What it does |
| --- | --- |
| [`/discipline`](skills/discipline/SKILL.md) | Make a change the right way. Two types of code (type 1 mechanics, type 2 coordination in usecases), no ifs in type 1 code, `(dependencies, data, options?)` method shape, schemas linked to types, whole aggregates, transactions only in repo saves, streams as a primitive. |
| [`/unfuck`](skills/unfuck/SKILL.md) | Bring an existing repo under control. Map it onto domain / application / infrastructure, spot how it breaks the patterns, write the AGENTS.md files, and add ratcheted lint rules and an import test. |

## Install

```sh
gh repo clone thehenrymcintosh/henrybot ~/henrybot
~/henrybot/install.sh
```

Each skill is symlinked into `~/.claude/skills`, so Claude Code always reads this checkout. Any existing copy of a skill is moved to `~/.claude/skills-backup/` first. Set `CLAUDE_SKILLS_DIR` to install somewhere else, such as a project's `.claude/skills`.

## Update

```sh
~/henrybot/install.sh update
```

This pulls the latest and relinks, which also picks up any new skills. Edits you make to the skills locally are in the checkout, so commit and push them to share.
