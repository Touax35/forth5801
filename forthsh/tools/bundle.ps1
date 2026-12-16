# Concatenate the forthsh sources in load order into one file for the target.
# Usage: powershell -File tools\bundle.ps1 [-Out forthsh.fs]
param([string]$Out = "forthsh.fs")

$root = Split-Path -Parent $PSScriptRoot
$order = "constants", "catch", "blocks", "line26", "vp-core", "vp-show",
         "vp-edit", "vp-nav", "vp-keys", "shell", "capture"

$lines = foreach ($name in $order) {
    Get-Content (Join-Path $root "src\$name.fs")
}
Set-Content -Path (Join-Path $root $Out) -Value $lines -Encoding ascii
Write-Output "wrote $Out ($($lines.Count) lines)"
