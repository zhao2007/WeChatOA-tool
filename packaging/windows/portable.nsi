; ------------------------------------------------------------------
;  公众号取图 - portable single-file launcher
;
;  Why NSIS instead of IExpress:
;    IExpress flattens every file into one temp folder, which destroys
;    Flutter's mandatory data\flutter_assets tree. NSIS File /r keeps
;    the directory structure, so the app can start directly.
;
;  Behaviour: no installer, no registry, no shortcuts, no admin.
;    First run  -> unpack to %LOCALAPPDATA%\WeChatArticleImage\<ver>
;    Later runs -> launch instantly, no re-unpack
; ------------------------------------------------------------------

Unicode true

!define APP_NAME   "公众号取图"
; 版本号由 CI 从 pubspec.yaml 读出后以 /DAPP_VER=x.y.z 传入，这里只是本地直编时的兜底。
; 解压目录带版本号，所以版本号必须随每次发版递增，否则新 exe 会复用旧文件。
!ifndef APP_VER
  !define APP_VER "1.0.0"
!endif
!define APP_EXE    "wx_article_kit.exe"
!define SRC_DIR    "..\..\build\windows\x64\runner\Release"
!define ICON_FILE  "..\..\windows\runner\resources\app_icon.ico"

Name "${APP_NAME} ${APP_VER}"
OutFile "..\..\dist\${APP_NAME}_${APP_VER}_免安装.exe"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32
Icon "${ICON_FILE}"
SilentInstall silent
AutoCloseWindow true
ShowInstDetails nevershow
BrandingText "${APP_NAME} ${APP_VER} portable"

VIProductVersion "${APP_VER}.0"
VIAddVersionKey /LANG=2052 "ProductName"     "${APP_NAME}"
VIAddVersionKey /LANG=2052 "FileDescription" "${APP_NAME} ${APP_VER} 免安装版"
VIAddVersionKey /LANG=2052 "FileVersion"     "${APP_VER}.0"
VIAddVersionKey /LANG=2052 "ProductVersion"  "${APP_VER}.0"
VIAddVersionKey /LANG=2052 "LegalCopyright"  ""

Section "App"
  StrCpy $0 "$LOCALAPPDATA\WeChatArticleImage\${APP_VER}"

  IfFileExists "$0\${APP_EXE}" 0 doExtract
    Goto doLaunch

  doExtract:
    CreateDirectory "$0"
    SetOutPath "$0"
    File /r "${SRC_DIR}\*.*"

  doLaunch:
    Exec '"$0\${APP_EXE}"'
SectionEnd
