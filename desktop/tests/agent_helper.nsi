; The program an agent started, for installer_test.py: it has Yor's library as long as it runs, as yor-mcp.exe does
; (desktop/mcp/yor_mcp.c). It goes after two minutes if nobody ends it.
Unicode true
Target amd64-unicode
Name helper
OutFile yor-mcp.exe
RequestExecutionLevel user
SilentInstall silent
Section
  System::Call 'kernel32::CreateFileW(w"$EXEDIR\YorShell.dll", i0x80000000, i1, p0, i3, i0, p0)p.r0'
  Sleep 120000
SectionEnd
