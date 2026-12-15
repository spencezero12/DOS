# Contributing to DOS

Read [AGENTS.md](AGENTS.md), [DEVELOPMENT.md](DEVELOPMENT.md), [the SDK guide](docs/developer.md) and [SECURITY.md](SECURITY.md). Start a feature or fix branch at the current develop head. Keep changes focused and preserve the existing license. Commit in English using Conventional Commits.

Run python3 tools/check.py before opening a pull request to develop. New commands need argument validation, a registry entry, an example in tools/manual.lua and behaviour tests. Refresh docs/commands.md from the registry. Include install, failure and rollback tests when changing storage. Follow the two-commit pin procedure for changes to runtime sources. Report the exact interpreter, device and whether the host is simulated. Do not submit credentials, world saves or generated distributions.

Only the owner may approve stable integration and publication.
