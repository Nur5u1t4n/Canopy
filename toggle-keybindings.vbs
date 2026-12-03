Option Explicit

Dim shell, fileSystem, scriptPath, command

Set shell = CreateObject("WScript.Shell")
Set fileSystem = CreateObject("Scripting.FileSystemObject")
scriptPath = fileSystem.BuildPath( _
  fileSystem.GetParentFolderName(WScript.ScriptFullName), _
  "toggle-keybindings.ps1" _
)
command = "powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -File """ & scriptPath & """"
shell.Run command, 0, False
