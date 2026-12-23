# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Release tags do not use a `v` prefix (e.g. `1.0.0`).

## [0.4.0] - Unreleased

### Added

- Preset contract (`contracts/preset.schema.json`), valid/invalid examples, documentation (`docs/contracts.md`), and `-Preset <file>` support in `install.ps1` (#15).
- ADR 0001 documenting the decision for the C# CLI to wrap `install.ps1` (`docs/adr/0001-wrap-the-powershell-engine.md`).
- `CONTRIBUTING.md` with testing, linting, and release guidelines.
- Community files: Dependabot config for `github-actions`, pull request template, issue templates, and this changelog.
- Credits section in `readme.md` covering open-source dependencies and Gemini-generated logos.

### Changed

- Resized Fastfetch logo PNGs to reduce repository and download zip size.
- Added `export-ignore` rules in `.gitattributes` for `tests/`, `docs/`, `.github/`, and `shell-flow-theme.gif`.
- Updated `config/fastfetch/config.jsonc` `$schema` URL to the official Fastfetch JSON schema.
- Expanded CI triggers to include `release/*` branches and refactored tests (#16).
- Bumped version to `0.4.0` in `install.ps1`, `schema.json`, and `readme.md`.

### Fixed

- Removed UTF-8 BOM from `.gitignore` so the `.bak/` ignore pattern works properly.
- Aligned tag push command in `CONTRIBUTING.md` with the no-`v` tag convention.

## [0.3.0] - 2026-12-21

### Added

- Pester 6.3.0 unit test suite for Git, .NET, System, and Config modules (#5).
- Aggregate `test` job in GitHub Actions workflow.

### Changed

- Bumped version to `0.3.0` (#7).

## [0.2.0] - 2026-12-17

### Added

- MIT `LICENSE`.
- Initial end-to-end test script (`tests/Test-ShellFlow.ps1`) and CI workflow.

### Changed

- Refactored and localized installer scripts, updated file links, and improved terminal/Git install logic.
- Bumped version to `0.2.0`.

[0.4.0]: https://github.com/Remy-Rocks/shell-flow/compare/0.3.0...0.4.0
[0.3.0]: https://github.com/Remy-Rocks/shell-flow/compare/0.2.0...0.3.0
[0.2.0]: https://github.com/Remy-Rocks/shell-flow/releases/tag/0.2.0
