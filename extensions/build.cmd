@echo off
rem Builds the after action report extension (saef_aar_x64.dll, NativeAOT) into the server-only mod @saef_aar_server.
rem Needs the .NET SDK (10 or later) and the Visual Studio C++ build tools (NativeAOT links with them).
rem Usage: extensions\build.cmd [mod folder]   (default: ..\mods\@saef_aar_server next to this repo)
setlocal
set "MOD=%~1"
if "%MOD%"=="" set "MOD=%~dp0..\..\mods\@saef_aar_server"
dotnet publish "%~dp0SaefAar\SaefAar.csproj" -c Release -r win-x64 -o "%~dp0SaefAar\bin\publish" || exit /b 1
if not exist "%MOD%" mkdir "%MOD%"
copy /y "%~dp0SaefAar\bin\publish\saef_aar_x64.dll" "%MOD%\saef_aar_x64.dll" >nul || exit /b 1
echo saef_aar_x64.dll copied to %MOD%
