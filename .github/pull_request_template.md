## Why

<!-- The problem or the need: a bug, a request, something confusing… -->

## What changes

<!-- What a visitor will see, and what changes in the generator, the data or the CI. -->

## Verification

- [ ] `mix precommit` passes (coverage and `site.check` included)
- [ ] `docs/` rebuilt with `mix site.build` (with the PDFs when `data/`, the resume templates, the Gettext text or the fonts changed)
- [ ] Tests cover the change
- [ ] Page changes checked with `mix site.server` in all 9 themes, home, resume and privacy, in both languages
- [ ] Title in Conventional Commits (`feat:`, `fix:`, `docs:` …)
