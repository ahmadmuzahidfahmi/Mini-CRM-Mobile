# One-time setup after cloning this repo.  Usage:  ./tool/setup.ps1
$ErrorActionPreference = "Stop"

Write-Host "==> flutter pub get" -ForegroundColor Cyan
flutter pub get

Write-Host "==> activating pre-commit hook (core.hooksPath)" -ForegroundColor Cyan
git config core.hooksPath tool/git-hooks

Write-Host "Done. 'flutter analyze' + 'flutter test' will now run on every commit." -ForegroundColor Green
