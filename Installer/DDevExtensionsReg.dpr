{$SetPEFlags 1} // no reloc info in EXE

program DDevExtensionsReg;

{$WEAKLINKRTTI ON}
{$RTTI EXPLICIT METHODS([]) PROPERTIES([]) FIELDS([])}

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  InstallSteps in 'InstallSteps.pas',
  AtomicFileReplace in '..\Source\Shared\AtomicFileReplace.pas',
  AppConsts in '..\Source\AppConsts.pas',
  UnitVersionInfo in '..\Source\Shared\IDE\UnitVersionInfo.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'DDevExtensions Installer';
  Application.CreateForm(TFormMain, FormMain);
  Application.Run;
end.
