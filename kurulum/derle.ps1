# Kurulum programini Windows'un icindeki C# derleyicisiyle derler. -Deneme verilirse testleri derleyip calistirir.
param([switch]$Deneme, [string]$Cikti)
$ErrorActionPreference = 'Stop'
$kok = $PSScriptRoot
$depo = Split-Path -Parent $kok
$net = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
if (-not $Cikti) { $Cikti = if ($Deneme) { Join-Path ([IO.Path]::GetTempPath()) 'joune-kurulum-deneme\deneme.exe' } else { "$kok\Joune_GPS-Kurulum.exe" } }
New-Item -ItemType Directory -Force (Split-Path -Parent $Cikti) | Out-Null
$ad = [IO.Path]::GetTempFileName(); [IO.File]::WriteAllText($ad, 'Joune GPS')
$arg = @("/target:$(if ($Deneme) { 'exe' } else { 'winexe' })", '/optimize+', '/codepage:65001', '/warn:4', '/platform:x64', "/lib:`"$net`",`"$net\WPF`"", "/win32manifest:`"$kok\app.manifest`"",
  "/resource:`"$kok\Pencere.xaml`",Pencere.xaml", "/resource:`"$ad`",ad.txt", "/out:`"$Cikti`"")
$arg += 'PresentationFramework', 'PresentationCore', 'WindowsBase', 'System.Xaml', 'System.Web.Extensions', 'System.Net.Http', 'System.IO.Compression', 'System.IO.Compression.FileSystem', 'System.Numerics' |
  ForEach-Object { "/reference:$_.dll" }
Get-ChildItem -Recurse -File "$depo\scripts" | ForEach-Object { $arg += "/resource:`"$($_.FullName)`"," + $_.FullName.Substring($depo.Length + 1).Replace('\', '/') }
$arg += Get-ChildItem "$kok\*.cs" | ForEach-Object { "`"$($_.FullName)`"" }
if ($Deneme) { $arg += "`"$depo\testler\kurulum\Deneme.cs`"", '/main:Deneme' }
$rsp = [IO.Path]::GetTempFileName()
[IO.File]::WriteAllLines($rsp, [string[]]$arg, (New-Object Text.UTF8Encoding $true))
& "$net\csc.exe" /nologo "@$rsp"
$kod = $LASTEXITCODE
Remove-Item $rsp, $ad
if ($kod -eq 0 -and $Deneme) { & $Cikti (Split-Path -Parent $Cikti); $kod = $LASTEXITCODE }
exit $kod
