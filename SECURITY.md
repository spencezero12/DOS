# Security model

This development build is for a disposable game computer. Anyone with access to CraftOS, a disk, the world save or server administration can bypass the DOS login, change the program and read data. Other mods and programs on the same host are outside the security boundary. Do not use DOS for valuable credentials or private information.

## Trust decisions

- The online bootstrap verifies an ordered SHA-256 digest over filenames and individual SHA-256 hashes from one pinned commit. Review the installer, obtain it over HTTPS and compare its checksum against a trusted copy. Changing both the bootstrap and the advertised hash defeats this check. Offline bundles need independent verification before execution.
- No remote code runs as part of browsing. APT accepts only preconfigured catalogs. SHA-256 detects payload changes relative to a record. Package metadata and repositories are unsigned. A malicious source can replace both a file and its hash. Inspect untrusted code outside the game. There are no package maintainer scripts.
- Use dedicated local passwords. The implementation follows FIPS 180-4 and RFC 8018 PBKDF2-HMAC-SHA256 with a 32-byte output. A 32-character salt is derived from the computer ID, name, clock and a noncryptographic PRNG. The current work factor of 256 is for interpreter testing and is weak against offline guessing. There is no secure entropy guarantee. Published vectors and automated tests do not replace independent cryptographic review.
- The cooperative scheduler, logical permissions and SDK are convenience controls. Lua programs can exhaust memory or CPU. Rednet can be forged or replayed and remains off until explicitly opened. No SSH-like access is provided.
- HTTP runs from the game server. Its operator, local terminal events, logs or other code may expose sensitive material. Credentials for the optional Discord client are prompted interactively, never written intentionally to configuration or history and sent only to the fixed Discord HTTPS API. They remain temporarily in memory. Use a private channel, short-lived, narrowly scoped bot or webhook and revoke it immediately after a test. Never use a personal account token. Avoid sensitive URLs and commands. There is no telemetry.
- Journal recovery handles ordinary staged writes and interrupted package changes. An interrupted account update spans several files. Back up before administrative changes. The software cannot guarantee recovery after arbitrary disk corruption.

## Reporting

Use private vulnerability reporting on the repository if available. Otherwise open a minimal issue requesting a private contact route without exploit details, credentials, webhook URLs, private messages, world saves or personal information. Include version, device and affected component. Revoke any exposed credential through its provider first. Review [issue 3](https://github.com/spencezero12/DOS/issues/3) before a release decision.

## Development updates and desktop sessions

`dos-update` trusts the current develop installer metadata over HTTPS. The descriptor is parsed as text, and execution is limited to the verified system payload after a user prompt. An attacker controlling the repository could supply new digests. Pin a reviewed revision if following develop is inappropriate. Keep offline bundles and full backups protected. Backups include the password verifier database.

DDE applications share the desktop and clipboard. The graphical Discord client holds one bot token per connected window. Its HTTPS requests to the fixed API never follow redirects. Attachment and avatar requests do not receive the Authorization header. Posts require confirmation. Reaction choices are explicit writes. The active channel is polled in the background, including when minimized. Close or disconnect before leaving the computer, review the bot's channel permissions and revoke the test credential afterwards. Clearing references cannot guarantee memory erasure. Native modules are privileged, and ordinary SDK scripts still rely on cooperative scheduling.
