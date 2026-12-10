# Creates (or replaces) the "Phone Tidy" scheduled task for the current user.
# It checks every 30 minutes; phone-tidy.ps1 decides whether there is work to do.
$ps1 = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'phone-tidy.ps1'

$action   = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$ps1`""
$trigger  = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 30)
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
            -ExecutionTimeLimit (New-TimeSpan -Minutes 20) -MultipleInstances IgnoreNew
$user     = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName 'Phone Tidy' -Action $action -Trigger $trigger -Settings $settings -Principal $user `
    -Description "Moves phone files to the memory card and clears junk when the phone is plugged in. Script: $ps1" -Force | Out-Null

Write-Host "Scheduled task 'Phone Tidy' installed. It checks every 30 minutes."
