# Vérifications par plateforme (à lancer sur chaque OS dans la matrice CI).
# Usage : pwsh e2e/platform_checks.ps1
#   (ou ./e2e/platform_checks.ps1)

$ErrorActionPreference = 'Stop'
$flutter = if (Test-Path 'C:\Users\evolu\flutter\bin\flutter.bat') {
  'C:\Users\evolu\flutter\bin\flutter.bat'
} else {
  'flutter'
}

Write-Host "OS: $([System.Runtime.InteropServices.RuntimeInformation]::OSDescription)"
Write-Host "== flutter analyze =="
& $flutter analyze
if ($LASTEXITCODE -ne 0) { Write-Host 'analyze: issues (voir ci-dessus)' }

Write-Host "== flutter test =="
& $flutter test
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "== cargo test -p aura-core =="
Push-Location core
try {
  cargo test -p aura-core
  if ($LASTEXITCODE -ne 0) { exit 1 }
} finally {
  Pop-Location
}

Write-Host 'Platform checks OK'