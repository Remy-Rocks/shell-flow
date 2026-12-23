## Summary

<!-- Describe what this PR changes and why. -->

## Type of change

- [ ] Bug fix
- [ ] New feature
- [ ] Refactor / cleanup
- [ ] Tests / CI
- [ ] Documentation / contract

## Checklist

- [ ] Targeted branch is `dev` (or `main` for a release).
- [ ] New behaviour has unit tests in `tests/*.Tests.ps1` (bug fixes include a failing-first test).
- [ ] If `contracts/preset.schema.json` changed, valid/invalid examples were added under `contracts/examples/`.
- [ ] Ran `Invoke-Pester ./tests -Output Detailed` with Pester 6.3.0 under `pwsh -NoProfile`.
- [ ] Ran `Invoke-ScriptAnalyzer -Path . -Recurse -Severity Error` with no errors.
- [ ] No personal data (names, e-mail addresses, keys, tokens) was added to presets or shared config.
- [ ] CI check `test` is green.

## Manual test (for installer / release PRs)

<!-- CI uses a fake winget and cannot judge fonts, prompts, shaders, or real installs.
     Note the result from a clean Windows account or VM when relevant. -->

- [ ] Tested `install.ps1` (or `setup.cmd`) on a clean Windows account / VM.
- [ ] Tested `-Preset` with a valid and an invalid example (if applicable).
