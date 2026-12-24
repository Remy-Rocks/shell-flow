## Summary

<!-- A short description. Link the issue if there is one: Closes #123 -->

## Why

## Type of change

- [ ] Bug fix
- [ ] New feature
- [ ] Refactor / cleanup
- [ ] Tests / CI
- [ ] Documentation / contract

## Checklist

- [ ] New behaviour has unit tests in `tests/*.Tests.ps1` (bug fixes include a failing-first test).
- [ ] If `contracts/preset.schema.json` changed, valid/invalid examples were added under `contracts/examples/`.
- [ ] README or docs updated where needed
- [ ] `CHANGELOG.md` updated under the unreleased version
- [ ] No personal data (names, e-mail addresses, keys, tokens) was added to presets or shared config.
- [ ] CI check `test` is green.

## How I tested

- [ ] Unit tests: `pwsh -NoProfile -Command "Import-Module Pester -RequiredVersion 6.3.0; Invoke-Pester ./tests"`
- [ ] New behaviour has a test (a bug fix starts with a failing test)
- [ ] Installer changes: tried on a clean Windows account or VM
