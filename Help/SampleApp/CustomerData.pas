unit CustomerData;

interface

uses
  System.SysUtils, System.Classes, Vcl.ExtCtrls;

type
  TdmCustomers = class(TDataModule)
    tmrRefresh: TTimer;
    procedure tmrRefreshTimer(Sender: TObject);
  end;

var
  dmCustomers: TdmCustomers;

implementation

uses
  TextUtils, Invoices;

{%CLASSGROUP 'Vcl.Controls.TControl'}

{$R *.dfm}

procedure TdmCustomers.tmrRefreshTimer(Sender: TObject);
begin
  // TODO: reload the customer list
end;

end.
