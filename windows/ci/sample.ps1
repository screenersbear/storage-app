# Makes the sample folder the test walk-through scans: a few folders of placeholder files (zeros) with
# sizes like a real Pictures folder, two exact copies, and one folder that "grew" since a scan six days
# ago (seeded into Clearance's history), so every tab has something to show.
param([Parameter(Mandatory)] [string] $Root)
$ErrorActionPreference = "Stop"
function Make($path, $mb) {
  New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
  $stream = [System.IO.File]::Create($path)
  $stream.SetLength([int64]$mb * 1000000)
  $stream.Close()
}
Remove-Item -Recurse -Force $Root -ErrorAction SilentlyContinue
Make "$Root\Archive\Session 2019.zip" 140
Make "$Root\Archive\Session 2020.zip" 110
Make "$Root\Archive\Old exports\Wedding draft.mov" 70
Make "$Root\Photos\Portrait set.zip" 180
Make "$Root\Photos\Selects\Selects.zip" 91
Make "$Root\Downloads\Portrait set copy.zip" 180
Make "$Root\Downloads\Installers\Resolve.exe" 640
Make "$Root\Downloads\Installers\Capture One.exe" 420
Make "$Root\Music\Live set.flac" 60
Make "$Root\Video\Trailer.mp4" 33
1..40 | ForEach-Object { Make "$Root\Photos\Selects\small\frame $_.jpg" 0.4 }
Set-Content -Path "$Root\notes.txt" -Value "sample"

# A scan from six days ago, when Downloads was small.
$data = Join-Path $env:LOCALAPPDATA "Clearance\data"
New-Item -ItemType Directory -Force -Path $data | Out-Null
$key = (($Root.TrimEnd('\') -replace '[^A-Za-z0-9]', '_').Trim('_'))
$then = (Get-Date).AddDays(-6).ToString("o")
$history = @{
  Snapshots = @(@{ Date = $then; Depth = 4; MinimumSize = 100000000; Root = $Root.TrimEnd('\');
                   Sizes = @{ ($Root.TrimEnd('\')) = 760000000; "$($Root.TrimEnd('\'))\Downloads" = 90000000;
                              "$($Root.TrimEnd('\'))\Archive" = 320000000; "$($Root.TrimEnd('\'))\Photos" = 287000000 } })
  MaximumSnapshots = 60
}
$history | ConvertTo-Json -Depth 6 | Set-Content -Path (Join-Path $data "growth-$key.json") -Encoding utf8
Write-Host "Sample folder ready at $Root (history key $key)"
