# Controllers

- Keep actions short and limited to HTTP. Receive the request, delegate to the domain model, and return a response.
- Use at most one instance variable per action. Move business rules, calculations, email delivery, and multi-record operations into domain objects.
- Prefer RESTful routes. Consider whether a custom action represents a resource with its own lifecycle. For example, `AssetPairImportsController` uses `create` and `destroy` to start and disable imports.
- Return HTTP 422 when re-rendering an invalid form for Turbo. Use `status: :unprocessable_content`.
