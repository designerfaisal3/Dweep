# Security policy

## Supported versions

Security fixes go into the latest release. Please update to the
[latest version](https://github.com/designerfaisal3/Dweep/releases/latest) before reporting.

## Reporting a vulnerability

Please do not open a public issue for security problems.

Report them privately through GitHub's
[private vulnerability reporting](https://github.com/designerfaisal3/Dweep/security/advisories/new)
for this repository. Include what you found, the steps to reproduce it, and your macOS
version and Dweep version.

You can expect a first reply within 7 days. If the report is confirmed, a fix will be
released as soon as possible and you will be credited in the release notes unless you
prefer not to be.

## What Dweep can access

Dweep is a menu bar app that runs with the permissions you grant it:

- **Location:** to calculate prayer times
- **Calendars:** to show your next event
- **Automation** of Spotify, Music and Google Chrome: to read and control what is playing

It also reads the clipboard to keep your clipboard history, which is stored only on your
Mac. Copies that password managers mark as concealed are skipped. Dweep has no server of
its own; its only network requests are listed under "Permissions and privacy" in the
[README](README.md).
