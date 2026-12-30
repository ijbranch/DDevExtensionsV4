#Requires -PSEdition Desktop
# Windows PowerShell 5.1 on purpose: every Windows has it, and this runs in every build, also on a PC without pwsh.
<#
.SYNOPSIS
  Lets a DDevExtensions DLL built with Delphi 13.2 load into an older Delphi 13.  Runs after every link ( PostBuildEvent
  in D_D130\DDevExtensions.dproj ).
.DESCRIPTION
  A DLL that uses ToolsAPI calls the start-up and shut-down routine of every IDE unit behind it, and the compiler
  imports those by name.  A unit that a Delphi update added to designide370.bpl is then missing in an older IDE, and
  Windows refuses the whole DLL ( "Entry Point Not Found", issue 1 of the public repository: IDEEditorControlBridge ).
  Our code uses nothing of these units, and in a package such a routine only counts its users: the IDE has started the
  units itself.  So their two names in the import table are changed to those of ToolsAPI, which is counted once more
  at the start and once less at the end.
.PARAMETER Dll
  The DLL to change.  A second run changes nothing.  Exit code 1 when the DLL is not as expected.
#>
param( [Parameter( Mandatory )] [string] $Dll )
$ErrorActionPreference = 'Stop'

# The units Delphi 13.0 does not have, or is not known to have
$Units = 'Ideeditorcontrolbridge', 'Componentdesignerformparser'
$Routines = 'initialization', 'Finalization'

function Get-MangledName( [string] $Unit, [string] $Routine, [bool] $Is64 ) {
  if ( $Is64 ) { return '_ZN{0}{1}{2}{3}Ev' -f $Unit.Length, $Unit, $Routine.Length, $Routine }
  return '@{0}@{1}$qqrv' -f $Unit, $Routine
}

try {
  $Path = ( Resolve-Path -LiteralPath $Dll ).ProviderPath
  $Latin1 = [Text.Encoding]::GetEncoding( 28591 )
  $Bytes = [IO.File]::ReadAllBytes( $Path )
  $Machine = [BitConverter]::ToUInt16( $Bytes, [BitConverter]::ToInt32( $Bytes, 0x3C ) + 4 )
  if ( $Machine -notin 0x14C, 0x8664 ) { throw "$Path is no 32-bit or 64-bit x86 DLL" }
  $Is64 = $Machine -eq 0x8664
  $Text = $Latin1.GetString( $Bytes )
  $Changed = 0
  foreach ( $Routine in $Routines ) {
    $NewName = Get-MangledName 'Toolsapi' $Routine $Is64
    if ( $Text.IndexOf( "$NewName`0", [StringComparison]::Ordinal ) -lt 0 ) { throw "$Path does not import $NewName" }
    foreach ( $Unit in $Units ) {
      $OldName = Get-MangledName $Unit $Routine $Is64
      $At = $Text.IndexOf( "$OldName`0", [StringComparison]::Ordinal )
      if ( $At -lt 0 ) { continue }
      if ( $Text.IndexOf( $OldName, $At + 1, [StringComparison]::Ordinal ) -ge 0 ) { throw "$Path holds $OldName more than once" }
      $New = $Latin1.GetBytes( $NewName.PadRight( $OldName.Length, [char] 0 ) )
      if ( $New.Length -ne $OldName.Length ) { throw "$NewName is longer than $OldName" }
      [Array]::Copy( $New, 0, $Bytes, $At, $New.Length )
      $Changed++
    }
  }
  if ( $Changed % 2 ) { throw "$Path imports a start-up routine without its shut-down routine" }
  if ( $Changed ) { [IO.File]::WriteAllBytes( $Path, $Bytes ) }
  Write-Host ( '{0}: {1} imports changed for older Delphi 13 versions' -f ( Split-Path -Leaf $Path ), $Changed )
  exit 0
}
catch {
  # The form MSBuild shows as an error of the build
  Write-Host "Set-OlderIdeImports : error : $( $_.Exception.Message )"
  exit 1
}
