# Wave Walker agent guidelines

## Development

- Wave Walker is pre-production and will start with a fresh database.
  For now, ignore existing data when planning changes. Skip data migrations
  and backfills. Follow the database rules for schema changes.
- Start the app with `bin/dev`. Development Puma starts Solid Queue automatically.
  Do not run `bin/jobs` alongside it.

## Workflow

- Keep changes scoped to the task. Prefer `bin/rails` for Rails commands.
- Write a failing Minitest first for behavior changes. Use fixtures for
  persisted examples and run the smallest relevant test scope.
- Follow the domain rules even when nearby legacy code uses service objects.
- Flag unexpected project behavior and suggest an update to `AGENTS.md`.

## Coding rules

Always read both before writing or reviewing code.

- [Code comments](docs/agent-rules/comments.md)
- [Security](docs/agent-rules/security.md)

Read and apply the additional rules relevant to the change.

- [Models and domain objects](docs/agent-rules/models.md)
- [Controllers](docs/agent-rules/controllers.md)
- [Views](docs/agent-rules/views.md)
- [Database and migrations](docs/agent-rules/database.md)
- [Data processing](docs/agent-rules/data-processing.md)
- [Testing](docs/agent-rules/testing.md)
