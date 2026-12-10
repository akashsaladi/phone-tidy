# Removes the "Phone Tidy" scheduled task. The scripts and log stay where they are.
Unregister-ScheduledTask -TaskName 'Phone Tidy' -Confirm:$false -ErrorAction SilentlyContinue
Write-Host "Scheduled task 'Phone Tidy' removed."
