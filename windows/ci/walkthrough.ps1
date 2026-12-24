# The GitHub build's walk through Clearance on a real Windows machine, after installing it with the same
# install line he uses (fed from this build). It saves pictures and notes for the fresh-eyes check:
#   1. the app's own walk: scan a sample folder, find duplicates, every tab, the Recycle Bin question
#      (answered "Keep"), the PDF and CSV export;
#   2. an update: a "newer" version appears and the launcher moves to it by itself;
#   3. a person's walk: open it from the Start menu shortcut and press its buttons through Windows'
#      own automation, with a screenshot of the whole screen after each press.
param([Parameter(Mandatory)] [string] $Sample, [Parameter(Mandatory)] [string] $Out)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$App = Join-Path $HOME "Developer\clearance"
$log = Join-Path $Out "walkthrough-log.txt"
function Say($words) { Write-Host $words; Add-Content -Path $log -Value $words }
function Fail($words) { Say "FAILED: $words"; $script:failed = $true }
$failed = $false

function Screen($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}

# 1. The app's own walk, run from the installed copy.
$id = (Get-Content (Join-Path $App "current.txt")).Trim()
$exe = Join-Path $App "versions\$id\Clearance.exe"
if (-not (Test-Path $exe)) { throw "the install didn't leave Clearance.exe in versions\$id" }
Say "installed version: $id"
$pick = Join-Path $Sample "Downloads\Installers\Resolve.exe"
$run = Start-Process -FilePath $exe -PassThru -ArgumentList @("--scan-root", "`"$Sample`"", "--pick", "`"$pick`"",
  "--shots-to", "`"$Out\app`"", "--export-report-to", "`"$Out\export`"", "--exit-after")
if (-not $run.WaitForExit(900000)) { $run.Kill(); Fail "the app's own walk didn't finish in 15 minutes" }
foreach ($want in @("1-map", "2-map-picked", "3-recycle-question", "5-duplicates", "6-growing", "7-report")) {
  if (-not (Test-Path "$Out\app\$want.png")) { Fail "no picture of $want" }
}
foreach ($want in @("report.pdf", "report.csv")) { if (-not (Test-Path "$Out\export\$want")) { Fail "no exported $want" } }
if (-not (Test-Path $pick)) { Fail "the picked file is gone after answering Keep" }
if (Test-Path "$Out\app\what-the-app-showed.txt") { Get-Content "$Out\app\what-the-app-showed.txt" | ForEach-Object { Say "  app: $_" } }

# 2. An update: a newer version shows up and the launcher moves to it on its own.
$feed2 = Join-Path $env:RUNNER_TEMP "feed2"
New-Item -ItemType Directory -Force -Path $feed2 | Out-Null
Copy-Item "$env:CLEARANCE_FEED\*" $feed2
Set-Content -Path "$feed2\version.txt" -Value "update$id" -NoNewline -Encoding ascii
$env:CLEARANCE_FEED = $feed2
$launch = Start-Process -FilePath (Join-Path $App "Clearance.Start.exe") -ArgumentList "--background" -PassThru
$launch.WaitForExit(120000) | Out-Null
Start-Sleep -Seconds 3
$now = (Get-Content (Join-Path $App "current.txt")).Trim()
if ($now -ne "update$id") { Fail "the launcher didn't move to the newer version (current is $now)" } else { Say "update: moved to update$id by itself" }
$kept = (Get-ChildItem (Join-Path $App "versions") -Directory).Name -join ", "
Say "versions kept: $kept"
Get-Content (Join-Path $env:LOCALAPPDATA "Clearance\update.log") -ErrorAction SilentlyContinue | ForEach-Object { Say "  update.log: $_" }
Get-Process -Name "Clearance" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2

# 3. A person's walk, from the Start menu shortcut.
$shortcut = Join-Path ([Environment]::GetFolderPath("Programs")) "Clearance.lnk"
if (-not (Test-Path $shortcut)) { Fail "no Start menu shortcut" }
Start-Process -FilePath $shortcut
$auto = [System.Windows.Automation.AutomationElement]
$name = [System.Windows.Automation.AutomationElement]::NameProperty
$window = $null
foreach ($try in 1..60) {
  Start-Sleep -Seconds 1
  $window = $auto::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Children,
    (New-Object System.Windows.Automation.PropertyCondition($name, "Clearance")))
  if ($window) { break }
}
if (-not $window) { Fail "the window didn't open from the shortcut"; Screen "person-0-no-window" }
else {
  Start-Sleep -Seconds 4
  Screen "person-1-opened"
  function Press($label, $shot) {
    $el = $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants, (New-Object System.Windows.Automation.PropertyCondition($name, $label)))
    if (-not $el) { Fail "no button named '$label'"; return }
    try { $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
    catch { Fail "pressing '$label' didn't work: $_"; return }
    Start-Sleep -Seconds 2
    Say "pressed $label"
    if ($shot) { Screen $shot }
  }
  Press "Duplicates" "person-2-duplicates"
  Press "Find duplicates" $null
  Start-Sleep -Seconds 6
  Screen "person-3-duplicates-found"
  Press "Growing" "person-4-growing"
  Press "Report" "person-5-report"
  Set-Clipboard -Value "nothing yet"
  Press "Copy Biggest files" $null
  $copied = Get-Clipboard -Raw
  if ($copied -notlike "Biggest files in*") { Fail "Copy didn't put the biggest files on the clipboard (got: $copied)" } else { Say "clipboard after Copy:`n$copied" }
  Press "Map" "person-6-map"
  Press "Choose drive" "person-7-drive-menu"
  [System.Windows.Forms.SendKeys]::SendWait("{ESC}")
}
Get-Process -Name "Clearance" -ErrorAction SilentlyContinue | Stop-Process -Force
$crash = Join-Path $env:LOCALAPPDATA "Clearance\crash.log"
if (Test-Path $crash) { Copy-Item $crash $Out; Get-Content $crash | Select-Object -First 60 | ForEach-Object { Say "  crash.log: $_" } }
if ($failed) {
  Get-WinEvent -FilterHashtable @{ LogName = "Application"; Level = 2; StartTime = (Get-Date).AddMinutes(-30) } -MaxEvents 6 -ErrorAction SilentlyContinue |
    ForEach-Object { Say "  event log: $($_.ProviderName): $($_.Message -replace "`r?`n", ' | ')" } Say "Some steps failed: see above."; exit 1 }
Say "Every step worked."
