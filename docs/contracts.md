# Contracts (v1)

Shell-Flow uses declarative JSON contracts (JSON Schema draft-07) so the CLI, future API, and web app agree on the same data shapes without embedding commands or personal data.

---

## Preset contract (v1)

A **preset** describes a developer environment as data. The schema is `contracts/preset.schema.json`; the examples in `contracts/examples/` are part of the contract and are tested by every consumer.

### Rules

1. **No personal data.** No name, e-mail address, signing key, token or path. Unknown properties are rejected, so such fields cannot sneak in.
2. **Data, not code.** Presets cannot contain commands, URLs or scripts.
3. **Only winget in 1.x.** Package ids must match `^[A-Za-z0-9][A-Za-z0-9_+\-]*(\.[A-Za-z0-9_+\-]+)+$`. The id never starts with `-` and contains no spaces, so it cannot carry arguments.
4. **Versioning.** Within `1.x` only optional, additive changes. Anything else is `2.0.0` and needs a migration plan. Consumers accept `^1\.\d+\.\d+$`.
5. **Examples are tests.** A new rule needs a valid or invalid example in the same pull request.

### Fields

| Field           | Required | Type                         | Notes                                  |
| :-------------- | :------- | :--------------------------- | :------------------------------------- |
| `schemaVersion` | yes      | string                       | `1.x.y`                                |
| `name`          | yes      | string                       | slug, 3-50 characters: `school-dotnet` |
| `tools`         | yes      | array (max 50)               | see below                              |
| `title`         | no       | string                       | up to 80 characters                    |
| `description`   | no       | string                       | up to 280 characters                   |
| `context`       | no       | `personal`, `work`, `school` |                                        |
| `features`      | no       | object                       | omitted features are off               |
| `$schema`       | no       | string                       | editor support only                    |

**`tools[]`:** `id` (required), `provider` (required, `winget`), `required` (optional boolean, default `true`, reserved: a failed install does not stop the run yet).

**`features`:** `enrichment` (fastfetch at startup and `bonfire`), `nerdFont`, `terminalSettings` (replaces Windows Terminal settings, after a backup), `gitConfig` (links the shared Git config; never sets a name or e-mail address).

### Checks that JSON Schema cannot do

- Tool ids must be unique, case-insensitively. The installer and the API check this.
- Whether a package id exists is not checked at validation time. Use `winget show --id <id>`.

### Example

```json
{
  "schemaVersion": "1.0.0",
  "name": "school-dotnet",
  "context": "school",
  "tools": [
    { "id": "Git.Git", "provider": "winget" },
    { "id": "Microsoft.DotNet.SDK.10", "provider": "winget" }
  ],
  "features": {
    "enrichment": false,
    "nerdFont": true,
    "terminalSettings": true,
    "gitConfig": true
  }
}
```

### How each consumer uses it

| Consumer              | Library                                                     | Notes                                                           |
| :-------------------- | :---------------------------------------------------------- | :-------------------------------------------------------------- |
| `install.ps1 -Preset` | `Test-Json -SchemaFile` (via `Read-ShellFlowValidatedJson`) | PowerShell 7.2 or later; validates before anything is installed |
| `shellflow-api`       | a draft-07 validator for .NET, e.g. JsonSchema.Net          | return errors as `{ path, message }`                            |
| `shellflow-web`       | ajv (draft-07)                                              | generate form state from the same schema                        |

---

## Template contract (v1)

A **template manifest** (`template.json`) describes how `newproj` turns a template repository into a clean project folder. The schema is `contracts/template.schema.json`; examples live in `contracts/template-examples/` (kept separate from `contracts/examples/` so preset tests only scan preset fixtures).

### Rules

1. **Data, not code.** No scripts, commands, or URLs (`additionalProperties: false` rejects fields such as `postCopyScript`, `setupScript`, `command`, `commands`, and `url`).
2. **Safe relative paths only.** `cleanup`, `exclude`, and `overlayDir` use forward slashes (`/`) and cannot be rooted or contain `.` / `..` segments.
3. **Closed placeholder set.** Token names match `^__[A-Z][A-Z0-9_]{1,48}__$` and can only map to `projectName`, `projectSlug`, `projectNamespace`, or `year`.
4. **Versioning.** Within `1.x` only optional, additive changes. Consumers accept `^1\.\d+\.\d+$`.
5. **Examples are tests.** Place valid and invalid fixtures in `contracts/template-examples/valid/` and `contracts/template-examples/invalid/`.

### Fields

| Field            | Required | Type                       | Notes                                                     |
| :--------------- | :------- | :------------------------- | :-------------------------------------------------------- |
| `schemaVersion`  | yes      | string                     | `1.x.y`                                                   |
| `name`           | yes      | string                     | slug, 3-50 characters (`^[a-z0-9][a-z0-9-]{2,49}$`)       |
| `title`          | no       | string                     | up to 80 characters                                       |
| `description`    | no       | string                     | up to 280 characters                                      |
| `defaultVariant` | no       | string                     | variant slug (`^[a-z0-9](?:[a-z0-9-]{0,38}[a-z0-9])?$`)   |
| `preset`         | no       | string                     | preset slug; printed as a recommendation only             |
| `cleanup`        | no       | string[] (max 100, unique) | template-only relative paths removed from output          |
| `exclude`        | no       | string[] (max 50, unique)  | relative globs (`*`, `**`, `?`) excluded from output      |
| `placeholders`   | no       | object (max 20)            | token-to-value mapping for filenames and UTF-8 text files |
| `variants`       | no       | object (1-20 entries)      | named overlay/config profiles (see below)                 |
| `$schema`        | no       | string                     | editor support only (max 200 characters)                  |

**`variants.<slug>`:** all optional — `description` (max 280 chars), `overlayDir` (relative path overlaid onto output), `exclude` (max 50 unique globs), `cleanup` (max 50 unique paths), `preset` (overrides root `preset`), `placeholders` (merged with/overrides root `placeholders`).

### Checks that JSON Schema cannot do

- Variant names must be unique, case-insensitively (`Read-ShellFlowTemplate`).
- `defaultVariant` must match a defined key in `variants` (and requires `variants` to be present).
- Path/glob strings cannot contain `\r` or `\n` (prevents .NET regex `$` trailing-newline bypass).
- `overlayDir` must exist inside the template root; symlinks and junctions anywhere in the source or overlay are refused.
- Destination collisions after placeholder expansion are rejected before writing any files.

### Example

```json
{
  "schemaVersion": "1.0.0",
  "name": "dotnet-service",
  "description": "Shared .NET template with API, worker, and minimal variants",
  "defaultVariant": "api",
  "cleanup": ["template.json", "docs/template-guide.md"],
  "placeholders": {
    "__PROJECT_NAME__": "projectName",
    "__PROJECT_NAMESPACE__": "projectNamespace",
    "__PROJECT_SLUG__": "projectSlug"
  },
  "variants": {
    "api": {
      "description": "ASP.NET Core Minimal API with xUnit tests",
      "overlayDir": "variants/api",
      "exclude": ["variants/**"],
      "preset": "school-dotnet"
    },
    "minimal": {
      "description": "Solution with Core and Tests only",
      "exclude": ["variants/**", "docker-compose.yml"]
    }
  }
}
```

### How each consumer uses it

| Consumer                          | Library                                                     | Notes                                                                   |
| :-------------------------------- | :---------------------------------------------------------- | :---------------------------------------------------------------------- |
| `newproj` (`templates.ps1`)       | `Test-Json -SchemaFile` (via `Read-ShellFlowValidatedJson`) | PowerShell 7.2 or later; validates before creating the target directory |
| `shellflow-api` / `shellflow-web` | draft-07 validator (JsonSchema.Net / ajv)                   | reuse `contracts/template.schema.json` directly                         |

---

## Deployment manifest (`manifest.json`)

The root `manifest.json` is the single source of truth for the Shell-Flow version and the files deployed by `install.ps1` and `shellup` (validated by `Read-ShellFlowManifest` in `pwsh/lib/common.ps1`).

| Field           | Required | Type          | Notes                                                                                        |
| :-------------- | :------- | :------------ | :------------------------------------------------------------------------------------------- |
| `schemaVersion` | yes      | string        | `1.x.y`                                                                                      |
| `version`       | yes      | string        | SemVer (`^\d+\.\d+\.\d+$`), kept in sync with `schema.json`, `README.md`, and `CHANGELOG.md` |
| `files`         | yes      | array (min 1) | entries with `{ src, dest, backup? }`                                                        |

- `src`: safe forward-slash relative path inside the repository (no traversal or newlines).
- `dest`: `profile`, or `<root>:<relativePath>` where `<root>` is one of `configDir`, `modules`, `poshthemes`, or `fastfetch`. Duplicate destinations are rejected.
- `backup`: optional boolean; creates a timestamped `.bak-yyyyMMdd-HHmmss` copy before overwriting.

---

## Open questions for the Tuesday review

- Should `shader` become a feature once Terminal settings are templated, or stay part of `terminalSettings`?
- What should `required: false` do when an install fails: continue silently, or warn?
- Are `author` and `tags` needed in 1.0, or additive in 1.1?
- Is `context` a closed list, or free text?
