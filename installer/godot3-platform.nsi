; godot3-platform Windows installer (NSIS)
; Paths come in via -D defines from scripts/build-windows-installer.sh:
;   SRC_DIR      - dir containing godot3-platform.exe + .pck
;   CREDITS_FILE - godot/CREDITS.txt (CC-BY attribution, ships with the build)
;   OUT_FILE     - output path for the setup exe
;   VERSION      - optional, defaults to "dev"

!include "MUI2.nsh"

!ifndef VERSION
    !define VERSION "dev"
!endif

Name "godot3-platform"
OutFile "${OUT_FILE}"
Unicode True

; Per-user install: no admin/UAC prompt.
InstallDir "$LOCALAPPDATA\Programs\godot3-platform"
RequestExecutionLevel user

!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

Section "Install"
    SetOutPath "$INSTDIR"
    File "${SRC_DIR}\godot3-platform.exe"
    File "${SRC_DIR}\godot3-platform.pck"
    File "${CREDITS_FILE}"

    WriteUninstaller "$INSTDIR\uninstall.exe"

    CreateDirectory "$SMPROGRAMS\godot3-platform"
    CreateShortcut "$SMPROGRAMS\godot3-platform\godot3-platform.lnk" "$INSTDIR\godot3-platform.exe"
    CreateShortcut "$SMPROGRAMS\godot3-platform\Uninstall.lnk" "$INSTDIR\uninstall.exe"

    ; Add/Remove Programs entry
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\godot3-platform" "DisplayName" "godot3-platform"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\godot3-platform" "DisplayVersion" "${VERSION}"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\godot3-platform" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\godot3-platform" "UninstallString" "$\"$INSTDIR\uninstall.exe$\""
SectionEnd

Section "Uninstall"
    Delete "$INSTDIR\godot3-platform.exe"
    Delete "$INSTDIR\godot3-platform.pck"
    Delete "$INSTDIR\CREDITS.txt"
    Delete "$INSTDIR\uninstall.exe"
    RMDir "$INSTDIR"

    Delete "$SMPROGRAMS\godot3-platform\godot3-platform.lnk"
    Delete "$SMPROGRAMS\godot3-platform\Uninstall.lnk"
    RMDir "$SMPROGRAMS\godot3-platform"

    DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\godot3-platform"
SectionEnd
