# SAEF server extensions

## saef_aar (after action report)
A .NET NativeAOT extension, `saef_aar_x64.dll`, that the after action report recorder (`saef_aar`) writes
through on the dedicated server. Without it the recorder writes to the RPT instead, so it is optional.

Commands (from `"saef_aar" callExtension [command, [args]]`): `version`, `open <session>`,
`write <json line>`, `attendance <json>`, `close`. Each returns `OK...` or `ERROR|<reason>`.

- `open` starts `<session>.aar.jsonl` (flushed every write, so a crash keeps what was recorded).
- `attendance` replaces `<session>.attendance.json` (written to a temporary file, then moved).
- `close` gzips the replay to `<session>.aar.jsonl.gz` and deletes the raw file.

Files go to `%SAEF_AAR_FOLDER%` when that environment variable is set, otherwise the `aar` folder under the
server's working directory.

### Build (Windows)
NativeAOT can't cross-compile to Windows, so build on a Windows machine with the .NET 10 SDK or newer and the
"Desktop development with C++" workload (the native linker):

```
extensions\build.cmd
```

It publishes `saef_aar_x64.dll` and copies it to `..\mods\@saef_aar_server`. Copy that folder to the server and
add `-serverMod=@saef_aar_server` to the server's command line. BattlEye needs the DLL whitelisted only if
it runs on clients; this one is server only.

### Tests
```
dotnet test extensions\SaefAar.Tests
```
