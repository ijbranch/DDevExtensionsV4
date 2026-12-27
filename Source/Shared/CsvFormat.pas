{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit CsvFormat;

/// <summary>
/// One rule, one implementation, for every list the plug-in exports or copies: how a row is written as CSV or
/// tab-separated text, and how a CSV file is saved.  RTL only, so it is unit-testable outside the IDE.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes;

/// <summary>
/// A value as a quoted CSV field ( RFC 4180 ): in double quotes, with each double quote inside doubled.  A value a
/// spreadsheet would run as a formula ( it starts with <c>=</c>, <c>+</c>, <c>-</c> or <c>@</c> ) gets an apostrophe in
/// front: a layer named <c>+Core</c> would otherwise show as an error.  A signed number and a sign on its own ( the
/// lists' "no line" ) are no formula and stay as they are.
/// </summary>
/// <param name="Value">The field's text; it may hold commas, quotes and line breaks.</param>
/// <returns>The field, its surrounding quotes included.</returns>
function CsvField( const Value: string ): string;

/// <summary>A CSV row, every field quoted.</summary>
/// <param name="Fields">The fields in column order.</param>
/// <returns>The row, without a line break.</returns>
function CsvRow( const Fields: array of string ): string;

/// <summary>A row for the clipboard, its fields separated by tabs.  A tab or a line break inside a field becomes a
/// blank, so the row stays one row with the right number of columns.</summary>
/// <param name="Fields">The fields in column order.</param>
/// <returns>The row, without a line break.</returns>
function TsvRow( const Fields: array of string ): string;

/// <summary>Saves the rows of a CSV file as UTF-8 with a BOM: names, paths and comments are not limited to the ANSI
/// code page, and without the BOM Excel reads them as if they were.</summary>
/// <param name="FileName">The file; an existing one is replaced in one step, once the new one is complete.</param>
/// <param name="Rows">The rows, the heading row included.</param>
/// <exception cref="EFCreateError">Raised when the file cannot be created or replaced ( locked, read-only, no such folder );
/// an existing one is then unchanged.</exception>
/// <exception cref="EWriteError">Raised when the disk is full; an existing file is then unchanged.</exception>
procedure SaveCsvFile( const FileName: string; Rows: TStrings );

implementation

uses
  System.RegularExpressions, AtomicFileReplace;

/// <summary>Tells whether a spreadsheet opening a CSV file would take a value for a formula.</summary>
/// <param name="Value">The value, unquoted.</param>
/// <returns>True when it starts as a formula does and is neither a signed number nor a sign on its own.</returns>
function ReadsAsFormula( const Value: string ): Boolean;
const
  cSignOrSignedNumber = '^[+-](\d+([.,]\d+)*([eE][+-]?\d+)?)?$';
begin
  Result            := ( Value <> '' ) and CharInSet( Value[ 1 ], [ '=', '+', '-', '@' ] ) and
    not TRegEx.IsMatch( Value, cSignOrSignedNumber );
end;

function CsvField( const Value: string ): string;
begin
  Result            := Value;
  if ReadsAsFormula( Value ) then
    Result          := #39 + Result;
  Result            := '"' + StringReplace( Result, '"', '""', [ rfReplaceAll ] ) + '"';
end;

function CsvRow( const Fields: array of string ): string;
begin
  Result            := '';
  for var i := 0 to High( Fields ) do
  begin
    if i > 0 then
      Result        := Result + ',';
    Result          := Result + CsvField( Fields[ i ] );
  end;
end;

function TsvRow( const Fields: array of string ): string;
begin
  Result            := '';
  for var i := 0 to High( Fields ) do
  begin
    if i > 0 then
      Result        := Result + #9;
    Result          := Result + Fields[ i ].Replace( #13#10, ' ' ).Replace( #13, ' ' ).Replace( #10, ' ' ).Replace( #9, ' ' );
  end;
end;

procedure SaveCsvFile( const FileName: string; Rows: TStrings );
begin
  try
    WriteFileAtomically( FileName,
      procedure( TempName: string )
      begin
        Rows.SaveToFile( TempName, TEncoding.UTF8 );
      end );
  except
    // The class the exports report
    on E: EInOutError do
      raise EFCreateError.CreateFmt( '%s', [ E.Message ] );
  end;
end;

end.
