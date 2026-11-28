$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$EnvFile = Join-Path $RepoRoot "deploy.env"

if (-not (Test-Path $EnvFile)) {
    Write-Error "Missing 'deploy.env'. Copy 'deploy.env.example' to 'deploy.env' and set your MG_PREFIX and paths."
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
$PkgTargetDir = $Config["HA_PACKAGES_DIR"]
$DashTargetDir = $Config["HA_DASHBOARDS_DIR"]
$Lang = $Config["LANGUAGE"]
if ([string]::IsNullOrWhiteSpace($Lang)) {
    $Lang = "en"
} else {
    $Lang = $Lang.ToLower()
}

if ([string]::IsNullOrWhiteSpace($Prefix) -or $Prefix -eq "YOUR_MG_PREFIX") {
    Write-Error "Please set a valid MG_PREFIX in deploy.env."
}
if ([string]::IsNullOrWhiteSpace($PkgTargetDir)) {
    $PkgTargetDir = Join-Path $RepoRoot "build"
} elseif (-not [System.IO.Path]::IsPathRooted($PkgTargetDir)) {
    $PkgTargetDir = Join-Path $RepoRoot $PkgTargetDir
}

$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
if (-not (Test-Path $PkgTargetDir)) {
    New-Item -ItemType Directory -Path $PkgTargetDir | Out-Null
}

$PkgSrc = Join-Path $RepoRoot "packages\mg_smart_preheat.yaml"
$DashSrc = Join-Path $RepoRoot "dashboards\mg_smart_preheat_dashboard.yaml"

function Apply-Locale([string]$Text, [string]$Language) {
    if ($Language -eq "en") { return $Text }
    $LocaleFile = Join-Path $RepoRoot "locales\$Language.json"
    if (-not (Test-Path $LocaleFile)) {
        Write-Warning "Locale file '$LocaleFile' not found; falling back to 'en'."
        return $Text
    }
    $Translations = Get-Content -Raw -Encoding UTF8 $LocaleFile | ConvertFrom-Json
    foreach ($prop in $Translations.PSObject.Properties) {
        $Text = $Text.Replace($prop.Name, [string]$prop.Value)
    }
    return $Text
}

$PkgDest = Join-Path $PkgTargetDir "mg_smart_preheat.yaml"
$pkg = (Get-Content -Raw -Encoding UTF8 $PkgSrc) -replace "YOUR_MG_PREFIX", $Prefix
$pkg = Apply-Locale $pkg $Lang
[System.IO.File]::WriteAllText($PkgDest, $pkg, $Utf8NoBom)
Write-Host "Package deployed to: $PkgDest (language: $Lang)" -ForegroundColor Green

$dash = (Get-Content -Raw -Encoding UTF8 $DashSrc) -replace "YOUR_MG_PREFIX", $Prefix
$dash = Apply-Locale $dash $Lang
if (-not [string]::IsNullOrWhiteSpace($DashTargetDir)) {
    if (-not [System.IO.Path]::IsPathRooted($DashTargetDir)) {
        $DashTargetDir = Join-Path $RepoRoot $DashTargetDir
    }
    if (-not (Test-Path $DashTargetDir)) {
        New-Item -ItemType Directory -Path $DashTargetDir | Out-Null
    }
    $DashDest = Join-Path $DashTargetDir "mg_smart_preheat_dashboard.yaml"
    [System.IO.File]::WriteAllText($DashDest, $dash, $Utf8NoBom)
    Write-Host "Dashboard deployed to: $DashDest" -ForegroundColor Green
} else {
    $dash | Set-Clipboard
    Write-Host "Dashboard YAML copied to clipboard (prefix: $Prefix)." -ForegroundColor Cyan
}