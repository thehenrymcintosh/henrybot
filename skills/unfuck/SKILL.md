---
name: unfuck
description: "Unfuck an existing repo: add AGENTS.md files, spot the nuances of how the repo breaks the patterns of the discipline skill (two types of code, no ifs in type 1, strict import controls, schemas linked to types, whole aggregates), and update the agent files and linting so the rules are enforced. Use when the user says unfuck, or asks to add agent instructions, architecture rules or lint enforcement to a repo."
---

# Unfuck a repo

The only way to get good results from LLM programming is to massively constrain what can be done with the language: strict import controls on modules, black-boxing modules to keep things strictly isolated, one way to do things, and very expressive schemas linked to the type system. Models have no memory, so the discipline has to live in the repo: linting and tests first, AGENTS.md second.

The target is `~/.claude/skills/discipline/SKILL.md`. Read it first. This skill doesn't refactor the code. It puts the controls in and lists what to fix.

## 1. Look at what's there

- Language, framework, package layout, entrypoints.
- Existing AGENTS.md, CLAUDE.md and READMEs: what the repo already says about itself.
- Lint, formatter and type-check config, and how CI runs them.
- Tests: fixture builders, in-memory implementations, whether persistent and in-memory implementations run on the same suite.
- The import graph (`npx madge --circular --extensions ts src`, dependency-cruiser, or `go list -deps`).
- `git log --stat`: the files changed most are where the rules matter most.

## 2. Map it onto domain, application and infrastructure

- **domain:** core type definitions and schemas, for entities and messages (event schemas live here too). Errors live here, and so does the authorised actor & context for the request (a domain entity). So do all the primitive type helpers, like object mappers and stream transforms. Domain takes no dependencies and avoids options.
- **application:** interface type definitions and usecases. All type 2 code. Observability (logging/tracing) is a dependency, with its interface defined here.
- **infrastructure (externals):** drivers, interface implementations for dependent systems, external API definitions. Plumbing and parsing.

Keep the repo's own names if they're consistent. Renaming is the user's call.

## 3. Spot how it breaks the patterns

Search for each one. Record counts and the worst examples with `file:line`. When a pattern is broken in one consistent way, find out why before calling it wrong: that's the nuance.

| Broken pattern | What to look for |
| --- | --- |
| Wrong method shape | not `(dependencies, data, options?)`; positional primitive params; domain methods taking dependencies; `data` holding loose fields instead of entire aggregates or entity ids; behavioural flags in `options`; dependencies typed as concrete classes rather than application interfaces; dependencies holding data (config values, ids, the actor) instead of only methods; dependencies not built in one `buildAdaptors` |
| Ifs in type 1 code | `if` and ternaries in domain and infrastructure; business decisions in handlers |
| Assumptions not decoupled | functions taking a stream or a filename, union parameters, `typeof` / `instanceof` checks, mode flags, booleans, optional values changing logic |
| Not field agnostic | `...(typeof x !== 'undefined' ? { x } : {})`, hand-written DTOs and mappers repeating entity fields |
| Types not linked to schemas | interfaces next to a schema of the same shape, `as` casts, entities built without the schema |
| Partial entities | `Partial<Entity>`, random fields passed around, single-column updates |
| Entities coordinated | transactions spanning repositories, transactions outside repo save methods |
| Storage leaking into type 2 | SQL, S3 keys, vendor types in usecases; no query shapes |
| Helpers and messages not in the domain | `utils/`, `helpers/` or `lib/` directories of object mappers and stream transforms; event schemas defined in infrastructure or next to a queue client |
| Errors not in the domain | error classes in infrastructure or application, library errors thrown across interfaces, stringly-typed errors, thin errors that don't say what went wrong, errors thrown late after work that then has to be undone, HTTP status codes on domain errors |
| Usecases calling usecases | imports between usecases; shared phases that should be type 1 |
| Events not split properly | publishing done directly with a client instead of through a dependency; consumers that decide things instead of parsing and calling a usecase |
| Observability not a dependency | global logger or tracer imports, `console.log`, logging in usecases instead of through the injected dependency |
| Actor not a domain entity | usecases taking loose user ids, tokens or raw headers; ambient context (globals, `AsyncLocalStorage`) |
| Import violations | sibling or ancestor imports, imports past an `index.ts`, `export *`, cycles, wrong global order |
| Versioning in the wrong place | breaking API changes where an extension would do; version branches inside usecases; one handler branching on versions where each versioned endpoint could have its own |
| Fat usecases | too many steps, no sub-coordinators, not readable semantically |
| Missing safety | no validation of the aggregate on save, no version number, operations not idempotent, big datasets loaded into arrays instead of streams |
| Tests in the wrong shape | tests not in a `/test` directory mirroring the main one; no shared fixture builder; in-memory and persistent implementations on different suites; heavy e2e tests instead of usecase tests |
| External types hanging about | shared `types/` of remote API shapes outside their adaptor; generated clients used directly in application |
| Pointless DTOs | DTOs repeating entity fields, where a `newAggregate` in the domain or a derived entity would do |
| Assuming the calling context | repo methods that throw on not found; `get` / `find` pairs; adaptors reading `process.env` themselves instead of being passed config |

## 4. Report, then agree

Before writing anything big, show the user:
- the mapping to domain, application and infrastructure
- the broken patterns, with counts and two or three examples each
- the nuances, and which ones to keep as documented exceptions
- what you'll add

The layout and permitted imports are architectural decisions. Get them confirmed.

## 5. Write the AGENTS.md files

- **Root:** what the repo is, the layout, the import rules, the two types of code, the commands. Link to each layer's file instead of repeating it.
- **One per layer:** what lives there and what doesn't, each rule with a one-line why, and one canonical example file per pattern. Models copy the code next to them, so the example matters more than the prose.
- **Recipes** in the repo's real paths: add a field (domain, fixture builder, migration), add an entity, add an external.
- **Exceptions** agreed in step 4, with their reasons.

Keep them short. If there's no CLAUDE.md, create one containing `@AGENTS.md`.

## 6. Update the linting

Anything that can be checked should be. Baseline what exists today so the checks pass now and block anything new. The baseline only shrinks.

**tsconfig:** `strict`, `exactOptionalPropertyTypes`, `noUncheckedIndexedAccess`, `noFallthroughCasesInSwitch`.

**ESLint** `no-restricted-syntax`, scoped per layer with `files`. Starting points; check them against the repo's error handling:

```js
// type 1 code (domain, infrastructure): no ifs. Errors are thrown and caught, so error handling needs no ifs.
// Switches are avoided but allowed (e.g. drivers converting errors to status codes), so they aren't banned.
// Where an if is undesirable but ok (e.g. version logic in a driver that can't have a handler per version),
// use `// eslint-disable-next-line no-restricted-syntax -- <reason>`, so every exception is visible and explained.
{ selector: "IfStatement", message: "No ifs in type 1 code. Decouple the assumption." },
{ selector: "ConditionalExpression", message: "No ifs in type 1 code. Decouple the assumption." },
// everywhere
{ selector: "SpreadElement > ConditionalExpression, SpreadElement > LogicalExpression",
  message: "Not field agnostic. Use the shared util or the schema." },
{ selector: "BinaryExpression[left.type='UnaryExpression'][left.operator='typeof'][right.value='undefined']",
  message: "Optional values shouldn't change the logic. Let the caller pick one of n methods." },
{ selector: "TSAsExpression:not([typeAnnotation.typeName.name='const'])",
  message: "No casts. Parse it with the schema." },
{ selector: "ExportAllDeclaration", message: "index.ts exports names explicitly." },
{ selector: ":function > .params[typeAnnotation.typeAnnotation.type=/^TS(String|Number|Boolean)Keyword$/]",
  message: "Methods are (dependencies, data, options?), all objects. No positional primitives." },
```

Use `max-params` at 3 (1 in domain). The import test (below) also checks the method shape: in application and domain, `data` types resolve only to domain, `dependencies` types resolve only to application interfaces, and `options` types (pagination and the like) resolve to the types next to the repo interfaces in application. Domain never imports them. `buildAdaptors`, exported from the root of infrastructure, is the one place infrastructure implementations are constructed. Only drivers import it, and e2e tests mock that import with test adaptors. In Go, `ctx` comes first, then `(dependencies, data, options?)`. Cancellation and pagination go in `options`.

Add `@typescript-eslint/no-explicit-any` and `no-console`. Use `no-restricted-imports` so vendor SDKs, SQL, and logging or tracing libraries stay in infrastructure, and so `AsyncLocalStorage` isn't used for the actor. Baseline with ESLint bulk suppressions (`eslint --suppress-all`, later `--prune-suppressions`).

**Go:** golangci-lint `depguard` for imports and `forbidigo` for banned calls, baselined with `new-from-rev`. Rules a linter can't express (no ifs in type 1 code) go in a small `go/ast` architecture test.

**Import test**, in the repo's test runner. Walk every import (ts-morph, the TypeScript compiler API, or `go/packages`) and allow only:
1. direct sibling files,
2. the `index.ts` of a child directory,
3. the `index.ts` of the level's globals, in the order infra → app → domain,
4. edges in an explicit `permittedEdges` list, each with its reason.

No siblings, no ancestors, no cycles. Today's violations go in a baseline, and the test fails if a baselined edge is fixed but not removed from the list, so it ratchets.

**Feedback:** suggest a Claude Code `PostToolUse` hook on Edit and Write that lints the changed file. Wire everything into the repo's `check` / `lint` command and CI.

## 7. Check it works

Run the full lint, type check and tests. All must pass with the baseline. Then add one violation of each kind in a scratch change, confirm each is caught, and revert.

Finish with:
- what was added and where
- baseline counts per rule
- a backlog, most-changed files with the most violations first, each item small enough for one change with the `discipline` skill
