program SampleApp;

uses
  Vcl.Forms,
  MainForm in 'MainForm.pas' {frmMain},
  CustomerData in 'CustomerData.pas' {dmCustomers: TDataModule},
  Orders in 'Orders.pas',
  Invoices in 'Invoices.pas',
  TextUtils in 'TextUtils.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TdmCustomers, dmCustomers);
  Application.Run;
end.
