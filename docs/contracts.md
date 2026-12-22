# Preset contract (v1)

A **preset** describes a developer environment as data. It is the only thing the CLI, the API and the web app have to agree on. The schema is `contracts/preset.schema.json` (JSON Schema draft-07); the examples in `contracts/examples/` are part of the contract and are tested by every consumer.

## Rules

1. **No personal data.** No name, e-mail address, signing key, token or path. Unknown properties are rejected, so such fields cannot sneak in.
2. **Data, not code.** Presets cannot contain commands, URLs or scripts.
3. **Only winget in 1.x.** Package ids must match `^[A-Za-z0-9][A-Za-z0-9_+\-]*(\.[A-Za-z0-9_+\-]+)+$`. The id never starts with `-` and contains no spaces, so it cannot carry arguments.
4. **Versioning.** Within `1.x` only optional, additive changes. Anything else is `2.0.0` and needs a migration plan. Consumers accept `^1\.\d+\.\d+$`.
5. **Examples are tests.** A new rule needs a valid or invalid example in the same pull request.

## Fields

| Field | Required | Type | Notes |
| :-- | :-- | :-- | :-- |
| `schemaVersion` | yes | string | `1.x.y` |
| `name` | yes | string | slug, 3-50 characters: `school-dotnet` |
| `tools` | yes | array (max 50) | see below |
| `title` | no | string | up to 80 characters |
| `description` | no | string | up to 280 characters |
| `context` | no | `personal`, `work`, `school` | |
| `features` | no | object | omitted features are off |
| `$schema` | no | string | editor support only |

**`tools[]`:** `id` (required), `provider` (required, `winget`), `required` (optional boolean, default `true`, reserved: a failed install does not stop the run yet).

**`features`:** `enrichment` (fastfetch at startup and `bonfire`), `nerdFont`, `terminalSettings` (replaces Windows Terminal settings, after a backup), `gitConfig` (links the shared Git config; never sets a name or e-mail address).

## Checks that JSON Schema cannot do

- Tool ids must be unique, case-insensitively. The installer and the API check this.
- Whether a package id exists is not checked at validation time. Use `winget show --id <id>`.

## Example

```json
{
  "schemaVersion": "1.0.0",
  "name": "school-dotnet",
  "context": "school",
  "tools": [
    { "id": "Git.Git", "provider": "winget" },
    { "id": "Microsoft.DotNet.SDK.10", "provider": "winget" }
  ],
  "features": { "enrichment": false, "nerdFont": true, "terminalSettings": true, "gitConfig": true }
}
```

## How each consumer uses it

| Consumer | Library | Notes |
| :-- | :-- | :-- |
| `install.ps1 -Preset` | `Test-Json -SchemaFile` | PowerShell 7.2 or later; validates before anything is installed |
| `shellflow-api` | a draft-07 validator for .NET, e.g. JsonSchema.Net | return errors as `{ path, message }` |
| `shellflow-web` | ajv (draft-07) | generate form state from the same schema |

## Open questions for the Tuesday review

- Should `shader` become a feature once Terminal settings are templated, or stay part of `terminalSettings`?
- What should `required: false` do when an install fails: continue silently, or warn?
- Are `author` and `tags` needed in 1.0, or additive in 1.1?
- Is `context` a closed list, or free text?
