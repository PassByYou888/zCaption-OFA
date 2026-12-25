param(
  [string]$Pmmake = '',
  [switch]$Rebuild
)
# Build every Pascal demo of zCaption-OFA with Pascal Make (pmmake).
#   pmmake demos\pascal\pmmake.pms --build --mode=Release
# Outputs: demos\pascal\Binary\_NNNN_OFA_*.exe
# Runtime DLLs: run scripts\fetch_runtime.ps1 -Source "<LingoFuse binary dir>" once.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Pms = Join-Path $Root 'demos\pascal\pmmake.pms'
if (-not $Pmmake) {
  if ($env:PMMMAKE) { $Pmmake = $env:PMMMAKE }
  elseif (Get-Command pmmake -ErrorAction SilentlyContinue) { $Pmmake = (Get-Command pmmake).Source }
  else { throw 'pmmake not found: pass -Pmmake <pmmake.exe> or set PMMMAKE' }
}
if (-not (Test-Path -LiteralPath $Pms)) { throw "pmmake script not found: $Pms" }
$pmmakeArgs = @($Pms, '--build', '--mode=Release')
if ($Rebuild) { $pmmakeArgs += '--rebuild' }
& $Pmmake @pmmakeArgs
if ($LASTEXITCODE -ne 0) { throw "pmmake failed ($LASTEXITCODE)" }
$bin = Join-Path $Root 'demos\pascal\Binary'
$exes = @(Get-ChildItem -LiteralPath $bin -Filter '_*.exe' -ErrorAction SilentlyContinue | Sort-Object Name)
Write-Output ("Built {0} demo executables in demos\pascal\Binary:" -f $exes.Count)
foreach ($e in $exes) { Write-Output ("  {0} ({1:N0} bytes)" -f $e.Name, $e.Length) }
$runtime = @('LingoFuse64.dll', 'z_ipc_64.dll', 'mimalloc64.dll', 'mimalloc-redirect.dll')
$missing = @($runtime | Where-Object { -not (Test-Path -LiteralPath (Join-Path $bin $_)) })
if ($missing.Count -gt 0) { Write-Output ("NOTE: missing runtime DLLs in demos\pascal\Binary: {0} - run scripts\fetch_runtime.ps1" -f ($missing -join ', ')) }
