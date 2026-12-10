# Phone tidy-up runner. Started every 30 minutes by the "Phone Tidy" scheduled task.
# Does nothing unless the phone is plugged in with USB debugging on, and runs at
# most once every 20 hours. Use -Force to run straight away.
param([switch]$Force)

$ErrorActionPreference = 'Continue'   # adb prints progress on stderr
$Here  = Split-Path -Parent $MyInvocation.MyCommand.Path
$Log   = Join-Path $Here 'tidy.log'
$Stamp = Join-Path $Here 'last-run.txt'

# Defaults; override any of them in config.ps1 (see config.example.ps1)
$Adb    = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$Serial = ''    # empty = use the only connected phone
$CardId = ''    # empty = detect the memory card on the phone
$Config = Join-Path $Here 'config.ps1'
if (Test-Path $Config) { . $Config }

function Write-Log($msg) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $msg" | Add-Content -Path $Log -Encoding utf8 }

if (-not (Test-Path $Adb)) {
    $found = Get-Command adb -ErrorAction SilentlyContinue
    if (-not $found) { exit 0 }
    $Adb = $found.Source
}

# Pick the phone: the configured serial, or the single connected device
if (-not $Serial) {
    $devices = & $Adb devices 2>$null | Select-String '^\S+\s+device$' | ForEach-Object { ($_ -split '\s+')[0] }
    if (@($devices).Count -ne 1) { exit 0 }   # none, or more than one: don't guess
    $Serial = @($devices)[0]
}
$state = (& $Adb -s $Serial get-state 2>$null) -join ''
if ($state -ne 'device') { exit 0 }

# Once a day is enough
if (-not $Force -and (Test-Path $Stamp)) {
    $last = Get-Date (Get-Content $Stamp -Raw).Trim()
    if ((Get-Date) - $last -lt (New-TimeSpan -Hours 20)) { exit 0 }
}

try {
    Write-Log '---- run started ----'
    & $Adb -s $Serial push (Join-Path $Here 'phone-tidy.sh') /data/local/tmp/phone-tidy.sh 2>&1 | Out-Null
    $out = & $Adb -s $Serial shell "sh /data/local/tmp/phone-tidy.sh $CardId; rm -f /data/local/tmp/phone-tidy.sh" 2>&1
    $out | ForEach-Object { Write-Log "  $_" }
    if (($out -join "`n") -notmatch 'NO_CARD') { (Get-Date -Format o) | Set-Content -Path $Stamp }
    Write-Log '---- run finished ----'
} catch {
    Write-Log "ERROR: $_"
}

# Keep the log small
if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 512KB) {
    Get-Content $Log -Tail 2000 | Set-Content $Log -Encoding utf8
}
