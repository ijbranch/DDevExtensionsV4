@echo off
SETLOCAL

:: Builds everything a release needs ( CompileInterceptor, the installer and both Delphi 13 DLLs ) and packs it.
:: It stops at the first step that fails, packs nothing then, and returns exit code 1: a package never holds a file
:: that this run did not build.  "build.bat clean" only deletes the intermediate files.

SET EXITCODE=1
SET curdir=%CD%
cd /d "%~dp0."

SET InterceptorDir=%~dp0CompileInterceptor
SET LINKMAPFILE=Tools\LinkMapFile\linkmapfile.exe

:: Delete the intermediate files, so every unit is compiled again
del /Q /S D_D130\lib\*.dcu >NUL 2>&1
del /Q /S "%InterceptorDir%\lib\*.dcu" >NUL 2>&1
if "%~1" == "clean" (
  SET EXITCODE=0
  goto Leave
)

:: The version is in Source\version.inc ( and in both .dproj files, which write it into the DLLs ).
SET version=
for /f "tokens=2 delims='" %%V in ('findstr /c:"VersionNumber = " "%~dp0Source\version.inc"') do SET version=%%V
if not defined version (
  echo ERROR: no VersionNumber in Source\version.inc.
  goto Failed
)
SET ReleaseDir=%~dp0Release\%version%
echo Version    : %version%

:: V4 supports Delphi 13 and later only, so an older Delphi does not do ( V3: tag v3.28.47 )
SET RSVARS=C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat
if not exist "%RSVARS%" goto NoDelphi
call "%RSVARS%"

:: Every msbuild call names its platform: without it msbuild takes the project's own default.

:: CompileInterceptor FIRST: the DDevExtensions project copies its DLL into bin\ from a PreBuildEvent.
call :BuildInterceptor Win32 CompileInterceptorW
if ERRORLEVEL 1 goto Failed
call :BuildInterceptor Win64 CompileInterceptorWx64
if ERRORLEVEL 1 goto Failed

:: The installer is built Win32 deliberately: it reads the IDE's RootDir from
:: HKLM\Software\Embarcadero\BDS\<n>, which RAD Studio writes into the 32-bit registry
:: view (WOW6432Node). A 64-bit installer sees the empty native view there and has to
:: fall back to the per-user HKCU copy, so it detects fewer IDEs than a 32-bit one does.
call :BuildProject Installer DDevExtensionsReg.dproj Win32
if ERRORLEVEL 1 goto Failed
del bin\DDevExtensionsReg.map bin\DDevExtensionsReg.drc >NUL 2>&1

:: One DLL for each IDE ( bin\bds.exe and bin64\bds.exe )
call :BuildPlugin Win32 DDevExtensionsD130
if ERRORLEVEL 1 goto Failed
call :BuildPlugin Win64 DDevExtensionsD130x64
if ERRORLEVEL 1 goto Failed

echo DDevExtensions Version %version%>bin\Version.txt

echo.
echo === Package ================================
:: Windows' own tar.exe writes the zip: in Windows 10 since version 1803, Windows 11 and Windows Server 2019.  By its full
:: path: the tar of Git or Cygwin, which may come first on the PATH, cannot write one.
SET TAR=%SystemRoot%\System32\tar.exe
if not exist "%TAR%" (
  echo   SKIPPED - this Windows has no tar.exe: it came with Windows 10 version 1803.  The files are in bin.
  goto Done
)
if not exist "%ReleaseDir%" md "%ReleaseDir%"
SET PACKAGE=%ReleaseDir%\DDevExtensions-%version%.zip
if exist "%PACKAGE%" del "%PACKAGE%"
if exist "%PACKAGE%" (
  echo   *** could not replace "%PACKAGE%"
  goto Failed
)
cd bin
:: By name: bin can hold other files.  The installer installs the help file that lies beside it, under this name.
copy /Y "..\Help\User Guide.chm" "DDevExtensions-User-Guide.chm" >NUL
if ERRORLEVEL 1 (
  cd ..
  echo   *** could not copy the user guide
  goto Failed
)
:: The licence goes with the DLLs, and in the public repository the notices of the third-party code
SET LICENCES=LICENSE
if exist "..\THIRD-PARTY-NOTICES.txt" SET LICENCES=%LICENCES% THIRD-PARTY-NOTICES.txt
"%TAR%" -a -c -f "%PACKAGE%" DDevExtensionsReg.exe DDevExtensionsD130.dll DDevExtensionsD130x64.dll CompileInterceptorW.dll CompileInterceptorWx64.dll Version.txt DDevExtensions-User-Guide.chm -C .. %LICENCES%
if not "%ERRORLEVEL%" == "0" (
  cd ..
  del "%PACKAGE%" >NUL 2>&1
  echo   *** PACKAGING FAILED
  goto Failed
)
cd ..

:Done
echo.
echo *** BUILD SUCCEEDED
SET EXITCODE=0
goto Leave

:NoDelphi
echo ERROR: Delphi 13 is not installed: no "%RSVARS%"

:Failed
echo.
echo *** BUILD FAILED - nothing was packed, see the message above.
goto Leave

:: ----------------------------------------------------------------------------------------
:: :BuildProject  %1 project folder  %2 project file  %3 platform.  Returns 1 when it fails.
:: ----------------------------------------------------------------------------------------
:BuildProject
echo.
echo === %~2 %~3 ==============================
if not exist "%~1\%~2" (
  echo   *** there is no "%~1\%~2"
  exit /b 1
)
pushd "%~1"
msbuild /nologo /t:Build /p:Config=Release /p:Platform=%~3 "%~2"
if ERRORLEVEL 1 (
  popd
  echo   *** COMPILE FAILED for %~2 %~3
  exit /b 1
)
popd
exit /b 0

:: ----------------------------------------------------------------------------------------
:: :BuildInterceptor %1 platform  %2 output DLL name (without extension).  Returns 1 when it fails.
:: Builds the helper DLL that DDevExtensions injects into the IDE. One build serves every
:: Delphi version - it resolves the IDE DLLs by name at run time - but it does need one
:: build per BITNESS, because it is loaded into the IDE's own process.
:: ----------------------------------------------------------------------------------------
:BuildInterceptor
call :BuildProject "%InterceptorDir%\Source" CompileInterceptorW.dproj %~1
if ERRORLEVEL 1 exit /b 1
:: The plug-in DLL and its interceptor ship side by side, so put the fresh build where the
:: installer picks it up. The PreBuildEvent in the .dproj files does the same for an IDE build.
if not exist bin md bin
copy /Y "%InterceptorDir%\Bin\%~2.dll" bin\ >NUL
if ERRORLEVEL 1 (
  echo   *** could not copy %~2.dll into bin
  exit /b 1
)
del "%InterceptorDir%\Bin\%~2.map" "%InterceptorDir%\Bin\CompileInterceptorW.drc" >NUL 2>&1
exit /b 0

:: ----------------------------------------------------------------------------------------
:: :BuildPlugin  %1 platform  %2 output DLL name (without extension).  Returns 1 when it fails.
:: ----------------------------------------------------------------------------------------
:BuildPlugin
call :BuildProject D_D130 DDevExtensions.dproj %~1
if ERRORLEVEL 1 exit /b 1
if exist "%LINKMAPFILE%" (
  "%LINKMAPFILE%" bin\%~2.dll
  if ERRORLEVEL 1 (
    echo   *** linkmapfile failed for %~2.dll
    exit /b 1
  )
)
del bin\%~2.map bin\DDevExtensions.drc >NUL 2>&1
exit /b 0

:Leave
cd /d "%curdir%"
:: One line: %EXITCODE% is read before ENDLOCAL forgets it
ENDLOCAL & exit /b %EXITCODE%
