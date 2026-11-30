<#
The ML pipeline (code, model bundles, test_pics) lives in FullBackendd\cropguard.
This forwards to FullBackendd\cropguard\ml.ps1 so the VS Code tasks keep working.
FullBackendd is found via $env:FULLBACKEND_DIR or the sibling folder ..\FullBackendd.
  powershell -ExecutionPolicy Bypass -File scripts\ml.ps1 -Stage <stage> [-Model ...] [-Version ...] [-Bundle ...]
#>
param(
  [Parameter(Mandatory = $true)][string]$Stage,
  [string]$Model = "mobilenetv3",
  [string]$Version = "1.0.0",
  [string]$Bundle = ""
)
$ErrorActionPreference = "Stop"
$Root = Resolve-Path (Join-Path $PSScriptRoot "..")
$Api = if ($env:FULLBACKEND_DIR) { $env:FULLBACKEND_DIR } else { Join-Path $Root "..\FullBackendd" }
$Target = Join-Path $Api "cropguard\ml.ps1"
if (-not (Test-Path $Target)) { throw "ML runner not found at $Target. Set `$env:FULLBACKEND_DIR." }
$env:CROPGUARD_WEB_DIR = "$Root"
& powershell -NoProfile -ExecutionPolicy Bypass -File $Target -Stage $Stage -Model $Model -Version $Version -Bundle $Bundle
exit $LASTEXITCODE
