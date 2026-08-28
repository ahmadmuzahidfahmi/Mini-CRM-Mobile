# Local pre-flight: run the same checks as CI before pushing or before a
# long `flutter run`. Usage:  ./tool/check.ps1
$ErrorActionPreference = "Stop"

Write-Host "==> flutter pub get --enforce-lockfile" -ForegroundColor Cyan
flutter pub get --enforce-lockfile
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> flutter analyze" -ForegroundColor Cyan
flutter analyze
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "==> flutter test" -ForegroundColor Cyan
flutter test
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "All checks passed." -ForegroundColor Green
