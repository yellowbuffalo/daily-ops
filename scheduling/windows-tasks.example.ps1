# Windows / Task Scheduler equivalent of scheduling/install-launchd.sh. Replace /c/path/to/daily-ops (Git Bash form
# of the repo path, no spaces), keep only the modules you enabled, then run in PowerShell. Times are local time.
# Remove a task: Unregister-ScheduledTask -TaskName 'daily-ops digest-daily'
# The dashboard itself: python dashboard/server.py (e.g. from a Startup shortcut).
$bash = 'C:\Program Files\Git\bin\bash.exe'
$repo = '/c/path/to/daily-ops'
function Add-Job($name, $job, $trigger) {
  $action = New-ScheduledTaskAction -Execute $bash -Argument "-lc 'bash $repo/jobs/$job'"
  $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable
  Register-ScheduledTask -TaskName "daily-ops $name" -Action $action -Trigger $trigger -Settings $settings
}
Add-Job 'error-triage'  'error-triage/run.sh'  (New-ScheduledTaskTrigger -Daily -At 10:40)
Add-Job 'digest-daily'  'digest/run.sh daily'  (New-ScheduledTaskTrigger -Daily -At 10:45)
Add-Job 'dependabot'    'dependabot/run.sh'    (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 10:50)
Add-Job 'digest-weekly' 'digest/run.sh weekly' (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 11:05)
