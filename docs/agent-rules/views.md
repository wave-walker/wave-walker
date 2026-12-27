# Views

- Use semantic HTML, including landmarks, headings, links, buttons, and labeled form controls. Rely on Pico CSS for native elements and use custom CSS for needs such as chart sizing.
- The application stylesheet imports the Pico CSS 2 lime theme. Use the existing Stimulus setup for interactions such as loading older chart data.
- Render prepared data in templates. Keep queries, calculations, and complex conditionals out of views.
- Extract repeated markup into partials. Pass data through explicit locals instead of reading instance variables in partials. Keep helpers focused on simple formatting such as dates and currencies.
- Keep Stimulus controllers small and focused on browser interactions. Return HTTP 422 for invalid forms rendered through Turbo.
