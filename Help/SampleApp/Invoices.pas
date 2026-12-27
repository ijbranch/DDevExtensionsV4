unit Invoices;

interface

uses
  System.SysUtils;

function InvoiceText(const AOrder: string): string;
function InvoiceNumber(const AOrder: string): Integer;

implementation

uses
  Orders;

function InvoiceNumber(const AOrder: string): Integer;
begin
  Result := 5000 + Length(AOrder);
end;

function InvoiceText(const AOrder: string): string;
begin
  Result := Format('Invoice %d for %s: %m', [InvoiceNumber(AOrder), AOrder, OrderTotal(AOrder)]);
end;

end.
