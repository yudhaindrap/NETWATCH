# Contributing to NetWatch

Thanks for considering a contribution. NetWatch is being built as an open-source network-quality monitoring platform.

## Before starting
- Read `docs/00-project-charter.md`, `docs/01-prd.md` and `docs/02-srs.md`.
- Check existing Issues/Discussions before opening a duplicate.
- For changes to metrics, security boundaries, API or data model, discuss the design first.

## Development standards
- TypeScript strict mode for frontend/backend.
- Python type hints for agent interfaces.
- Add tests for formulas, status transitions, validation and authorization changes.
- Every network operation needs an explicit timeout.
- Never interpolate a user-controlled target into a shell command.
- Never log secrets or authorization headers.
- Update relevant docs, API contract and migration notes.

## Branches and commits
Use `feat/`, `fix/`, `docs/` and `chore/` branches. Use Conventional Commit messages, for example:
- `feat(agent): add DNS collector`
- `fix(api): validate monitor ownership`
- `test(metrics): cover packet loss edge cases`

## Pull requests
Include the problem, scope, related requirement/issue ID, test evidence, migration/API compatibility impact, security/privacy impact, and documentation changes. UI changes should include screenshots.

## Responsible testing
Only test monitoring probes against networks you own or are explicitly authorized to assess. Do not submit secrets, private network diagrams or personal data in public Issues.
