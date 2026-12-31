# Contributing to LifeOS

Thanks for your interest in contributing!

## Guidelines

1. **Offline-first first:** Do not introduce cloud dependencies, telemetry, or external streaming requirements.
2. **Preserve data integrity:** Database migrations must preserve existing user rows and SQLite triggers.
3. **Keep licensing honest:** Only commit audio/image assets with explicitly verified open redistribution licenses (e.g., CC0 1.0 / MIT). Document every asset in `docs/AUDIO_LICENSES.md`.
4. **Stay lightweight:** Avoid unnecessary heavy dependencies.
5. **Run checks before opening a PR:**

```bash
flutter analyze
flutter test --concurrency=1
```
