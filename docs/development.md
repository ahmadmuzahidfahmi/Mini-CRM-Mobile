# Development

## One-time setup after cloning

```powershell
flutter pub get
git config core.hooksPath tool/git-hooks   # activate the pre-commit hook
```

`core.hooksPath` is local git config, so every clone has to set it once.
`tool/setup.ps1` does both lines for you.

## Before you push (or before a long `flutter run`)

```powershell
./tool/check.ps1
```

Runs, in order: `flutter pub get --enforce-lockfile`, `flutter analyze`,
`flutter test`. This is the same set CI runs.

(No `dart format` gate — the existing codebase isn't `dart format`-clean.
Run `dart format .` and commit it separately if you want to adopt it.)

## Guardrails in this repo

These exist so a breaking change fails fast in seconds, not during a
2-minute Gradle build:

| Guard | Where | What it catches |
|-------|-------|-----------------|
| `tool/git-hooks/pre-commit` (activate once with `git config core.hooksPath tool/git-hooks`) | local | `flutter analyze` / `flutter test` failures, and `pubspec.yaml` changed without `pubspec.lock` |
| `.github/workflows/flutter-ci.yml` | CI | analyze, test, **and a real `flutter build apk --debug`** |
| `flutter pub get --enforce-lockfile` | CI + `tool/check.ps1` | `pubspec.lock` missing or out of sync with `pubspec.yaml` |
| `pubspec.lock` committed | repo | dependency versions can't drift between machines / `pub get` runs |

The hook needs `git config core.hooksPath tool/git-hooks` once per clone
(see setup above). Bypass one commit with `git commit --no-verify`; skip
just the tests with `PRECOMMIT_SKIP_TESTS=1 git commit ...`.

## Upgrading dependencies

Do it deliberately, one major version at a time:

```powershell
flutter pub outdated            # see what's behind
# read the package CHANGELOG for the target major version
flutter pub upgrade --major-versions <package>
./tool/check.ps1               # must pass
git add pubspec.yaml pubspec.lock
```

`file_picker` 11 -> 12 is the cautionary tale: it removed `FilePickerResult`
and made `PlatformFile.size` the async `length()`. `flutter analyze` flags
that in under a second; `flutter run` took two minutes to say the same thing.
