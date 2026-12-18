# Contributing to Dweep

Thanks for helping. Dweep aims to stay small, native and private.

## Getting started

```bash
git clone https://github.com/designerfaisal3/Dweep.git
cd Dweep
./scripts/install.sh
```

The app builds with Swift Package Manager and needs macOS 14 or later.

## Guidelines

- Keep it native: Swift, SwiftUI and AppKit only, no web views.
- Keep it private: no accounts, analytics or servers. User data stays on the Mac.
- Ask only for the permissions a feature needs, and explain them in `Resources/Info.plist`.
- Match Apple's look: SF Rounded type, continuous corners, spring animations.
- Avoid SwiftUI's `@State` and other macro-based property wrappers, so the app still
  builds with the Command Line Tools alone (no full Xcode needed).

## Pull requests

1. Open an issue first for anything larger than a small fix.
2. Keep each pull request to one change, and describe how you tested it.
3. Add a line to `CHANGELOG.md` under a new “Unreleased” heading.

By contributing you agree that your work is released under the MIT License.
