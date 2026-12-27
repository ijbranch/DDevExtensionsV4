{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestChildProcessJobDUnitX;

/// <summary>Tests of <c>ChildProcessJob</c>: the one way the Console and Parallel Build start a child process.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Starting a child inside a kill-on-close job.</summary>
  [ TestFixture ]
  TTestChildProcessJob = class
  public
    /// <summary>Proves the child is given only the handles it is started with: a pipe of ours that is inheritable
    /// reports no writer left once we close our end, while the child is still running.  Parallel Build's own copy
    /// passed every inheritable handle of the IDE to MSBuild, which kept another build's pipe open.</summary>
    [ Test ]
    procedure Child_InheritsOnlyItsOwnHandles;
    /// <summary>Proves closing the job ends the child, so a cancelled build or a closed console leaves nothing
    /// running.</summary>
    [ Test ]
    procedure ClosingJob_EndsChild;
    /// <summary>Proves a program that does not exist is reported as <c>EChildProcessError</c> naming
    /// <c>CreateProcess</c> with Windows error 2, the two things the Console and Parallel Build report.</summary>
    [ Test ]
    procedure MissingProgram_RaisesWithError;
    /// <summary>Proves a process stops counting as running once it has an exit code, although it can still be opened:
    /// the state the console host is in for a moment after its shell ends, when Windows refuses its name with "access
    /// denied" and the Console took it for a program left behind.  Our handle keeps the ended process there, so the
    /// moment does not have to be hit.</summary>
    [ Test ]
    procedure IsRunning_EndedButStillOpen_False;
    /// <summary>Proves a process that may not be opened counts as running: the Console must still report such a
    /// program.  The child's own access list is emptied, so Windows refuses us as it refuses the IDE an elevated
    /// program, whatever rights the suite runs with.</summary>
    [ Test ]
    procedure IsRunning_MayNotBeOpened_True;
    /// <summary>Proves an id no process has is not running: Windows' answer for a process that has gone.</summary>
    [ Test ]
    procedure IsRunning_NoSuchProcess_False;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, ChildProcessJob;

/// <summary>A command line that keeps a child running for about thirty seconds.</summary>
/// <returns>The command line.</returns>
function LongRunningCommand: string;
begin
  var naFolder      : array[ 0..MAX_PATH ] of Char;
  Assert.IsTrue( GetSystemDirectory( naFolder, Length( naFolder ) ) > 0, 'GetSystemDirectory' );
  Result            := Format( '"%s" /c ping -n 30 127.0.0.1', [ TPath.Combine( string( naFolder ), 'cmd.exe' ) ] );
end;

/// <summary>A handle on <c>NUL</c> the child can write to.</summary>
/// <returns>The handle; the caller closes it.</returns>
function OpenNul: THandle;
begin
  Result            := CreateFile( 'NUL', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0 );
  Assert.AreNotEqual( INVALID_HANDLE_VALUE, Result, 'NUL could not be opened' );
end;

procedure TTestChildProcessJob.Child_InheritsOnlyItsOwnHandles;
begin
  var rSecurity     := Default( TSecurityAttributes );
  rSecurity.nLength := SizeOf( rSecurity );
  rSecurity.bInheritHandle := True;
  var hRead         : THandle := 0;
  var hWrite        : THandle := 0;
  Assert.IsTrue( CreatePipe( hRead, hWrite, @rSecurity, 0 ), 'CreatePipe' );
  var hNul          := OpenNul;
  try
    var rChild      := StartChildInJob( LongRunningCommand, '', '', 0, hNul, hNul );
    try
      CloseHandle( hWrite );
      hWrite        := 0;
      Assert.AreEqual<DWORD>( WAIT_TIMEOUT, WaitForSingleObject( rChild.Process, 0 ), 'The child is still running' );
      var iAvailable: DWORD := 0;
      var bPeeked   := PeekNamedPipe( hRead, nil, 0, nil, @iAvailable, nil );
      var iError    := GetLastError;
      Assert.IsFalse( bPeeked, 'A writer is still open' );
      Assert.AreEqual<DWORD>( ERROR_BROKEN_PIPE, iError, 'The pipe reports no writer left' );
    finally
      CloseHandle( rChild.Job );
      CloseHandle( rChild.Process );
    end;
  finally
    CloseHandle( hNul );
    if hWrite <> 0 then CloseHandle( hWrite );
    CloseHandle( hRead );
  end;
end;

procedure TTestChildProcessJob.ClosingJob_EndsChild;
begin
  var hNul          := OpenNul;
  try
    var rChild      := StartChildInJob( LongRunningCommand, '', '', 0, hNul, hNul );
    try
      Assert.AreEqual<DWORD>( WAIT_TIMEOUT, WaitForSingleObject( rChild.Process, 0 ), 'The child started' );
      CloseHandle( rChild.Job );
      rChild.Job    := 0;
      Assert.AreEqual<DWORD>( WAIT_OBJECT_0, WaitForSingleObject( rChild.Process, 5000 ), 'The child ended' );
    finally
      // A failed first check still ends the child
      if rChild.Job <> 0 then CloseHandle( rChild.Job );
      CloseHandle( rChild.Process );
    end;
  finally
    CloseHandle( hNul );
  end;
end;

procedure TTestChildProcessJob.MissingProgram_RaisesWithError;
begin
  var hNul          := OpenNul;
  try
    var sMessage    := '';
    var iError      : DWORD := 0;
    try
      StartChildInJob( '"' + TPath.Combine( TPath.GetTempPath, 'NoSuchProgram' + TGUID.NewGuid.ToString + '.exe' ) + '"',
        '', '', 0, hNul, hNul );
    except
      on E: EChildProcessError do
      begin
        sMessage    := E.Message;
        iError      := E.ErrorCode;
      end;
    end;
    Assert.StartsWith( 'CreateProcess failed', sMessage, False );
    Assert.AreEqual<DWORD>( ERROR_FILE_NOT_FOUND, iError );
  finally
    CloseHandle( hNul );
  end;
end;

procedure TTestChildProcessJob.IsRunning_EndedButStillOpen_False;
begin
  var hNul          := OpenNul;
  try
    var rChild      := StartChildInJob( LongRunningCommand, '', '', 0, hNul, hNul );
    try
      var iChild    := GetProcessId( rChild.Process );
      Assert.IsTrue( ProcessIsRunning( iChild ), 'A running child' );
      Assert.IsTrue( TerminateJobObject( rChild.Job, 0 ), 'TerminateJobObject' );
      Assert.AreEqual<DWORD>( WAIT_OBJECT_0, WaitForSingleObject( rChild.Process, 5000 ), 'The child ended' );
      var hStillThere := OpenProcess( SYNCHRONIZE, False, iChild );
      Assert.AreNotEqual<THandle>( 0, hStillThere, 'The ended child can still be opened' );
      CloseHandle( hStillThere );
      Assert.IsFalse( ProcessIsRunning( iChild ), 'An ended child' );
    finally
      CloseHandle( rChild.Job );
      CloseHandle( rChild.Process );
    end;
  finally
    CloseHandle( hNul );
  end;
end;

procedure TTestChildProcessJob.IsRunning_MayNotBeOpened_True;
const
  /// <summary>The right <c>ProcessIsRunning</c> asks for ( not declared by Winapi.Windows ).</summary>
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  /// <summary>The only revision of an access list ( not declared by Winapi.Windows ).</summary>
  ACL_REVISION      = 2;
begin
  var hNul          := OpenNul;
  try
    var rChild      := StartChildInJob( LongRunningCommand, '', '', 0, hNul, hNul );
    try
      // An access list with no entry in it lets nobody in ( none at all would let everybody in )
      var rAcl      := Default( TACL );
      Assert.IsTrue( InitializeAcl( rAcl, SizeOf( rAcl ), ACL_REVISION ), 'InitializeAcl' );
      var rDescriptor := Default( TSecurityDescriptor );
      Assert.IsTrue( InitializeSecurityDescriptor( @rDescriptor, SECURITY_DESCRIPTOR_REVISION ), 'InitializeSecurityDescriptor' );
      Assert.IsTrue( SetSecurityDescriptorDacl( @rDescriptor, True, @rAcl, False ), 'SetSecurityDescriptorDacl' );
      Assert.IsTrue( SetKernelObjectSecurity( rChild.Process, DACL_SECURITY_INFORMATION, @rDescriptor ),
        'SetKernelObjectSecurity' );
      var iChild    := GetProcessId( rChild.Process );
      var hChild    := OpenProcess( PROCESS_QUERY_LIMITED_INFORMATION, False, iChild );
      var iError    := GetLastError;
      if hChild <> 0 then CloseHandle( hChild );
      Assert.AreEqual<THandle>( 0, hChild, 'The child could be opened' );
      Assert.AreEqual<DWORD>( ERROR_ACCESS_DENIED, iError, 'Windows refuses the child' );
      Assert.IsTrue( ProcessIsRunning( iChild ) );
    finally
      CloseHandle( rChild.Job );
      CloseHandle( rChild.Process );
    end;
  finally
    CloseHandle( hNul );
  end;
end;

procedure TTestChildProcessJob.IsRunning_NoSuchProcess_False;
const
  /// <summary>An id far above any Windows gives out.</summary>
  cNoProcess        = DWORD( $FFFFFFF0 );
begin
  Assert.IsFalse( ProcessIsRunning( cNoProcess ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestChildProcessJob );

end.
