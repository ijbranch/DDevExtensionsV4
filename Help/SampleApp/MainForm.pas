unit MainForm;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Math, System.StrUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TfrmMain = class(TForm)
    pnlTop: TPanel;
    lblCustomer: TLabel;
    edtCustomer: TEdit;
    btnFind: TButton;
    btnInvoice: TButton;
    lstOrders: TListBox;
    procedure btnFindClick(Sender: TObject);
    procedure btnInvoiceClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    function OrderCount: Integer;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  Orders, Invoices, TextUtils;

{$R *.dfm}

procedure TfrmMain.FormCreate(Sender: TObject);
begin
end;

procedure TfrmMain.btnFindClick(Sender: TObject);
begin
  // TODO: search by post code as well
  lstOrders.Items.Text := OrdersOf(CleanName(edtCustomer.Text));
end;

procedure TfrmMain.btnInvoiceClick(Sender: TObject);
begin
  // FIXME: asks nothing before it prints
  if lstOrders.ItemIndex < 0 then
    Exit;
  ShowMessage(InvoiceText(lstOrders.Items[lstOrders.ItemIndex]));
end;

function TfrmMain.OrderCount: Integer;
begin
  Result := lstOrders.Count;
  Exit;
  Result := -1;
end;

end.
