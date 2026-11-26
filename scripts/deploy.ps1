$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$EnvFile = Join-Path $RepoRoot "deploy.env"

if (-not (Test-Path $EnvFile)) {
    Write-Error "Missing 'deploy.env'. Copy 'deploy.env.example' to 'deploy.env' and set your MG_PREFIX and HA_PACKAGES_DIR."
}

$Config = @{}
Get-Content $EnvFile | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
        $key, $val = $line -split "=", 2
        $Config[$key.Trim()] = $val.Trim().Trim('"').Trim("'")
    }
}

$Prefix = $Config["MG_PREFIX"]
$TargetDir = $Config["HA_PACKAGES_DIR"]

if ([string]::IsNullOrWhiteSpace($Prefix) -or $Prefix -eq "YOUR_MG_PREFIX") {
    Write-Error "Please set a valid MG_PREFIX in deploy.env."
}
if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    $TargetDir = Join-Path $RepoRoot "build"
} elseif (-not [System.IO.Path]::IsPathRooted($TargetDir)) {
    $TargetDir = Join-Path $RepoRoot $TargetDir
}

$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
if (-not (Test-Path $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir | Out-Null
}

$PkgSrc = Join-Path $RepoRoot "packages\mg_smart_preheat.yaml"
$DashSrc = Join-Path $RepoRoot "dashboards\mg_smart_preheat_dashboard.yaml"
$PkgDest = Join-Path $TargetDir "mg_smart_preheat.yaml"

$pkg = (Get-Content -Raw -Encoding UTF8 $PkgSrc) -replace "YOUR_MG_PREFIX", $Prefix
[System.IO.File]::WriteAllText($PkgDest, $pkg, $Utf8NoBom)

$dash = (Get-Content -Raw -Encoding UTF8 $DashSrc) -replace "YOUR_MG_PREFIX", $Prefix
$dash | Set-Clipboard

Write-Host "Package deployed to: $PkgDest" -ForegroundColor Green
Write-Host "Dashboard YAML copied to clipboard (prefix: $Prefix)." -ForegroundColor Cyan