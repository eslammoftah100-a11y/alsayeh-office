# مشترك بين فحصي تجريبية ويندوز (verify-trial-windows وverify-trial-update). خادم المكتب محجوب قبل أي فتح.
$ErrorActionPreference = 'Stop'
$baseDir = "$env:LOCALAPPDATA\Programs\Alsayeh"
$trialDir = "$env:LOCALAPPDATA\Programs\AlsayehTrial"
$baseData = "$env:APPDATA\com.eslammoftah\alsayeh_office"
$trialData = "$env:APPDATA\com.eslammoftah\alsayeh_office_trial"
$unKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
$baseUn = "$unKey\{7C1E6A52-4B0D-4E7E-9C53-A15A7E8D1F04}_is1"
$trialUn = "$unKey\{3A9D2F71-8C44-4B1E-A0D6-5E2B9C7F4A13}_is1"
$officeName = 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية'
New-Item -ItemType Directory -Force shots | Out-Null
$hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
foreach ($h in 'script.google.com', 'script.googleusercontent.com') { Add-Content $hosts "`r`n127.0.0.1 $h`r`n::1 $h" }
ipconfig /flushdns | Out-Null
foreach ($h in 'script.google.com', 'script.googleusercontent.com') {
  $ips = [System.Net.Dns]::GetHostAddresses($h) | ForEach-Object IPAddressToString
  if ($ips | Where-Object { $_ -ne '127.0.0.1' -and $_ -ne '::1' }) { throw "لم يُحجب $h" }
}
try { Set-DisplayResolution -Width 1600 -Height 900 -Force } catch { "المقاس كما هو: $_" }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int t, bool r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
}
"@
[Win]::SetProcessDPIAware() | Out-Null
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save("$PWD\shots\$name.png"); $g.Dispose(); $bmp.Dispose()
}
# نقرة بنسبة من الشاشة (النافذة مكبرة).
function Click($fx, $fy) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  [Win]::SetCursorPos([int]($b.Width * $fx), [int]($b.Height * $fy)) | Out-Null; Start-Sleep -Milliseconds 200
  [Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
  [Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 800
}
function Keys($k) { [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 500 }
function Proc($dir) { @(Get-Process alsayeh_office -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq "$dir\alsayeh_office.exe" }) }
function StopApp($dir) { Proc $dir | Stop-Process -Force; Start-Sleep 2 }
function Install($setup, $dir) {
  $p = Start-Process $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru
  if (-not $p.WaitForExit(180000)) { throw 'المثبّت لم ينتهِ' }
  if (-not (Test-Path "$dir\alsayeh_office.exe")) { throw "لم يُثبَّت في $dir" }
  Start-Sleep 8
  StopApp $dir
}
function Launch($dir, $wait = 10) {
  $p = Start-Process "$dir\alsayeh_office.exe" -PassThru
  for ($i = 0; $i -lt 60; $i++) { Start-Sleep 1; $p.Refresh(); if ($p.MainWindowHandle -ne 0) { break } }
  if ($p.MainWindowHandle -eq 0) { throw 'لم تظهر النافذة' }
  [Win]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
  Start-Sleep $wait
  $p.Refresh()
  return $p
}
function SetPrefs($data, $set) {
  $f = "$data\shared_preferences.json"
  if (Test-Path $f) { $j = Get-Content $f -Raw -Encoding utf8 | ConvertFrom-Json } else { $j = New-Object psobject }
  foreach ($k in $set.Keys) { $j | Add-Member -NotePropertyName "flutter.$k" -NotePropertyValue $set[$k] -Force }
  [IO.File]::WriteAllText($f, ($j | ConvertTo-Json -Compress -Depth 20))
}
# كل السجلات: المعرّف ← محتواه.
function Records($data) {
  $r = @{}
  $d = Get-Content "$data\alsayeh\data.json" -Raw -Encoding utf8 | ConvertFrom-Json
  foreach ($c in $d.PSObject.Properties) { foreach ($x in @($c.Value)) { if ($x.id) { $r["$($c.Name)/$($x.id)"] = ($x | ConvertTo-Json -Compress -Depth 30) } } }
  return $r
}
function Kept($before, $data, $stage) {
  $now = Records $data
  $lost = @($before.Keys | Where-Object { -not $now.ContainsKey($_) })
  if ($lost.Count) { throw "$stage — ضاعت سجلات: $($lost[0..5] -join ', ')" }
  $diff = @($before.Keys | Where-Object { $now[$_] -ne $before[$_] })
  "$stage — كل السجلات باقية ($($before.Count))، وتغيّر محتوى $($diff.Count): $(($diff | ForEach-Object { $_.Split('/')[0] } | Sort-Object -Unique) -join ', ')"
}
# بصمة كل ملف في مجلد.
function Prints($dir) {
  (Get-ChildItem $dir -Recurse -File | Sort-Object FullName | ForEach-Object { "$($_.FullName)|$((Get-FileHash $_.FullName).Hash)" }) -join "`n"
}
function Same($a, $b, $stage) {
  if ($a -ne $b) { Compare-Object ($a -split "`n") ($b -split "`n") | Out-String | Write-Host; throw "$stage — تغيّرت ملفات" }
  "$stage — بلا أي تغيير"
}
function Links() { @("$([Environment]::GetFolderPath('Programs'))", "$([Environment]::GetFolderPath('Desktop'))") | ForEach-Object { Get-ChildItem $_ -Filter 'السايح*.lnk' -ErrorAction SilentlyContinue } | ForEach-Object { "$($_.Directory.Name)\$($_.Name) -> $((New-Object -ComObject WScript.Shell).CreateShortcut($_.FullName).TargetPath)" } }
function PreviousTrial($to) {
  $j = Invoke-RestMethod "https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/trial-updates/latest-trial-windows.json"
  New-Item -ItemType Directory -Force $to | Out-Null
  Invoke-WebRequest $j.url -OutFile "$to\setup.exe"
  Write-Host "القناة الآن: $($j.version) ($($j.build))"
  return (Resolve-Path "$to\setup.exe").Path
}
# عناصر الشاشة كما يراها قارئ الشاشة في ويندوز.
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function FindUi($p, $text, $seconds = 20) {
  $root = [System.Windows.Automation.AutomationElement]::FromHandle($p.MainWindowHandle)
  for ($i = 0; $i -lt $seconds; $i++) {
    $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    $hit = @($all | Where-Object { $_.Current.Name -eq $text -and $_.Current.BoundingRectangle.Width -gt 0 })
    if (-not $hit.Count) { $hit = @($all | Where-Object { $_.Current.Name -like "*$text*" -and $_.Current.BoundingRectangle.Width -gt 0 } | Sort-Object { $_.Current.BoundingRectangle.Width * $_.Current.BoundingRectangle.Height }) }
    if ($hit.Count) { return $hit[0] }
    Start-Sleep 1
  }
  Write-Host ("العناصر: " + (($all | ForEach-Object { "[$($_.Current.ControlType.ProgrammaticName -replace 'ControlType.')] $($_.Current.Name)" } | Select-Object -First 60) -join ' | '))
  return $null
}
function ClickUi($p, $text, $seconds = 20) {
  $e = FindUi $p $text $seconds
  if (-not $e) { return $false }
  $r = $e.Current.BoundingRectangle
  [Win]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)) | Out-Null; Start-Sleep -Milliseconds 200
  [Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
  [Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 1
  return $true
}
# هل في أيقونة البرنامج شريط التجريبية البرتقالي؟
function Orange($file) {
  $b = [System.Drawing.Icon]::ExtractAssociatedIcon($file).ToBitmap(); $c = $b.GetPixel([int]($b.Width / 2), [int]($b.Height * 0.9))
  return ($c.R -gt 200 -and $c.G -gt 110 -and $c.G -lt 200 -and $c.B -lt 90)
}
