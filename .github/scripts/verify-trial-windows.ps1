# عزل التجريبية عن الأساسية على ويندوز فعلي: تثبيت فوق السابقة وبجانب الأساسية، فتح متزامن، إزالة كل منهما، ثم تثبيت نظيف.
param([string]$NewSetup, [string]$BaseTag)
. "$PSScriptRoot\trial-common.ps1"
$new = (Resolve-Path $NewSetup).Path
$session = @{ firstOpenDone = $true; sessionUserId = 'm1'; 'lastSeenBuild-m1' = 999; lastBackupAt = (Get-Date).ToString('s'); verifyMarker = 'kept' }

"== 1) الأساسية $BaseTag ببيانات"
gh release download $BaseTag -p '*.exe' -D base
Install (Get-ChildItem base\*.exe).FullName $baseDir
$null = Launch $baseDir; StopApp $baseDir
New-Item -ItemType Directory -Force "$baseData\alsayeh" | Out-Null
Copy-Item .github\scripts\fixture-data.json "$baseData\alsayeh\data.json" -Force
SetPrefs $baseData $session
$baseRec = Records $baseData
$null = Launch $baseDir 15; Shot '01-base'; StopApp $baseDir
Kept $baseRec $baseData 'الأساسية وحدها'

"== 2) التجريبية السابقة من القناة، ببياناتها"
Install (PreviousTrial prev) $trialDir
$null = Launch $trialDir 15; StopApp $trialDir
SetPrefs $trialData $session
$null = Launch $trialDir 15; Shot '02-previous-trial'; StopApp $trialDir
$trialRec = Records $trialData
"سجلات التجريبية السابقة: $($trialRec.Count)"

"== 3) التجريبية الجديدة فوق السابقة، والأساسية مفتوحة"
$pfBase = Prints $baseDir
$pBase = Launch $baseDir
$pOld = Launch $trialDir
$u = Start-Process $new -ArgumentList '/SILENT', '/CLOSEAPPLICATIONS' -PassThru
Stop-Process -Id $pOld.Id -Force
if (-not $u.WaitForExit(180000)) { throw 'المثبّت لم ينتهِ' }
Start-Sleep 20
if ($pBase.HasExited) { throw 'المثبّت أغلق الأساسية' }
$run = Proc $trialDir
if (-not $run.Count) { throw 'لم تفتح التجريبية بعد التحديث' }
$v = (Get-Item "$trialDir\alsayeh_office.exe").VersionInfo
"الأساسية بقيت مفتوحة. التجريبية: $($v.ProductName) $($v.ProductVersion) — نافذة «$($run[0].MainWindowTitle)»"
if ($v.ProductName -ne 'alsayeh_office_trial') { throw 'ProductName' }
if ($run[0].MainWindowTitle -ne 'السايح تجريبية') { throw 'اسم نافذة التجريبية' }
$pBase.Refresh()
if ($pBase.MainWindowTitle -ne $officeName) { throw "اسم نافذة الأساسية: $($pBase.MainWindowTitle)" }
Shot '03-trial-after-update'
Kept $trialRec $trialData 'التجريبية بعد التحديث'
if ((Get-Content "$trialData\shared_preferences.json" -Raw) -notmatch 'verifyMarker') { throw 'ضاعت إعدادات التجريبية' }

"== 4) الاثنتان مفتوحتان جنب بعض"
$w = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
foreach ($x in @($pBase, 0), @($run[0], [int]($w.Width * 0.3))) { [Win]::ShowWindow($x[0].MainWindowHandle, 9) | Out-Null; [Win]::MoveWindow($x[0].MainWindowHandle, $x[1], [int]($x[1] / 5), [int]($w.Width * 0.7), [int]($w.Height * 0.85), $true) | Out-Null }
[Win]::SetForegroundWindow($run[0].MainWindowHandle) | Out-Null
Start-Sleep 20; Shot '04-both-open'
if ((Proc $baseDir).Count -ne 1 -or (Proc $trialDir).Count -ne 1) { throw 'لم تبقيا مفتوحتين معاً' }
StopApp $baseDir; StopApp $trialDir
Kept $baseRec $baseData 'الأساسية بعد الفتح المتزامن'
Same $pfBase (Prints $baseDir) 'ملفات برنامج الأساسية'
$trialOnly = @((Records $trialData).Keys | Where-Object { -not $baseRec.ContainsKey($_) })
$mixed = @((Records $baseData).Keys | Where-Object { $trialOnly -contains $_ -and $_ -notmatch '^(audit|log)' })
if ($mixed.Count) { throw "سجلات التجريبية وصلت الأساسية: $($mixed[0..5] -join ', ')" }

"== 5) كل واحدة تعمل وحدها ولا تلمس ملفات الأخرى"
$b = Prints $baseData; $null = Launch $trialDir 20; StopApp $trialDir; Same $b (Prints $baseData) 'بيانات الأساسية والتجريبية تعمل'
$t = Prints $trialData; $null = Launch $baseDir 20; StopApp $baseDir; Same $t (Prints $trialData) 'بيانات التجريبية والأساسية تعمل'

"== 6) لا خادم المكتب ولا قناة الأساسية داخل التجريبية"
$so = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes("$trialDir\data\app.so"))
$soBase = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes("$baseDir\data\app.so"))
foreach ($s in 'script.google.com/macros/s/', 'alsayeh-office/main') {
  if (-not $soBase.Contains($s)) { throw "الفحص نفسه لا يرى $s في الأساسية" }
  if ($so.Contains($s)) { throw "داخل التجريبية: $s" }
}
if (-not $so.Contains('alsayeh-office/trial-updates')) { throw 'قناة التجريبية غير موجودة' }
$dll = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes("$trialDir\flutter_secure_storage_windows_plugin.dll"))
if (-not $dll.Contains('alsayeh_office_trial_VGhp')) { throw 'مفتاح التخزين الآمن مشترك مع الأساسية' }
'سليم'

"== 7) الاختصارات والإزالة"
Links
foreach ($k in $baseUn, $trialUn) { (Get-ItemProperty $k).DisplayName }
$b = Prints $baseData; $pBase = Launch $baseDir 5
$un = Start-Process "$trialDir\unins000.exe" -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru; $un.WaitForExit(120000) | Out-Null; Start-Sleep 5
if (Test-Path "$trialDir\alsayeh_office.exe") { throw 'لم تُزل التجريبية' }
if ($pBase.HasExited) { throw 'إزالة التجريبية أغلقت الأساسية' }
StopApp $baseDir
if (-not (Test-Path $baseUn) -or (Test-Path $trialUn)) { throw 'سجل الإزالة' }
Same $pfBase (Prints $baseDir) 'ملفات برنامج الأساسية بعد إزالة التجريبية'
Kept $baseRec $baseData 'الأساسية بعد إزالة التجريبية'
Kept $trialRec $trialData 'بيانات التجريبية بعد إزالتها (تبقى)'
Links

"== 8) تثبيت نظيف للتجريبية، ثم إزالة الأساسية"
Move-Item $trialData "$trialData.old"
Install $new $trialDir
$p = Launch $trialDir 15; Shot '05-first-open'
Keys '{ENTER}'; Start-Sleep 3; Shot '06-first-open-next'
StopApp $trialDir
if (-not (Orange "$trialDir\alsayeh_office.exe")) { throw 'أيقونة التجريبية بلا علامتها' }
if (Orange "$baseDir\alsayeh_office.exe") { throw 'أيقونة الأساسية تغيّرت' }
SetPrefs $trialData @{ firstOpenDone = $true }
$p = Launch $trialDir 12; Shot '07-own-password'
# كلمة عشوائية للفحص وحده، تُكتب في البرنامج كما يكتبها صاحبه.
$pw = 'Zk' + (-join (1..8 | ForEach-Object { Get-Random -Maximum 10 })) + 'q'
Click 0.5 0.272
Keys $pw
Click 0.5 0.384
Keys $pw; Shot '07b-typed'
Click 0.25 0.911; Shot '07b2-confirm'
Keys '{ENTER}' # «تأكيد: حفظ؟»
Start-Sleep 5; Shot '07c-after-save'
if ((Get-Content "$trialData\shared_preferences.json" -Raw) -notmatch '"flutter.trialPwDone":\s*true') { throw 'لم تُحفظ كلمة المرور الخاصة' }
# الحفظ يدخل بحساب المالك مباشرة. تُلغى الجلسة هنا لتجربة شاشة الدخول نفسها.
function DropSession() { $f = "$trialData\shared_preferences.json"; $j = Get-Content $f -Raw -Encoding utf8 | ConvertFrom-Json; $j.PSObject.Properties.Remove('flutter.sessionUserId'); [IO.File]::WriteAllText($f, ($j | ConvertTo-Json -Compress -Depth 20)) }
StopApp $trialDir; DropSession; $p = Launch $trialDir 12
# خانة الرقم محددة من نفسها.
Keys '01000000001'; Keys '{TAB}'; Keys '123456'; Keys '{ENTER}'; Start-Sleep 5; Shot '07d-old-password'
if ((Get-Content "$trialData\shared_preferences.json" -Raw) -match '"flutter.sessionUserId":\s*"m1"') { throw 'الكلمة القديمة ما زالت تفتح' }
StopApp $trialDir
$p = Launch $trialDir 12
Keys '01000000001'; Keys '{TAB}'; Keys $pw; Shot '07e-login'; Keys '{ENTER}'; Start-Sleep 8; Shot '07f-inside'
$in = (Get-Content "$trialData\shared_preferences.json" -Raw) -match '"flutter.sessionUserId":\s*"m1"'
"كلمة المرور الخاصة حُفظت، والدخول بها: $in"
StopApp $trialDir
"سجلات الأمثلة في التثبيت النظيف: $((Records $trialData).Count)"
# لقطة الشاشة الرئيسية وحدها: دخول جاهز بلا كلمة.
Copy-Item $trialData "$trialData.clean" -Recurse
SetPrefs $trialData ($session + @{ trialPwDone = $true })
$p = Launch $trialDir 15; Shot '08-home'; StopApp $trialDir
$t = Prints $trialData; $pf = Prints $trialDir
$un = Start-Process "$baseDir\unins000.exe" -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru; $un.WaitForExit(120000) | Out-Null; Start-Sleep 5
if (Test-Path "$baseDir\alsayeh_office.exe") { throw 'لم تُزل الأساسية' }
Same $t (Prints $trialData) 'بيانات التجريبية بعد إزالة الأساسية'
Same $pf (Prints $trialDir) 'ملفات برنامج التجريبية بعد إزالة الأساسية'
$null = Launch $trialDir 10; StopApp $trialDir
Links
'كل فحوص العزل نجحت'
