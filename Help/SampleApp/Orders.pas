unit Orders;

interface

uses
  System.SysUtils, System.Classes, Invoices;

function OrdersOf(const ACustomer: string): string;
function OrderTotal(const AOrder: string): Currency;

implementation

function OrdersOf(const ACustomer: string): string;
begin
  if ACustomer = '' then
    Exit('');
  Result := ACustomer + ' 1001' + sLineBreak + ACustomer + ' 1002';
end;

function OrderTotal(const AOrder: string): Currency;
begin
  Result := Length(AOrder) * 10 + InvoiceNumber(AOrder);
end;

end.
