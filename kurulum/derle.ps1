# Kurulum uygulamasini Windows'un icindeki C# derleyicisiyle derler.
$kok = Split-Path -Parent $MyInvocation.MyCommand.Path
$mod = Split-Path -Parent $kok
$net = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$arg = @('/nologo', '/target:winexe', '/optimize+', '/codepage:65001', '/warn:4', "/lib:$net,$net\WPF",
  '/reference:PresentationFramework.dll', '/reference:PresentationCore.dll', '/reference:WindowsBase.dll', '/reference:System.Xaml.dll',
  '/reference:System.Web.Extensions.dll', '/reference:System.Net.Http.dll', '/reference:System.IO.Compression.dll', '/reference:System.IO.Compression.FileSystem.dll',
  "/win32manifest:$kok\app.manifest", "/resource:$kok\Pencere.xaml,Pencere.xaml", "/out:$kok\Joune_GPS-Kurulum.exe")
Get-ChildItem -Recurse -File "$mod\scripts" | ForEach-Object {
  $ad = $_.FullName.Substring($mod.Length + 1).Replace('\', '/')
  $arg += "/resource:$($_.FullName),$ad"
}
& "$net\csc.exe" @arg "$kok\Kurucu.cs" "$kok\Vise.cs" "$kok\Manzara.cs" "$kok\Pencere.cs"
exit $LASTEXITCODE
