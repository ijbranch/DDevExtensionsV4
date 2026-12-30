{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for Smart Desktop.  Idea credit: XE Plus Pack's Smart         *}
{* Desktops, by Jeremy North ( JED Software ); its table layout is Plus       *}
{* Pack's ( PP.NTAAddInOptions.SmartDesktop ).                                *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page frame for Smart Desktop, shown under Tools > Options > Third Party > DDevExtensions: the Active tick
/// box, a note with today's monitor count, and a table of desktops ( Startup, Editing, Debugging ) for 1, 2, 3 and 4
/// or more monitors.  The table is a grid panel built in code, so it sizes to the IDE's font and the page's width.
/// </summary>
unit FrmeOptionPageSmartDesktop;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  TreePages, FrmeBase, SmartDesktopCore;

type
  /// <summary>Frame implementing ITreePageComponent for the Smart Desktop options page.</summary>
  TFrameOptionPageSmartDesktop = class( TFrameBase, ITreePageComponent )
    /// <summary>Switches the feature on or off; bound to TSmartDesktopConfig.Active.</summary>
    cbxActive: TCheckBox;
    /// <summary>Today's monitor count and when a change takes effect.</summary>
    lblNote: TLabel;
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).</summary>
    FConfig: TObject;
    /// <summary>The table: a caption row, then one row per monitor count.</summary>
    FGrid: TGridPanel;
    /// <summary>One drop-down per row and kind; item 0 is "Delphi's own" ( no choice ).</summary>
    FCombos: array[ TMonitorRow, TDesktopKind ] of TComboBox;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TSmartDesktopConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSmartDesktopConfig.</exception>
    function Config: TObject;
    /// <summary>Makes a label in the table's next cell.</summary>
    /// <param name="ACaption">Its text.</param>
    /// <returns>The label, owned by the frame.</returns>
    function AddCellLabel( const ACaption: string ): TLabel;
    /// <summary>Makes the table, unless made already.</summary>
    procedure BuildGrid;
  public
    /// <summary>Receives the TSmartDesktopConfig instance to edit.</summary>
    /// <param name="UserData">A TSmartDesktopConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the page: the tick box, the note and each drop-down, listing the desktops
    /// in the IDE's folder now.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSmartDesktopConfig.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The IDE's desktop folder cannot be listed.</exception>
    procedure LoadData;
    /// <summary>Saves the page into the configuration.  The desktops change the next time Delphi starts.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSmartDesktopConfig, or saves before it loaded.
    /// </exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.Math,
  SmartDesktop;

{$R *.dfm}

const
  /// <summary>Item 0 of every drop-down: no choice, Delphi keeps its own.</summary>
  cDelphisOwn       = '(Delphi''s own)';
  /// <summary>The column captions, one per kind.</summary>
  cKindCaptions: array[ TDesktopKind ] of string = ( 'Startup (Welcome Page)', 'Editing', 'Debugging' );

/// <summary>The caption of a monitor-count row.</summary>
/// <param name="ARow">The row.</param>
/// <param name="ANow">True for the row that serves this computer now, marked as such.</param>
/// <returns>Such as <c>2 monitors</c> or <c>4 or more (now)</c>.</returns>
function RowCaption( const ARow: TMonitorRow; const ANow: Boolean ): string;
begin
  if ARow = 1 then
    Result          := '1 monitor'
  else if ARow = cMaxMonitorRow then
    Result          := Format( '%d or more', [ ARow ] )
  else
    Result          := Format( '%d monitors', [ ARow ] );
  if ANow then
    Result          := Result + ' (now)';
end;

{ TFrameOptionPageSmartDesktop }

function TFrameOptionPageSmartDesktop.Config: TObject;
begin
  if FConfig is not TSmartDesktopConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageSmartDesktop: no TSmartDesktopConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageSmartDesktop.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
end;

function TFrameOptionPageSmartDesktop.AddCellLabel( const ACaption: string ): TLabel;
begin
  Result            := TLabel.Create( Self );
  Result.Caption    := ACaption;
  Result.AutoSize   := True;
  // Neither top nor bottom: the grid centres it in its row, level with the drop-downs
  Result.Anchors    := [ akLeft ];
  Result.Parent     := FGrid;
end;

procedure TFrameOptionPageSmartDesktop.BuildGrid;
begin
  if FGrid <> nil then
    Exit;
  FGrid             := TGridPanel.Create( Self );
  FGrid.BevelOuter  := bvNone;
  FGrid.AlignWithMargins := True;
  FGrid.Margins.SetBounds( 8, 8, 8, 0 );
  FGrid.Align       := alClient;
  FGrid.ShowCaption := False;
  FGrid.ParentBackground := True;
  FGrid.Parent      := pnlClient;
  FGrid.ColumnCollection.BeginUpdate;
  FGrid.RowCollection.BeginUpdate;
  try
    FGrid.ColumnCollection.Clear;
    FGrid.RowCollection.Clear;
    // The row captions take what they need; the three desktop columns share the rest
    FGrid.ColumnCollection.Add.SizeStyle := ssAuto;
    for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
    begin
      var oColumn   := FGrid.ColumnCollection.Add;
      oColumn.SizeStyle := ssPercent;
      oColumn.Value := 100 / ( Ord( High( TDesktopKind ) ) + 1 );
    end;
    // Every row as tall as its tallest control, so the IDE's font sets the height
    for var iRow := 0 to cMaxMonitorRow do
      FGrid.RowCollection.Add.SizeStyle := ssAuto;
  finally
    FGrid.RowCollection.EndUpdate;
    FGrid.ColumnCollection.EndUpdate;
  end;

  // The controls fill the cells in order, row by row
  AddCellLabel( '' );
  for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
    AddCellLabel( cKindCaptions[ eKind ] ).AlignWithMargins := True;
  for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
  begin
    var oRowLabel   := AddCellLabel( RowCaption( iRow, False ) );
    oRowLabel.AlignWithMargins := True;
    oRowLabel.Margins.Right := 12;
    oRowLabel.Tag   := iRow;
    for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
    begin
      var oCombo    := TComboBox.Create( Self );
      oCombo.Style  := csDropDownList;
      oCombo.AlignWithMargins := True;
      oCombo.Margins.SetBounds( 3, 3, 3, 3 );
      // Stretched across its cell, centred in its row
      oCombo.Anchors := [ akLeft, akRight ];
      oCombo.Parent := FGrid;
      FCombos[ iRow, eKind ] := oCombo;
    end;
  end;
end;

procedure TFrameOptionPageSmartDesktop.LoadData;
begin
  var oConfig       := TSmartDesktopConfig( Config );
  cbxActive.Checked := oConfig.Active;
  BuildGrid;

  // As the start-up write takes it: a 0 from a remote or headless session is one
  var iCount        := Max( 1, Screen.MonitorCount );
  var sMonitors     := 'monitors';
  if iCount = 1 then
    sMonitors       := 'monitor';
  lblNote.Caption   := Format( 'This computer has %d %s now.  Changes take effect the next time Delphi starts; a ' +
    'desktop left as %s, or one since deleted, leaves the desktop already set, which may be one chosen here ' +
    'before.', [ iCount, sMonitors, cDelphisOwn ] );
  // Today's row marked in its caption, not in bold: a font of its own would stop the label following the IDE's
  for var iIndex := 0 to FGrid.ControlCount - 1 do
    if ( FGrid.Controls[ iIndex ] is TLabel ) and ( FGrid.Controls[ iIndex ].Tag > 0 ) then
    begin
      var iRow      := FGrid.Controls[ iIndex ].Tag;
      TLabel( FGrid.Controls[ iIndex ] ).Caption := RowCaption( iRow, iRow = TSmartDesktopSettings.RowFor( iCount ) );
    end;

  var oSettings     := TSmartDesktopSettings.Create;
  try
    oSettings.LoadChoices( oConfig.Desktops );
    var saAvailable := TSmartDesktopSettings.DesktopsIn( DesktopFolder );
    for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
      for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
      begin
        var oCombo  := FCombos[ iRow, eKind ];
        oCombo.Items.BeginUpdate;
        try
          oCombo.Items.Clear;
          oCombo.Items.Add( cDelphisOwn );
          oCombo.Items.AddStrings( saAvailable );
          var sChoice := oSettings.Choice[ iRow, eKind ];
          // A choice whose desktop has since been deleted stays listed, so saving the page does not lose it
          if ( sChoice <> '' ) and ( oCombo.Items.IndexOf( sChoice ) < 0 ) then
            oCombo.Items.Add( sChoice );
        finally
          oCombo.Items.EndUpdate;
        end;
        if oSettings.Choice[ iRow, eKind ] = '' then
          oCombo.ItemIndex := 0
        else
          oCombo.ItemIndex := oCombo.Items.IndexOf( oSettings.Choice[ iRow, eKind ] );
      end;
  finally
    oSettings.Free;
  end;
end;

procedure TFrameOptionPageSmartDesktop.SaveData;
begin
  var oConfig       := TSmartDesktopConfig( Config );
  // Saving a table never loaded would clear every choice
  if FGrid = nil then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageSmartDesktop: SaveData before LoadData' );
  var oSettings     := TSmartDesktopSettings.Create;
  try
    for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
      for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
      begin
        var oCombo  := FCombos[ iRow, eKind ];
        if oCombo.ItemIndex <= 0 then
          oSettings.Choice[ iRow, eKind ] := ''
        else
          oSettings.Choice[ iRow, eKind ] := oCombo.Items[ oCombo.ItemIndex ];
      end;
    oConfig.Active  := cbxActive.Checked;
    oSettings.SaveChoices( oConfig.Desktops );
  finally
    oSettings.Free;
  end;
  oConfig.Save;
end;

procedure TFrameOptionPageSmartDesktop.Selected;
begin
end;

procedure TFrameOptionPageSmartDesktop.Unselected;
begin
end;

end.
