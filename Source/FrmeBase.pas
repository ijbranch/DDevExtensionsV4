{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmeBase;

/// <summary>
/// Base frame for every DDevExtensions option page hosted on the
/// IDE's Options dialog ( <c>DDevExtOptionsPages</c> ). Provides the standard caption
/// bar plus a description panel and implements <c>ITreePageComponentEx</c>
/// so the tree-page host can manage layout.
/// </summary>
/// <remarks>
/// <see cref="TFrameBase.ReadState"/> lets an option page's DFM load past a property this IDE version does not
/// know, logging what it skipped.
/// </remarks>

{$I DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls, TreePages, GuideForms;

type
  /// <summary>
  /// Visual base class for option-page frames. Holds a client panel, a
  /// description panel with caption/description labels and a splitter bevel.
  /// </summary>
  TFrameBase = class( TGuideFrame, ITreePageComponentEx )
    /// <summary>Client panel that derived frames place their controls on.</summary>
    pnlClient: TPanel;
    /// <summary>Top panel containing the caption and description labels.</summary>
    pnlDescription: TPanel;
    /// <summary>Visual splitter between description and client area.</summary>
    bvlSplitter: TBevel;
    /// <summary>Description label below the page caption.</summary>
    lblDescription: TLabel;
    /// <summary>Page caption label.</summary>
    lblCaption: TLabel;
  private
    /// <summary>
    /// Reader error handler: a newer IDE's property or value is logged and skipped
    /// ( FrmBase.IsSkippableDfmReadError ); any other error is left to raise.
    /// </summary>
    /// <param name="Reader">The reader streaming this frame.</param>
    /// <param name="Message">The reader's error message.</param>
    /// <param name="Handled">Set to True to carry on reading.</param>
    procedure ReaderError( Reader: TReader; const Message: string; var Handled: Boolean );
    /// <summary>The description panel was resized: re-wraps the description to the new width.</summary>
    /// <param name="Sender">The description panel.</param>
    procedure DescriptionPanelResize( Sender: TObject );
    /// <summary>Wraps the description to the panel's width and makes the panel tall enough for every line: a long
    /// description, or the IDE's wider font, ran past the page's right edge on one line.</summary>
    procedure FitDescription;
    /// <summary>The frame's font changed ( the Options dialog gives it the IDE's font ): the description is
    /// wrapped again in it.</summary>
    /// <param name="Message">The font-changed message.</param>
    procedure CMFontChanged( var Message: TMessage ); message CM_FONTCHANGED;
  protected
    /// <summary>Sets the page caption shown at the top of the frame.</summary>
    /// <param name="ACaption">Text to show in the frame's caption label.</param>
    procedure SetTitle( const ACaption: string );
    /// <summary>
    /// Streams the frame's DFM with <see cref="ReaderError"/> attached to this reader only.  The handler used to
    /// be installed by patching the VMT of the RTL's shared <c>TReader</c> class for the whole IDE while the frame
    /// loaded, which also silenced DFM errors of any other form streamed in that window.
    /// </summary>
    /// <param name="Reader">The reader streaming this frame (one per inheritance level).</param>
    procedure ReadState( Reader: TReader ); override;
  public
    /// <summary>
    /// Constructs the frame (DFM reader errors are handled by <see cref="ReadState"/>) and aligns it to its host.
    /// </summary>
    /// <param name="AOwner">Owner component.</param>
    constructor Create( AOwner: TComponent ); override;
  end;

implementation

uses
  System.Math, FrmBase;

{$R *.dfm}

{ TFrameBase }

procedure TFrameBase.ReaderError( Reader: TReader; const Message: string; var Handled: Boolean );
begin
  // Only a newer IDE's property or value is skipped: anything else is left to raise ( see FrmBase ).
  Handled           := IsSkippableDfmReadError( Message );
  if Handled then
    OutputDebugString( PChar( 'DDevExtensions ' + ClassName + ': DFM entry skipped - ' + Message ) );
end;

procedure TFrameBase.ReadState( Reader: TReader );
begin
  Reader.OnError    := ReaderError;
  inherited ReadState( Reader );
end;

constructor TFrameBase.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );

  Align             := alClient;
  pnlDescription.Color := clBtnFace;
  pnlDescription.ParentBackground := True;
  lblDescription.WordWrap := True;
  pnlDescription.OnResize := DescriptionPanelResize;
  FitDescription;
end;

procedure TFrameBase.DescriptionPanelResize( Sender: TObject );
begin
  FitDescription;
end;

procedure TFrameBase.CMFontChanged( var Message: TMessage );
begin
  inherited;
  // The labels have the new font by now: inherited passes it to the children before returning
  FitDescription;
end;

procedure TFrameBase.FitDescription;
const
  cRightMargin      = 16;
  cBottomMargin     = 10;
  cMinHeight        = 49; // the panel's designed height, for a one-line description
begin
  // Still streaming: the labels and panel are not all there, and Create fits it once they are
  if ( lblDescription = nil ) or ( pnlDescription = nil ) or ( csLoading in ComponentState ) then
    Exit;
  // A wrapped, auto-sized label measures its height only when AutoSize, WordWrap, its text or its font changes, not
  // when its width is set: AutoSize goes off for the new width and on again, which wraps the text to it
  lblDescription.AutoSize := False;
  lblDescription.Width := Max( pnlDescription.ClientWidth - lblDescription.Left - cRightMargin, 1 );
  lblDescription.AutoSize := True;
  var iHeight       := Max( cMinHeight, lblDescription.Top + lblDescription.Height + cBottomMargin + bvlSplitter.Height );
  // Only a real change: setting the same height would resize, and call this, again
  if pnlDescription.Height <> iHeight then
    pnlDescription.Height := iHeight;
end;

procedure TFrameBase.SetTitle( const ACaption: string );
begin
  lblCaption.Caption := ACaption;
end;

end.

