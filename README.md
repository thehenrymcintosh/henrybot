# henrybot

Claude Code skills for getting good results from LLM programming by massively constraining what the code can do.

- **[`discipline`](skills/discipline/SKILL.md)**: make a change the right way. Two types of code, no ifs in type 1 code, method shape `(dependencies, data, options?)`, schemas linked to types, whole aggregates, transactions only in repo saves.
- **[`unfuck`](skills/unfuck/SKILL.md)**: bring an existing repo under control. Map it onto domain / application / infrastructure, spot how it breaks the patterns, write the AGENTS.md files, and add ratcheted lint rules and an import test.

## Install

Link the skills into your user skills directory:

```sh
for skill in skills/*/; do ln -sfn "$PWD/$skill" ~/.claude/skills/"$(basename "$skill")"; done
```

Then use `/discipline` or `/unfuck` in Claude Code.
