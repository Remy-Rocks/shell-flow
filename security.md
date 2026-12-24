# Security policy

## Supported versions

Only the latest release is supported. Please update with `shellup` or by installing again before reporting a problem.

## Reporting a vulnerability

Please **do not open a public issue**. Use GitHub's private reporting instead: open the **Security** tab of this repository and choose **Report a vulnerability**. If that option is not available, contact the maintainers through their GitHub profiles.

You will get an answer within a few days. Please include what you did, what you expected and what happened.

## What is in scope

Shell-Flow changes files on your computer and starts `winget`, so the following matter most:

- anything that makes the installer or a **preset** run something other than `winget install --id <package id>`;
- anything that overwrites files without making a backup first;
- secrets or personal data ending up in shared configuration or presets.

Presets are data, not code. The package id pattern in `contracts/preset.schema.json` is a security measure, so reports about ways around it are welcome.
