# Database and migrations

- Generate migrations with `bin/rails generate migration` and make them reversible.
- Choose `text` for strings with substantially variable length. Add database-level `NOT NULL` constraints, defaults, and foreign keys where the data model requires them.
- Add indexes for common lookup and join patterns. Use unique indexes for uniqueness invariants that must hold under concurrent writes.
- Wrap multi-record writes that must succeed together in a transaction. Use bang methods such as `save!` so a failed write rolls back the transaction.
- Keep scopes to one line. Use a query object when a query needs more structure.
- Paginate unbounded collections. Preload associations used in loops to avoid N+1 queries. Avoid `.count` inside loops. Use grouped counts or a counter cache when repeated counts would query once per row.
