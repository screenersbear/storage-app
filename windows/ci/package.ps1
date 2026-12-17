# Builds Clearance for Windows the way it's shipped: the app (versions\<id>), the launcher (one small
# Clearance.Start.exe) and the feed the install line and the launcher read: Clearance-windows.zip,
# Clearance.Start.exe and version.txt. Used by the GitHub build; runs on any Windows PC with the .NET 10 SDK.
$ErrorActionPreference = "Stop"
$Id = if ($env:GITHUB_SHA) { $env:GITHUB_SHA } else { (git rev-parse HEAD).Trim() }
$Build = Join-Path (Get-Location) "build"
Remove-Item -Recurse -Force "$Build\app", "$Build\start", "$Build\feed" -ErrorAction SilentlyContinue
dotnet publish windows/Clearance.App/Clearance.App.csproj -c Release -r win-x64 --self-contained false -o "$Build\app" -p:DebugType=none
if ($LASTEXITCODE -ne 0) { throw "the app didn't build" }
dotnet publish windows/Clearance.Start/Clearance.Start.csproj -c Release -r win-x64 --self-contained false -o "$Build\start" -p:PublishSingleFile=true -p:DebugType=none
if ($LASTEXITCODE -ne 0) { throw "the launcher didn't build" }
Copy-Item "$Build\start\Clearance.Start.exe" "$Build\app\"
Set-Content -Path "$Build\app\version.txt" -Value $Id -NoNewline -Encoding ascii
New-Item -ItemType Directory -Force -Path "$Build\feed" | Out-Null
Compress-Archive -Path "$Build\app\*" -DestinationPath "$Build\feed\Clearance-windows.zip" -CompressionLevel Optimal
Copy-Item "$Build\start\Clearance.Start.exe" "$Build\feed\"
Set-Content -Path "$Build\feed\version.txt" -Value $Id -NoNewline -Encoding ascii
Get-ChildItem "$Build\feed" | ForEach-Object { "{0}  {1:N1} MB" -f $_.Name, ($_.Length / 1MB) }
