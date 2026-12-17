# Clearance for Windows: the one-time install. Paste this line into PowerShell and press Enter:
#   irm https://raw.githubusercontent.com/screenersbear/storage-app/main/windows/install.ps1 | iex
# It installs Microsoft's free .NET 10 Desktop Runtime with winget if it isn't here, puts Clearance in
# Developer\clearance in your home folder, adds it to the Start menu and the desktop, and opens it.
# After this, Clearance keeps itself up to date: nothing to run again. Nothing is uploaded or paid for.
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$Feed = if ($env:CLEARANCE_FEED) { $env:CLEARANCE_FEED } else { "https://github.com/screenersbear/storage-app/releases/download/windows-latest/" }
$App = if ($env:CLEARANCE_APP) { $env:CLEARANCE_APP } else { Join-Path $HOME "Developer\clearance" }
$step = 0; $total = 4
function Next($words) { $script:step++; Write-Host "`n[$script:step of $total] $words" -ForegroundColor Green }

function Has-Runtime {
  foreach ($root in @("$env:ProgramFiles\dotnet", "$env:LOCALAPPDATA\Microsoft\dotnet")) {
    $shared = Join-Path $root "shared\Microsoft.WindowsDesktop.App"
    if ((Test-Path $shared) -and (Get-ChildItem $shared -Directory | Where-Object { $_.Name -like "10.*" })) { return $true }
  }
  return $false
}

function From-Feed($name, $to) {
  if ($Feed -like "http*") { Invoke-WebRequest ($Feed.TrimEnd("/") + "/" + $name) -OutFile $to -UseBasicParsing }
  else { Copy-Item (Join-Path $Feed $name) $to -Force }
}

Next "Checking Microsoft's .NET 10 Desktop Runtime (what Clearance runs on)"
if (Has-Runtime) { Write-Host ".NET 10 Desktop Runtime is here" }
else {
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw "winget (Windows' own installer) isn't here. Install 'App Installer' from the Microsoft Store, then run this line again."
  }
  Write-Host "Installing the .NET 10 Desktop Runtime (about 60 MB, once)"
  winget install --id Microsoft.DotNet.DesktopRuntime.10 --exact --source winget --silent
  $code = $LASTEXITCODE
  if (-not (Has-Runtime)) {
    throw "The .NET 10 Desktop Runtime didn't install (winget said $code). Run this line again; if it stops here twice, tell Claude."
  }
  Write-Host ".NET 10 Desktop Runtime installed"
}

Next "Fetching Clearance (into $App)"
New-Item -ItemType Directory -Force -Path $App | Out-Null
$Start = Join-Path $App "Clearance.Start.exe"
if (Get-Process -Name "Clearance" -ErrorAction SilentlyContinue) { Write-Host "Clearance is open; the new version is used next time it opens" }
$fresh = Join-Path $env:TEMP "Clearance.Start.exe"
From-Feed "Clearance.Start.exe" $fresh
if (Test-Path $Start) { try { Move-Item $Start "$Start.old" -Force } catch { } }
Copy-Item $fresh $Start -Force
Remove-Item $fresh -ErrorAction SilentlyContinue
# The launcher is a window program, so PowerShell is told to wait for it.
$fetch = Start-Process -FilePath $Start -ArgumentList "--install" -Wait -PassThru
if ($fetch.ExitCode -ne 0) { throw "Clearance didn't download. Check the internet connection and run this line again; if it stops here twice, tell Claude." }

Next "Adding Clearance to the Start menu and the desktop"
$Shell = New-Object -ComObject WScript.Shell
foreach ($folder in @([Environment]::GetFolderPath("Programs"), [Environment]::GetFolderPath("Desktop"))) {
  $link = $Shell.CreateShortcut((Join-Path $folder "Clearance.lnk"))
  $link.TargetPath = $Start
  $link.WorkingDirectory = $App
  $link.IconLocation = "$Start,0"
  $link.Description = "See what fills your drives, and move clutter to the Recycle Bin"
  $link.Save()
}
# clearance:// links (App Hub's GO TO APP) open Clearance, for this Windows account only.
$Key = "HKCU:\Software\Classes\clearance"
New-Item -Path "$Key\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path $Key -Name "(default)" -Value "URL:Clearance"
Set-ItemProperty -Path $Key -Name "URL Protocol" -Value ""
Set-ItemProperty -Path "$Key\shell\open\command" -Name "(default)" -Value "`"$Start`" `"%1`""

Next "Opening Clearance"
if ($env:CLEARANCE_NO_OPEN -ne "1") { Start-Process -FilePath $Start -WorkingDirectory $App }
Write-Host "`nClearance is installed and opening. It's in the Start menu and on the desktop, it scans C: first, and it keeps itself up to date." -ForegroundColor Green
