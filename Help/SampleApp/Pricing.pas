unit Pricing;

// A longer unit, so the guide can show the Bookmark Guide.  It is not in the project.

interface

uses
  System.SysUtils, System.Math;

function StandardPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function TradePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function WholesalePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function ClearancePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function SeasonalPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function MemberPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function StaffPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function ExportPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function BulkPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function PromotionalPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function ContractPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
function SamplePrice(const AListPrice: Currency; AQuantity: Integer): Currency;

implementation

function StandardPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 1.00, -2);
end;

function TradePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.95, -2);
end;

function WholesalePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.90, -2);
end;

function ClearancePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.85, -2);
end;

function SeasonalPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.80, -2);
end;

function MemberPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.75, -2);
end;

function StaffPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.70, -2);
end;

function ExportPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.65, -2);
end;

function BulkPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.60, -2);
end;

function PromotionalPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.55, -2);
end;

function ContractPrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.50, -2);
end;

function SamplePrice(const AListPrice: Currency; AQuantity: Integer): Currency;
begin
  if AQuantity <= 0 then
    Exit(0);
  Result := RoundTo(AListPrice * AQuantity * 0.45, -2);
end;

end.
