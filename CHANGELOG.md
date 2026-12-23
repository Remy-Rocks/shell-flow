# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [0.4.0] - Unreleased

### Added

- **Presets:** `install.ps1 -Preset <file>` applies a shareable JSON description of tools and optional components. The file is validated against `contracts/preset.schema.json` before anything is installed. See `docs/contracts.md`.
- Preset contract with three valid and seventeen invalid example files, which the tests pick up automatically.
- Decision record `docs/adr/0001-wrap-the-powershell-engine.md`.
- Pester unit tests for the presets, and extra end-to-end checks (`-Custom`, missing Windows Terminal, `setup.cmd`, `-Preset`).
- `CONTRIBUTING.md`, `SECURITY.md`, `THIRD_PARTY_NOTICES.md`, a pull request template, issue templates and Dependabot for GitHub Actions.
- Credits in the README.

### Changed

- CI runs lint, unit tests and the end-to-end test as separate jobs, with one `test` check that summarises them.
- Windows PowerShell 5.1 hands its arguments over to PowerShell 7 correctly, including a single switch and paths with spaces.
- The download used by the remote install no longer contains tests, docs, workflows & `shell-flow-theme.gif`, see `export-ignore` rules in `.gitattributes`
- The fastfetch logos were scaled down from about 4-5 MB to about 200 KB each, which makes the remote install download roughly twenty times smaller.

### Fixed

- `.gitignore` started with an invisible byte order mark, so its first pattern was ignored.
- The `$schema` URL in the fastfetch configuration pointed to the GitHub home page.

## [0.3.0] - 2026-12-21

### Added

- GitHub Actions workflow with lint and an end-to-end test on a Windows runner.
- Pester tests for the installer, profile and modules.

### Changed

- Refactored the install flow.

## [0.2.0] - 2026-12-17

### Added

- Installer with `-Full`, `-Minimal` and `-Custom` modes and backups of the files it replaces.
- `config.json` with a JSON schema.
- Windows Terminal, Git and fastfetch configuration, and the MIT license.

### Changed

- Modular PowerShell profile with git, .NET and system modules.
- Refactored and localized install script logic.

[0.4.0]: https://github.com/Remy-Rocks/shell-flow/compare/0.3.0...0.4.0
[0.3.0]: https://github.com/Remy-Rocks/shell-flow/compare/0.2.0...0.3.0
[0.2.0]: https://github.com/Remy-Rocks/shell-flow/releases/tag/0.2.0
