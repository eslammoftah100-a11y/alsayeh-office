# اختبار على مشغّل ويندوز للأساسية: تثبيت فوق السابقة، بقاء البيانات والدخول، فتح، إغلاق.
# خادم المكتب محجوب على المشغّل قبل أي فتح، والبيانات المستخدمة توضيحية.
param([string]$NewSetup, [string]$OldTag)
$ErrorActionPreference = 'Stop'
$exe = "$env:LOCALAPPDATA\Programs\Alsayeh\alsayeh_office.exe"
$data = "$env:APPDATA\com.eslammoftah\alsayeh_office"
New-Item -ItemType Directory -Force shots | Out-Null

# 0) حجب خادم المكتب تماماً.
$hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
foreach ($h in 'script.google.com', 'script.googleusercontent.com') { Add-Content $hosts "`r`n127.0.0.1 $h`r`n::1 $h" }
ipconfig /flushdns | Out-Null
foreach ($h in 'script.google.com', 'script.googleusercontent.com') {
  $ips = [System.Net.Dns]::GetHostAddresses($h) | ForEach-Object IPAddressToString
  if ($ips | Where-Object { $_ -ne '127.0.0.1' -and $_ -ne '::1' }) { throw "لم يُحجب $h" }
}
"خادم المكتب محجوب على المشغّل"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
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

# عدد النقاط الغامقة في وسط النافذة: صفر = مربع أبيض بلا شعار.
function LogoPixels($h, $name) {
  $r = New-Object Win+RECT
  [Win]::GetWindowRect($h, [ref]$r) | Out-Null
  $cx = [int](($r.L + $r.R) / 2); $cy = [int](($r.T + $r.B) / 2)
  $bmp = New-Object System.Drawing.Bitmap 140, 140
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($cx - 70, $cy - 70, 0, 0, $bmp.Size)
  $n = 0
  for ($x = 0; $x -lt 140; $x += 2) { for ($y = 0; $y -lt 140; $y += 2) { $c = $bmp.GetPixel($x, $y); if (($c.R + $c.G + $c.B) -lt 420) { $n++ } } }
  $bmp.Save("$PWD\shots\$name.png")
  # لون داخل موضع المربع، ولون الخلفية خارجه: المربع الفارغ = أبيض في الوسط يختلف عما حوله.
  $in = $bmp.GetPixel(12, 70)
  $g.CopyFromScreen($cx + 200, $cy, 0, 0, (New-Object System.Drawing.Size 1, 1))
  $out = $bmp.GetPixel(0, 0)
  $g.Dispose(); $bmp.Dispose()
  $emptyBox = ($n -lt 200) -and (($in.R + $in.G + $in.B) -ge 750) -and ([Math]::Abs(($in.R + $in.G + $in.B) - ($out.R + $out.G + $out.B)) -gt 9)
  return @{ n = $n; empty = $emptyBox; info = "الوسط $($in.R),$($in.G),$($in.B) — الخارج $($out.R),$($out.G),$($out.B)" }
}
# أول ثانية من ظهور النافذة.
function Opening($label) {
  $p = Start-Process $exe -PassThru
  $h = [IntPtr]::Zero
  for ($i = 0; $i -lt 1200; $i++) { Start-Sleep -Milliseconds 25; $p.Refresh(); $h = $p.MainWindowHandle; if ($h -ne 0 -and [Win]::IsWindowVisible($h)) { break } }
  if ($h -eq 0) { throw 'لم تظهر النافذة' }
  [Win]::SetForegroundWindow($h) | Out-Null
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $seen = @()
  foreach ($at in 60, 130, 200, 270, 350, 600, 850, 1100) {
    while ($sw.ElapsedMilliseconds -lt $at) { Start-Sleep -Milliseconds 10 }
    $ms = $sw.ElapsedMilliseconds
    $r = LogoPixels $h "$label-$at"
    Write-Host "$label — بعد $ms ms من ظهور النافذة: نقاط الشعار $($r.n) — مربع فارغ: $($r.empty) — $($r.info)"
    $r.at = $at
    $seen += $r
  }
  Stop-Process -Id $p.Id -Force
  Start-Sleep 2
  return $seen
}

# 1) السابقة (الأساسية): تثبيت، ثم بيانات توضيحية ودخول محفوظ، ثم فتح.
gh release download $OldTag -p '*.exe' -D old
Install (Get-ChildItem old\*.exe).FullName
$p = Launch
Stop-Process -Id $p.Id -Force
Start-Sleep 3
$prefs = "$data\shared_preferences.json"
if (-not (Test-Path $data)) { throw "لم يُنشأ مجلد البيانات: $data" }
New-Item -ItemType Directory -Force "$data\alsayeh" | Out-Null
Copy-Item .github\scripts\fixture-data.json "$data\alsayeh\data.json" -Force
if (Test-Path $prefs) { $j = Get-Content $prefs -Raw | ConvertFrom-Json } else { $j = New-Object psobject }
$set = @{ 'flutter.firstOpenDone' = $true; 'flutter.sessionUserId' = 'm1'; 'flutter.lastSeenBuild-m1' = 99; 'flutter.lastBackupAt' = (Get-Date).ToString('s'); 'flutter.paneStep' = 2; 'flutter.verifyMarker' = 'kept' }
foreach ($k in $set.Keys) { $j | Add-Member -NotePropertyName $k -NotePropertyValue $set[$k] -Force }
$j | ConvertTo-Json -Compress | Set-Content $prefs -Encoding ascii
function Ids() { $d = Get-Content "$data\alsayeh\data.json" -Raw -Encoding utf8 | ConvertFrom-Json; ($d.PSObject.Properties | ForEach-Object { $c = $_.Name; @($_.Value) | ForEach-Object { "$c/$($_.id)" } }) | Sort-Object }
$seed = @(Ids)
"سجلات البيانات التوضيحية: $($seed.Count)"
$p = Launch
Shot '1-old'
function Check($stage) {
  $now = @(Ids)
  $lost = @($seed | Where-Object { $now -notcontains $_ })
  if ($lost.Count) { throw "$stage — ضاعت سجلات: $($lost[0..4] -join ', ')" }
  $raw = Get-Content $prefs -Raw
  if ($raw -notmatch 'verifyMarker') { throw "$stage — ضاعت الإعدادات" }
  if ($raw -notmatch '"flutter.sessionUserId":\s*"m1"') { throw "$stage — لم يبق الدخول" }
  "$stage — البيانات والدخول باقيان"
}
Check 'السابقة مفتوحة'
Stop-Process -Id $p.Id -Force
Start-Sleep 3
Opening 'السابقة' | Out-Null
$p = Launch
$oldVersion = (Get-Item $exe).VersionInfo.ProductVersion

# 2) الجديدة والسابقة مفتوحة، بنفس أمر التحديث من داخل البرنامج (البرنامج يخرج فور تشغيل المثبّت).
$u = Start-Process (Resolve-Path $NewSetup).Path -ArgumentList '/SILENT','/CLOSEAPPLICATIONS' -PassThru
Stop-Process -Id $p.Id -Force
if (-not $u.WaitForExit(180000)) { throw 'المثبّت لم ينتهِ' }
Start-Sleep 20
Shot '2-after-update'
$run = @(Get-Process alsayeh_office -ErrorAction SilentlyContinue)
if (-not $run.Count) { throw 'لم يفتح البرنامج بعد التحديث' }
$newVersion = (Get-Item $exe).VersionInfo.ProductVersion
"الإصدار قبل: $oldVersion — بعد: $newVersion — العنوان: $($run[0].MainWindowTitle)"
if ($newVersion -eq $oldVersion) { throw 'لم يتغير الإصدار' }
if ($run[0].MainWindowTitle -match 'تجريب') { throw 'العنوان تجريبي' }
Check 'بعد التحديث'
$run | Stop-Process -Force
Start-Sleep 2

# شعار الفتح في الجديدة (والسابقة للمقارنة سُجّلت قبل التحديث).
$seen = @(Opening 'الجديدة')
if (@($seen | Where-Object { $_.empty }).Count) { throw 'ظهر مربع الفتح فارغاً' }
if (@($seen | Where-Object { $_.at -ge 350 -and $_.n -lt 200 }).Count) { throw 'الشعار لم يظهر في ثانية الفتح' }

# شريط العنوان المرسوم: بلا شريط ويندوز، وأزراره تعمل، والنافذة المكبرة غير مقصوصة.
function ClientBox($h) {
  $c = New-Object Win+RECT; [Win]::GetClientRect($h, [ref]$c) | Out-Null
  $p = New-Object Win+POINT; [Win]::ClientToScreen($h, [ref]$p) | Out-Null
  return @{ x = $p.X; y = $p.Y; w = $c.R; h = $c.B }
}
function Click($x, $y) {
  [Win]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 150
  [Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60
  [Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80
}
# زر من اليمين: 0 إغلاق، 1 تكبير، 2 تصغير (عرضه 46 وحدة، وارتفاع الشريط 36).
function BarButton($h, $i) {
  $s = [Win]::GetDpiForWindow($h) / 96.0; $b = ClientBox $h
  Click ([int]($b.x + $b.w - (23 + 46 * $i) * $s)) ([int]($b.y + 18 * $s))
  Start-Sleep 2
}
$p = Launch
$h = $p.MainWindowHandle
[Win]::SetForegroundWindow($h) | Out-Null
$p.Refresh()
if ($p.MainWindowTitle -ne 'مكتب السايح للاستشارات والمنازعات الضريبية والقانونية') { throw "اسم النافذة: $($p.MainWindowTitle)" }
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$b = ClientBox $h
"مكبرة: $([Win]::IsZoomed($h)) — داخل النافذة $($b.x),$($b.y) $($b.w)x$($b.h) — مساحة العمل $($screen.X),$($screen.Y) $($screen.Width)x$($screen.Height)"
if (-not [Win]::IsZoomed($h)) { throw 'لم تفتح مكبرة' }
if ($b.y -lt $screen.Y -or $b.x -lt $screen.X -or ($b.y + $b.h) -gt ($screen.Y + $screen.Height) -or ($b.x + $b.w) -gt ($screen.X + $screen.Width)) { throw 'محتوى النافذة المكبرة مقصوص' }
if ($b.y -gt ($screen.Y + 2)) { throw 'بقي شريط ويندوز فوق البرنامج' }
Shot '6-title-bar'
BarButton $h 1
if ([Win]::IsZoomed($h)) { throw 'زر الاستعادة لا يعمل' }
Shot '7-restored'
$s = [Win]::GetDpiForWindow($h) / 96.0; $b = ClientBox $h
"مستعادة: $($b.w)x$($b.h) عند $($b.x),$($b.y)"
# نقرتان على الشريط للتكبير.
$x = [int]($b.x + $b.w / 2); $y = [int]($b.y + 18 * $s)
Click $x $y; Click $x $y; Start-Sleep 2
if (-not [Win]::IsZoomed($h)) { throw 'نقرتان على الشريط لا تكبران' }
BarButton $h 1
# السحب من الشريط يحرك النافذة.
$b = ClientBox $h; $x = [int]($b.x + $b.w / 2); $y = [int]($b.y + 18 * $s)
[Win]::SetCursorPos($x, $y) | Out-Null; Start-Sleep -Milliseconds 200
[Win]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 100
foreach ($i in 1..10) { [Win]::SetCursorPos($x + 4 * $i, $y + 3 * $i) | Out-Null; [Win]::mouse_event(1, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 40 }
[Win]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 2
$m = ClientBox $h
"بعد السحب: $($m.x),$($m.y) (كانت $($b.x),$($b.y))"
if ($m.x -eq $b.x -and $m.y -eq $b.y) { throw 'السحب من الشريط لا يحرك النافذة' }
# F11 ملء الشاشة ثم الرجوع.
[System.Windows.Forms.SendKeys]::SendWait('{F11}'); Start-Sleep 3; Shot '8-full'
$f = ClientBox $h
"ملء الشاشة: $($f.x),$($f.y) $($f.w)x$($f.h)"
[System.Windows.Forms.SendKeys]::SendWait('{F11}'); Start-Sleep 3
$r = ClientBox $h
if ($r.w -ge $f.w -and $r.h -ge $f.h) { throw 'لم يرجع من ملء الشاشة' }
# شاشة المشغّل أصغر من النافذة المستعادة: تُكبَّر ليبقى زرا الإغلاق والتكبير داخلها.
[Win]::ShowWindow($h, 3) | Out-Null; Start-Sleep 2
BarButton $h 2
if (-not [Win]::IsIconic($h)) { throw 'زر التصغير لا يعمل' }
[Win]::ShowWindow($h, 9) | Out-Null; [Win]::SetForegroundWindow($h) | Out-Null; Start-Sleep 2
$b = ClientBox $h
if (($b.x + $b.w) -gt ($screen.X + $screen.Width)) { throw 'زر الإغلاق خارج الشاشة في الفحص' }
BarButton $h 0
Shot '9-close-confirm'
if (-not [Win]::IsWindowVisible($h)) { throw 'زر الإغلاق أغلق بلا تأكيد' }
# Enter يؤكد «خروج».
[System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
if (-not $p.WaitForExit(35000)) { throw 'زر الإغلاق ثم Enter لم يغلق البرنامج' }
"أزرار الشريط والسحب والتكبير وملء الشاشة وEnter على تأكيد الخروج: تعمل"

# 3) فتح ثم Alt+F4 وتأكيد «خروج» (بلوحة المفاتيح).
$p = Launch
Shot '2-new-open'
$closed = $false
foreach ($tabs in 2, 1, 3) {
  [Win]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
  $h = $p.MainWindowHandle
  [System.Windows.Forms.SendKeys]::SendWait('%{F4}')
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
Check 'بعد الإغلاق'

# 4) فتح ثانٍ.
$p = Launch
Shot '5-reopen'
Stop-Process -Id $p.Id -Force
