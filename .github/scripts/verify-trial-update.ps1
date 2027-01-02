# التحديث الذاتي من latest-trial-windows.json بعد نشره: من التجريبية السابقة، ومن كود الإصدار نفسه برقم بناء أقل.
param([string]$NewSetup, [string]$PrevTag)
. "$PSScriptRoot\trial-common.ps1"
$session = @{ firstOpenDone = $true; sessionUserId = 'm1'; 'lastSeenBuild-m1' = 999; lastBackupAt = (Get-Date).ToString('s'); verifyMarker = 'kept'; trialPwDone = $true }
$j = Invoke-RestMethod "https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/trial-updates/latest-trial-windows.json"
"القناة: $($j.version) ($($j.build)) $($j.url)"
function SelfUpdate($label, $setup) {
  "== $label"
  Install $setup $trialDir
  $null = Launch $trialDir 12; StopApp $trialDir
  SetPrefs $trialData $session
  $rec = Records $trialData
  $from = (Get-Item "$trialDir\alsayeh_office.exe").VersionInfo.ProductVersion
  $p = Launch $trialDir 15; Shot "$label-1-offer"
  if (-not (ClickUi $p 'تحديث الآن')) { throw 'لم يظهر عرض التحديث' }
  for ($i = 0; $i -lt 120 -and -not (Get-ChildItem "$trialData\updates\*.exe" -ErrorAction SilentlyContinue); $i++) { Start-Sleep 1 }
  Start-Sleep 3; Shot "$label-2-ready"
  if (-not (ClickUi $p 'تثبيت الآن')) { throw 'لم يظهر زر التثبيت' }
  if (-not $p.WaitForExit(60000)) { throw 'لم يُغلق البرنامج للتثبيت' }
  for ($i = 0; $i -lt 90; $i++) { Start-Sleep 1; $r = Proc $trialDir; if ($r.Count -and $r[0].MainWindowHandle -ne 0) { break } }
  Start-Sleep 12; Shot "$label-3-after"
  $to = (Get-Item "$trialDir\alsayeh_office.exe").VersionInfo.ProductVersion
  if (-not $r.Count) { throw 'لم يفتح بعد التحديث' }
  if (-not $to.EndsWith("+$($j.build)")) { throw "الإصدار بعد التحديث $to" }
  "$from -> $to"
  Kept $rec $trialData $label
  Start-Sleep 5; StopApp $trialDir
}
gh release download $PrevTag -p '*.exe' -D prev
SelfUpdate 'previous' (Get-ChildItem prev\*.exe).FullName
$un = Start-Process "$trialDir\unins000.exe" -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru; $un.WaitForExit(120000) | Out-Null; Start-Sleep 5
Move-Item $trialData "$trialData.prev"
SelfUpdate 'same-code' (Resolve-Path $NewSetup).Path
'التحديث الذاتي نجح من النسختين'
