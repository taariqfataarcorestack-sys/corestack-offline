# Corestack Offline

Corestack Offline is a local-first, cross-platform LLM chat client built with
Flutter. It connects to hosted and local models and provides tools for working
with conversations, files, and workspaces.

## What it does

- Connects to hosted model providers and OpenAI-compatible APIs.
- Supports local model discovery and chat.
- Provides workspaces, tools, MCP integrations, and conversation memory.
- Stores app data locally and supports backups to compatible storage.
- Targets Android, iOS, macOS, Windows, and Linux.

Feature availability depends on the platform and configured provider.

## Run from source

Requirements: Flutter 3.50.3 or later, Dart 3.12.1 or later, and the native
toolchain required by your target platform.

```sh
flutter pub get
flutter run
```

## Development checks

```sh
dart format lib test integration_test tool
dart analyze --fatal-infos lib test integration_test tool
flutter test
```

## License and notices

The application is distributed under the GNU Affero General Public License
version 3; see [`LICENSE`](LICENSE). This repository includes adapted and
vendored open-source components. Keep their notices with redistributed copies;
see [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md), `dependencies/`, and
platform-specific `NOTICE` files.