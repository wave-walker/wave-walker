# Agent Guidelines

The role of this file is to describe common mistakes and confusion
points that agents might encounter as they work in this project.
If you ever encounter something in the project that surprises you,
please alert the developer working with you and indicate that this
is the AgentMD file to help prevent future agents from having the 
same issue.

## Notes for Agents

- Wave Walker runs on one server with SQLite and one Solid Queue worker
  process. Its threads share an in-memory rate limiter per Kraken pair.
  Kraken limits public Trades requests by IP address and pair, so revisit
  rate limiting before adding worker processes behind the same IP.

- Keep changes minimal and scoped to the task
- If tests are requested, run the smallest relevant scope
- Use `bin/rails` scripts (not `bundle exec rails`) when possible

## Coding conventions

These rules adapt [thoughtbot’s Rails AI rules](https://github.com/thoughtbot/guides/tree/main/rails/ai-rules) for Wave Walker. Use Minitest and fixtures here. The data processing rules are specific to this project.

Write tests first for behavior changes. Follow the domain rules even when nearby legacy code uses service objects.

Before writing or reviewing code, always read these rules:

- [Code comments](docs/agent-rules/comments.md)
- [Security](docs/agent-rules/security.md)

Read and apply every additional rule set relevant to the change:

- [Models and domain objects](docs/agent-rules/models.md)
- [Controllers](docs/agent-rules/controllers.md)
- [Views](docs/agent-rules/views.md)
- [Database and migrations](docs/agent-rules/database.md)
- [Data processing](docs/agent-rules/data-processing.md)
- [Testing](docs/agent-rules/testing.md)
