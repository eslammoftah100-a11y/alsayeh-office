; مثبّت «السايح» لويندوز: لنفس المستخدم، بلا صلاحيات مسؤول.
#define AppName "السايح تجريبية"
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{3A9D2F71-8C44-4B1E-A0D6-5E2B9C7F4A13}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Eslam Moftah
DefaultDirName={localappdata}\Programs\AlsayehTrial
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
OutputDir=..\build\installer
OutputBaseFilename=alsayeh-setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\alsayeh_office.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

#if FileExists(CompilerPath + "Languages\Arabic.isl")
[Languages]
Name: "ar"; MessagesFile: "compiler:Languages\Arabic.isl"
#endif

[Tasks]
Name: "desktopicon"; Description: "اختصار على سطح المكتب"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\alsayeh_office.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\alsayeh_office.exe"; Tasks: desktopicon

[Run]
; بلا skipifsilent: التحديث من داخل التطبيق يثبّت بصمت ثم يفتحه من جديد.
Filename: "{app}\alsayeh_office.exe"; Description: "تشغيل السايح التجريبية"; Flags: nowait postinstall
