# اختبار على مشغّل ويندوز: تثبيت فوق التجريبية السابقة، حفظ البيانات، فتح، إغلاق.
param([string]$NewSetup, [string]$OldTag)
$ErrorActionPreference = 'Stop'
$exe = "$env:LOCALAPPDATA\Programs\AlsayehTrial\alsayeh_office.exe"
$data = "$env:APPDATA\com.eslammoftah\alsayeh_office_trial"
New-Item -ItemType Directory -Force shots | Out-Null

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
}
"@
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
  $bmp.Save("$PWD\shots\$name.png"); $g.Dispose(); $bmp.Dispose()
}
function Install($setup) {
  $p = Start-Process $setup -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -PassThru
  if (-not $p.WaitForExit(180000)) { throw 'المثبّت لم ينتهِ' }
  if (-not (Test-Path $exe)) { throw 'لم يُثبَّت' }
  # المثبّت يفتح البرنامج بعد التثبيت الصامت (لأجل التحديث من داخله): تُغلق هذه النسخة قبل الاختبار.
  Start-Sleep 8
  Get-Process alsayeh_office -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 2
}
function Launch() {
  $p = Start-Process $exe -PassThru
  for ($i = 0; $i -lt 60; $i++) { Start-Sleep 1; $p.Refresh(); if ($p.MainWindowHandle -ne 0) { break } }
  if ($p.MainWindowHandle -eq 0) { throw 'لم تظهر النافذة' }
  Start-Sleep 15
  return $p
}

# 1) السابقة: تثبيت وفتح لتُنشئ بياناتها.
gh release download $OldTag -p '*.exe' -D old
Install (Get-ChildItem old\*.exe).FullName
$p = Launch
Shot '1-old'
Stop-Process -Id $p.Id -Force
Start-Sleep 3
$prefs = "$data\shared_preferences.json"
if (Test-Path $prefs) { $j = Get-Content $prefs -Raw | ConvertFrom-Json } else { New-Item -ItemType Directory -Force $data | Out-Null; $j = New-Object psobject }
$set = @{ 'flutter.firstOpenDone' = $true; 'flutter.sessionUserId' = 'm1'; 'flutter.lastSeenBuild-m1' = 99; 'flutter.lastBackupAt' = (Get-Date).ToString('s'); 'flutter.paneRatio' = 0.5; 'flutter.verifyMarker' = 'kept' }
foreach ($k in $set.Keys) { $j | Add-Member -NotePropertyName $k -NotePropertyValue $set[$k] -Force }
$j | ConvertTo-Json -Compress | Set-Content $prefs -Encoding ascii
$before = @(Get-ChildItem $data -Recurse -File | ForEach-Object FullName)
"ملفات البيانات قبل التثبيت: $($before.Count)"

# 2) الجديدة فوقها.
Install (Resolve-Path $NewSetup).Path
foreach ($f in $before) { if (-not (Test-Path $f)) { throw "ضاع ملف بعد التثبيت: $f" } }
if ((Get-Content $prefs -Raw) -notmatch 'verifyMarker') { throw 'ضاعت الإعدادات بعد التثبيت' }
"التثبيت فوق السابقة: البيانات باقية"

# 3) فتح ثم إغلاق من زر النافذة وتأكيد «خروج» (بلوحة المفاتيح).
$p = Launch
Shot '2-new-open'
$closed = $false
foreach ($tabs in 2, 1, 3) {
  [Win]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
  $h = $p.MainWindowHandle
  [Win]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
  Start-Sleep 3
  if ($tabs -eq 2) { Shot '3-confirm' }
  [System.Windows.Forms.SendKeys]::SendWait(('{TAB}' * $tabs))
  Start-Sleep 1
  $sw = [Diagnostics.Stopwatch]::StartNew()
  [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
  while ($sw.Elapsed.TotalSeconds -lt 8) {
    if (-not [Win]::IsWindowVisible($h)) { break }
    Start-Sleep -Milliseconds 50
  }
  if (-not [Win]::IsWindowVisible($h)) {
    $hidden = [int]$sw.Elapsed.TotalMilliseconds
    if (-not $p.WaitForExit(35000)) { throw 'العملية بقيت معلقة بعد الإغلاق' }
    "عدد ضغطات Tab: $tabs — اختفت النافذة خلال $hidden ms وانتهت العملية خلال $([int]$sw.Elapsed.TotalMilliseconds) ms"
    $closed = $true
    break
  }
}
if (-not $closed) { Shot '4-not-closed'; throw 'لم يكتمل الإغلاق من نافذة التأكيد' }
if (Get-Process alsayeh_office -ErrorAction SilentlyContinue) { throw 'بقيت عملية في الخلفية' }
if ((Get-Content $prefs -Raw) -notmatch 'paneRatio') { throw 'لم يُحفظ المقاس' }
"المقاس المحفوظ باقٍ بعد الإغلاق"

# 4) فتح ثانٍ.
$p = Launch
Shot '5-reopen'
Stop-Process -Id $p.Id -Force
