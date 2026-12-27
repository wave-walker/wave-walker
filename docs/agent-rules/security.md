# Security

- Require authentication for every controller unless explicitly public. Wave Walker’s `ApplicationController` currently provides no authentication. Verify access controls before assuming a route is protected.
- Scope access to records through the current user or enforce authorization with a policy such as Pundit.
- Treat external API responses as untrusted input. Validate required fields before using them in imports and calculations.
- Use strong parameters for mass assignment. Never use `params.permit!`. Explicitly allow fields exposed in JSON responses. Validate redirect destinations.
- Keep CSRF protection enabled for browser-facing controllers. Filter passwords, tokens, secrets, and API keys from logs.
- Use parameterized queries or hash conditions for SQL. Pass command arguments separately from the executable and validate them when they come from external input.
- Keep Rails output escaping enabled for untrusted text, including asset pair names from external sources. Never bypass escaping with `raw`, `html_safe`, or `<%==` for untrusted data.
