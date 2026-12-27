# Models and domain objects

- Keep all domain classes in `app/models/`, grouped by namespace. Do not introduce service objects or add domain code under `app/services/`.
- Name classes after domain nouns. Do not use `Service`, `Manager`, or `Handler` suffixes.
- Replace generic `.call` and `.perform` entry points on domain objects with verbs such as `AssetPair#import` and `AssetPair#disable_import`.
- Use `ActiveModel::Model` when a plain Ruby object needs Rails validations or form integration.
- Reserve callbacks for data integrity work such as normalizing fields or setting defaults. Never trigger email, payments, or external API calls from callbacks.
- Prefer composition over inheritance. Extract focused domain objects when a model owns several concepts. Watch for objects that mostly use another object’s data, long parameter lists, conditionals on type, and mixins that hide dependencies.
