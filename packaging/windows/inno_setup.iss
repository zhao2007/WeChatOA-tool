; =====================================================================
;  公众号取图 · Windows 安装包脚本（Inno Setup 6）
;  编译：ISCC.exe packaging\windows\inno_setup.iss
;  产物：packaging\windows\output\公众号取图_Setup_1.0.0.exe
;  注意：本文件需以 UTF-8 with BOM 保存，否则中文会乱码
; =====================================================================

#define MyAppName "公众号取图"
#define MyAppNameEn "WxArticleKit"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "寇豆码"
#define MyAppExeName "wx_article_kit.exe"
#define BuildDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{8E4C1F52-2B7A-4C1E-9A6D-5F3B2C7D9E10}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppComment=解析微信公众号文章，提取封面与正文图片，导出原文 HTML
DefaultDirName={autopf}\{#MyAppNameEn}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=output
OutputBaseFilename=公众号取图_Setup_{#MyAppVersion}
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
UninstallDisplayName={#MyAppName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
MinVersion=10.0
CloseApplications=yes
RestartApplications=no
DisableWelcomePage=no

[Languages]
Name: "chinesesimp"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加任务："; Flags: unchecked

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "立即启动 {#MyAppName}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; 只清理安装目录内的运行产物，用户数据（%APPDATA%）保留
Type: filesandordirs; Name: "{app}\data"

[Messages]
chinesesimp.WelcomeLabel2=即将把 [name/ver] 安装到你的电脑。%n%n解析与历史记录全部保存在本机，安装程序不会收集任何数据。
