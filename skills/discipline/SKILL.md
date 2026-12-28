---
name: discipline
description: "Make a change with discipline and consistency: all type 2 code (intent and coordination) in application usecases, type 1 code (mechanics) with no ifs, schemas linked to the types, whole aggregates only, transactions only in repo save methods. Use when adding or changing a feature, entity, field, query, stream or external integration, or when the user asks for a change done cleanly."
---

# Make a change with discipline

Software engineering is a matter of discipline and consistency. Read the AGENTS.md files for every layer you touch first. The repo's own rules override this skill where they're more specific.

This skill specifies structure and desired outcomes. It isn't trying to solve all of engineering. It optimises for a code structure that is resilient to a business changing its mind and extending stuff. How each thing is modelled in its context is still up to the engineer.

## Two types of code

There are only 2 types of code:

1. **Type 1: mechanical code to execute a task.** It's all about capabilities.
2. **Type 2: code which determines intent and coordinates the mechanics to do the task.** It just organises the capabilities into features.

| Layer | Holds | Type |
| --- | --- | --- |
| `domain` | All the core type definitions and schemas, for entities and messages (event schemas live here too), including errors and the authorised actor & context for the request. Also all the primitive type helpers, like object mappers and stream transforms. Domain is imported all over the place to keep things in a consistent language. | 1 |
| `application` | All the interface type definitions and all the application usecases. **ALL type 2 code lives here.** Application is basically where everything interesting lives. | 2 |
| `infrastructure` (aka externals) | All drivers, interface implementations for dependent systems, and external API definitions. Mostly plumbing and parsing. | 1 |

Computation belongs in the domain or in externals, depending on the nature of the computation. Pure language stuff goes in domain. Anything that needs an external dependency (file system, network, whatever) lives in infrastructure. Domain is the tighter restriction and allows more reuse, so prefer it. Externals are complicated, so they can have a self-similar structure to the main application if sufficiently necessary, where the domain there is the language of the remote system, ideally all generated.

## Rules

**Method shape**
- All methods have the shape `(dependencies, data, options?)`, and all 3 params are objects.
- Nothing in domain takes dependencies, and domain methods should avoid options, so domain methods are `(data)`.
- `dependencies` can only use interfaces from application, and hold no data, only methods. Config values, ids, the actor and anything else that is data never go in dependencies.
- `data` can only use types from the domain, and can only contain entire aggregates or entity ids.
- `options` are mostly not needed. Behavioural flags are bad. Options are for data that isn't part of the domain but affects how the call runs, like pagination for queries or cancellation (an `AbortSignal` or deadline). The pagination and option types live next to the repo interfaces in application, so usecases can import them easily, but domain never can.
- All dependencies are exported together in an `adaptors` object returned from the `buildAdaptors` method exported from the root of infrastructure. Only the drivers import it, and they pass it in as `dependencies`. In e2e tests this import is mocked with test adaptors.
- If the language requires a first arg (e.g. Go's `ctx`), it comes first, then `(dependencies, data, options?)`.

**No ifs in type 1 code**
- Ifs are the enemy of black-boxing. There should be zero conditional logic inside type 1 code. Loops are ok, error handling is different, and parsing isn't conditional logic, it's an assertion. Parsing goes through the schemas, so hand-written parse logic should be rare.
- All ifs are eliminated by decoupling of assumptions. If you could pass either a stream or a filename to a type 1 function, that is wrong. Always require a stream (source agnosticism). Instantiating the stream from the filename happens separately.
- Decouple source and destination. There should always be a coordinator in between, where the assumption lives.
- Instantiating a stream (from a file, S3, a pg query) or writing a stream (to disk, S3, Typesense) is I/O, so it lives in infrastructure. Everything in between should mostly be transforms, which do no I/O, so they live in domain. Collecting a stream, or converting an array to a stream (which we'd likely only do for testing), is pure too, so it also lives in domain.
- Switches are avoided if possible, but allowed if needed. Example: a driver catching errors and converting them to status codes. Errors don't intrinsically have a status code, because that's an HTTP thing, so something in the external drivers has to do it.
- Optional values are ideally not needed. If they are, they should not affect the logic. If optional values change things significantly, the caller should figure out which it has, and there should be n appropriate methods to choose from.
- Be field agnostic. Never write `...(typeof update[test] !== 'undefined' ? { test } : {})`. That's a shitty parse LLMs do a lot. Use a nice reduce or a primitive type helper from the domain instead, or let the schema do it.

**Usecases (type 2)**
- One usecase per file, named for what it does (e.g. `publishRelease.ts`).
- Usecases are usually pretty thin coordination work. The coordinating function should read semantically, the way you'd explain the feature.
- Too many steps in a usecase is a code smell. For things that require a lot of coordination, use sub-coordinators.
- Usecases generally don't call other usecases, because usecases are type 2 and just coordinate type 1 stuff. If they overlap, make the overlap type 1. That minimises code, but minimising code isn't that important in the scheme of things: DRY is significantly less important as a rule than the rest of these rules.
- Usecases should evolve. API changes should be extension only where possible.
- Depending on the API versioning strategy, each version either gets a new usecase, or, if possible, the driver transforms the old input (based on headers or whatever) and calls the same usecase. Ideally each versioned endpoint gets its own handler. If that's not possible and there needs to be logic in the driver, so be it: that's not desirable, but it's ok.
- Authorisation is likely an application concern, just another thing to coordinate. Depending on the context it can be a driver concern.
- Even mentioning S3 keys or whatever in type 2 code is a smell. No SQL, storage keys or vendor types in application.

**Schemas and entities**
- The language is built around very expressive schemas linked to the type system. You define a schema / type, which gives you the runtime schema to match, like Zod. Never hand-write a type that duplicates a schema.
- Domain rules which are strict invariants are tied to schemas, or are part of a mechanics library that enforces the invariants where they are needed (if not global).
- Never use partial entities or pass random fields around. Always transport and modify the aggregate as a whole.
- If the entire aggregate can't be created on create, there's a `newAggregate` object in the domain with the required fields, and a `newAggregate` → aggregate converter in the domain that handles the instantiation. If instantiation needs other dependencies, it happens in the usecase instead.
- Avoid pointless DTO definitions. Derived entities for cases like that are ok.
- Modify the schema dynamically (e.g. make all but the id optional for a patch), so you never have to update things again.

**Errors, observability and the actor**
- Errors live in the domain. They're types like any other, part of the consistent language. Infrastructure translates library errors into domain errors at the boundary, so no library error crosses an interface.
- Throw and catch is preferable. Make errors rich, to help figure out what went wrong, and throw them early, right after schema assertions, so there isn't a lot of undoing required.
- Errors carry no transport details like HTTP status codes. Drivers catch them and convert.
- Observability (logging/tracing) is a dependency. Its interface is defined in application, implemented in infrastructure and passed in like any other dependency. Never import a logger or tracer globally, and never `console.log`.
- The authorised actor & context for the request is a domain entity. That's what lets it be propagated as data from the drivers through the usecase and into the dependencies if necessary. Otherwise that plumbing would be prohibited. The driver parses it and passes it in whole. Never use loose ids, raw headers or ambient context (globals, `AsyncLocalStorage`).

**Events**
- Message (event) schemas live in domain.
- Publishing an event is a dependency: the interface is in application, and the implementation is in infrastructure.
- Consuming an event is a driver, just like an HTTP handler: parse the message with its schema, call the usecase, and decide nothing.

**Persistence**
- Entity isolation: coordinating between entities should be avoided at all costs, as a behavioural thing to keep complexity under control.
- Each data save method on the repo is the only place where transactions should live.
- Always validate the aggregate on save, inside the repository definition before serialisation, so you can never fuck it up.
- Optimistic concurrency: there must be a version number to validate against.
- Every operation is idempotent for retries. How that's modelled depends on the context.
- Use simple query shapes on the repository so even SQL doesn't leak.
- Never assume the calling context. A `get` returning nothing is totally valid. If the usecase expects something and gets nothing, that's a problem, and it throws. No separate `get` and `find`.

**Config**
- `buildAdaptors` takes whatever is needed to parse the dependencies (env vars or whatever) as args, and parses them with a schema.
- Another type 1 thing gets the env vars, and they get passed in. Then extra stuff can be added from various contexts if needed. The entrypoint is the coordinator in between, where the assumption lives.

**Streams**
- Embrace streams as a primitive like arrays. A lot of people are too scared of them, and so are LLMs as a result.
- For high-performance work (CSV exports or imports, big analysis, diffing large sets), use streams: e.g. a pg stream, deserialise one record at a time, and do it all in one transaction if you need writes.

**Imports**
- Directories: you can import children or globals, but not siblings.
- Files: you can import direct sibling files, but only import `index.ts` files from the child and global directories.
- Files don't import ancestors at all. At each level there can be a common directory, but most of the time these live under the module's globals (the structure is self similar).
- Strict import order for the globals: infra → app → domain. Infra may import app and domain, app may import domain, and domain imports nothing but itself.
- Strict import controls on modules, black-boxing modules to keep things strictly isolated, and one way to do things. Never change the permitted imports to make a check pass. That's an architectural decision: ask.

## Recipes

**Add a field to an entity.**
1. Add the field in the domain. The entity is used in the interface definition for the repository.
2. Jump to the test fixture builder for that field and set up a sensible random generator and instantiation.
3. This automatically extends the integration tests, which fail for the persistent implementation and usually pass for the in-memory implementation (both tested on the same suite). Use that to add the migration.
4. The field is optional at this stage, because it won't be backfilled. This is now done.

Fields are entirely propagated on CRUD endpoints etc., so you don't need to touch the API to add the field. They're included automatically in the e2e tests because of the shared fixture builder. **If you find yourself editing handlers, DTOs or mappers for a new field, stop: something isn't field agnostic.**

To make it required: do the backfill separately, then go in and update the definition to make it required.

**Add an entity.** As above, then add the application usecases for each operation (pretty thin coordination work) and the API handlers and routes.

**Add an external.** Define the interface in application. The external's domain is the language of the remote system, ideally generated. The implementation translates between the two, and the remote system's types never cross the interface. There should be no general external types hanging about: they live inside the external adaptors. Committing the entire remote API docs and generating types from them inside the adaptor's domain files is fine.

## Testing

- Tests live in a separate `/test` directory which mirrors the main one.
- Test mostly at the usecase level, against the in-memory implementations: drive real data through the real usecase and check the outcome and the resulting state.
- Test at the repository level with integration tests to make sure the implementations work. Persistent and in-memory implementations are tested on the same suite.
- Test lightly at the e2e level, to verify the plumbing, with `buildAdaptors` mocked to return test adaptors.
- One shared fixture builder, with a sensible random generator for every field, is used across the suites, so new fields are covered automatically.

## Before you finish

Run the formatter, linter, type checker and the affected tests. Then go through the diff:
- Does every method have the shape `(dependencies, data, options?)` with object params? Any dependencies or options in domain, `data` holding anything other than entire aggregates or entity ids, or behavioural flags in `options`?
- Any ifs in type 1 code? Decouple the assumption.
- Any function taking more than one kind of source, or optional values changing logic? Give the caller n appropriate methods.
- Any per-field conditional spreads, partial entities or random fields passed around?
- Any transaction outside a repo save method, any coordination between entities, any SQL or S3 keys in type 2 code?
- Any errors defined outside the domain, library errors crossing an interface, global loggers, or the actor passed as loose ids or ambient context?
- Any sibling or ancestor imports, or imports past an `index.ts`?
- Too many steps in a usecase? Does each one read semantically?

If the same mistake was corrected twice, suggest turning it into a lint rule (see the `unfuck` skill).
