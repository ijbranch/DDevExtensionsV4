unit TextUtils;

interface

uses
  System.SysUtils, System.Classes, System.DateUtils;

function CleanName(const AName: string): string;
function Shout(const AText: string): string;

implementation

function CleanName(const AName: string): string;
begin
  Result := Trim(AName);
end;

// Nothing calls this
function Shout(const AText: string): string;
begin
  // HACK: upper case only works for plain letters
  Result := UpperCase(AText) + '!';
end;

end.
