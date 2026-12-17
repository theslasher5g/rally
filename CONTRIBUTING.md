# Contributing

- Code comments, identifiers and commit messages in English. UI strings go into `data/localization/strings.csv` (DE + EN), never hard-coded.
- GDScript: static typing wherever possible, `snake_case` files/functions, `PascalCase` classes. Verify with `gdparse`/`gdlint` (gdtoolkit).
- No gameplay values in code: put them in Resources (`data/`).
- Cross-system communication via `EventBus` signals. Add an autoload only if a service truly must be global.
- Reuse objects through `Pool` for particles, projectiles and decals.
- Every core-logic change needs a GUT test in `tests/unit/test_*.gd`.
- Assets: follow the manifest in `docs/ASSET_REQUESTS.md`; run `python3 tools/validate_assets.py`. Binary assets go through Git LFS.
- Branches: feature branch -> pull request to `main`; CI (parse, asset validation, tests) must be green.
