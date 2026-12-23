# ADR 0001: The C# CLI wraps the PowerShell engine

- **Status:** Proposed
- **Date:** 2026-12-22
- **Deciders:** Jens (lead), Frontend A, Frontend B

## Context

Shell-Flow installs and configures a Windows terminal environment with `install.ps1`, a PowerShell profile and three modules. It has backups, idempotent runs and an automated test suite (Pester unit tests plus an end-to-end run on a clean Windows runner).

The next step adds a cloud side: shareable presets, a web builder and a `shellflow` command-line tool that downloads a preset and applies it. The open question was whether the C# CLI should **replace** the PowerShell installer or **wrap** it.

## Decision

The CLI wraps the engine. `install.ps1` remains the only code that changes a machine, and it gains one new entry point: `-Preset <file>`.

The CLI is responsible for everything around that call:

1. sign in (device flow), download a preset, validate it against `contracts/preset.schema.json`;
2. show the user what will be installed and ask for confirmation;
3. start `install.ps1 -Preset <file>`;
4. diagnose problems (`doctor`) and compare local state with a preset.

A preset is data, not code. The engine accepts only `winget` packages whose id matches a strict pattern, and passes the id to `winget install --id` as a single argument.

## Consequences

**Good**

- One installation path. `irm | iex`, `setup.cmd`, `-Full/-Minimal/-Custom` and `shellflow apply` all end in the same, tested code.
- No rewrite of behaviour that already works and is covered by tests.
- The contract (schema plus examples) is the only thing the web, API and CLI must agree on.
- The engine can still be ported to C# later without changing presets.

**Bad / to watch**

- The CLI depends on PowerShell 7. That is already a requirement of the product.
- Progress output has to be parsed from a child process, or the engine needs a machine-readable output mode (`-Json`). Planned for week 3.
- Features that need templating (shader choice) cannot be expressed yet, because `settings.json` is copied as a whole. The preset contract leaves them out of 1.x on purpose.

## Alternatives considered

1. **Rewrite the installer in C#.** Cleaner long term, but weeks of work and a regression risk for no user-visible gain in a one-month project.
2. **Two installers, one per path.** Rejected: the paths drift apart, and every bug is fixed twice.
3. **Make the CLI generate a PowerShell script from the preset.** Rejected: generating code from untrusted data is the riskiest option.

## Follow-ups

- Confirmation prompt and optional allow-list of package ids in the CLI.
- Machine-readable progress output from `install.ps1`.
- Shader selection once settings are templated.
