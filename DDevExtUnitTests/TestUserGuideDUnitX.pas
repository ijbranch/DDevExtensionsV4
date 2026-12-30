{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for the user guide: the menu item, the installer and the public download must agree on its place, and
/// every window's F1 page must be a page of the guide.  Nothing else would notice when they do not.
/// </summary>
unit TestUserGuideDUnitX;

interface

uses
  Winapi.Windows, DUnitX.TestFramework;

type
  /// <summary>Where the user guide is looked for, and the page each window opens it at.</summary>
  [ TestFixture ]
  TTestUserGuide = class
  public
    /// <summary>Proves the guide is looked for beside the plug-in, where the installer puts it.</summary>
    [ Test ]
    procedure Guide_IsBesideThePlugin;
    /// <summary>Proves the viewer gets the file and the page as one quoted parameter: a user folder with a space in it
    /// would otherwise split them.</summary>
    [ Test ]
    procedure Parameters_KeepAPathWithSpacesWhole;
    /// <summary>Proves every page F1 opens is made from a heading the guide has: the viewer shows an error page for any
    /// other, so a renamed heading must fail here.</summary>
    [ Test ]
    procedure EveryTopic_IsAHeadingOfTheGuide;
    /// <summary>Proves every form and frame of the plug-in has a row in the table, by reading the sources: F1 in one
    /// without a row raises.</summary>
    [ Test ]
    procedure EveryWindow_HasATopic;
    /// <summary>Proves no form or frame is derived from the VCL's class directly: F1 in it would open the IDE's help.
    /// </summary>
    [ Test ]
    procedure EveryWindow_AnswersF1;
    /// <summary>Proves a window the table does not name is refused, not sent to some other page.</summary>
    [ Test ]
    procedure UnknownWindow_Raises;
    /// <summary>Proves no window is made as a bare <c>TForm</c>: it has no class of its own to find a page by, so F1 in it
    /// does nothing.</summary>
    [ Test ]
    procedure NoWindow_IsABareForm;
    /// <summary>Proves the help message, as Windows sends it for F1, asks for the page of the form it reaches.</summary>
    [ Test ]
    procedure HelpMessage_OpensTheFormsPage;
    /// <summary>Proves the help message sent to a control in a frame asks for the frame's page once, and goes no further:
    /// the window round it would open another.</summary>
    [ Test ]
    procedure HelpMessage_FromAControl_OpensTheFramesPage;
    /// <summary>Proves the guide's table for switching a feature off by its name holds exactly the names the plug-in
    /// registers, and a row for every feature of "All features at a glance": a wrong name would leave the feature running
    /// for somebody whose Delphi does not start properly.</summary>
    [ Test ]
    procedure SwitchNames_AreTheRegisteredOnes;
  end;

/// <summary>Sends a window the help message as Windows does for F1.</summary>
/// <param name="AHandle">The window with the focus.</param>
/// <remarks>With its data: the VCL's own handler reads it, so without it a broken handler of ours would show an access
/// violation in a dialog and hold an unattended run, where it should fail the test.</remarks>
procedure SendHelp( const AHandle: HWND );

implementation

uses
  Winapi.Messages, System.SysUtils, System.StrUtils, System.Classes, System.IOUtils, System.RegularExpressions, Vcl.StdCtrls,
  Vcl.Forms, AppConsts, UserGuide, UserGuideTopics, GuideForms, VisualFormsViews;

type
  /// <summary>Stands in for the plug-in's form of this name: the page is found by the class name.</summary>
  TActivateProjectForm = class( TGuideForm );

var
  /// <summary>The pages asked for, one after the other.</summary>
  GAskedFor: string;

/// <summary>Takes the place of the help viewer.</summary>
/// <param name="ATopic">The page asked for.</param>
procedure NotePage( const ATopic: string );
begin
  GAskedFor         := GAskedFor + ATopic + ';';
end;

/// <summary>A file or folder of the repository.</summary>
/// <param name="AName">Its path below the repository's root.</param>
/// <returns>The full path.</returns>
function InRepository( const AName: string ): string;
begin
  Result            := TPath.GetFullPath( TPath.Combine( ExtractFilePath( ParamStr( 0 ) ), '..\' + AName ) );
end;

/// <summary>The name a heading gets as a link target: lower case, punctuation dropped, spaces as hyphens.</summary>
/// <param name="AHeading">The heading's text.</param>
/// <returns>The link target.</returns>
function AnchorOf( const AHeading: string ): string;
begin
  Result            := TRegEx.Replace( AHeading.ToLower, '[^a-z0-9 _-]', '' ).Replace( ' ', '-' );
end;

/// <summary>The part of the user guide from one text to the next.</summary>
/// <param name="AFrom">Where it begins.</param>
/// <param name="ATo">Where it ends.</param>
/// <returns>The part; the test fails when either text is not in the guide.</returns>
function GuidePart( const AFrom, ATo: string ): string;
begin
  var sGuide        := TFile.ReadAllText( InRepository( 'Users Guide.md' ), TEncoding.UTF8 );
  var iFrom         := Pos( AFrom, sGuide );
  Assert.IsTrue( iFrom > 0, 'the guide has no ' + AFrom );
  var iTo           := Pos( ATo, sGuide, iFrom + Length( AFrom ) );
  Assert.IsTrue( iTo > 0, 'the guide has no ' + ATo + ' after ' + AFrom );
  Result            := Copy( sGuide, iFrom, iTo - iFrom );
end;

/// <summary>The names of the classes in the plug-in's sources with one of the given ancestors.</summary>
/// <param name="AAncestors">The ancestors, as a regular expression.</param>
/// <param name="ANames">Takes the names.</param>
procedure CollectClasses( const AAncestors: string; const ANames: TStrings );
begin
  for var sFile in TDirectory.GetFiles( InRepository( 'Source' ), '*.pas', TSearchOption.soAllDirectories ) do
    for var oMatch in TRegEx.Matches( TFile.ReadAllText( sFile, TEncoding.UTF8 ),
      '^  (T\w+) *= class\( *(' + AAncestors + ')\b', [ roMultiLine ] ) do
      ANames.Add( oMatch.Groups[ 1 ].Value );
end;

procedure SendHelp( const AHandle: HWND );
begin
  var rInfo         := Default( THelpInfo );
  rInfo.cbSize      := SizeOf( rInfo );
  rInfo.iContextType := HELPINFO_WINDOW;
  rInfo.hItemHandle := AHandle;
  SendMessage( AHandle, WM_HELP, 0, LPARAM( @rInfo ) );
end;

procedure TTestUserGuide.Guide_IsBesideThePlugin;
begin
  Assert.AreEqual( 'C:\Some Folder\DDevExtensions-User-Guide.chm', UserGuideOf( 'C:\Some Folder\DDevExtensionsD130x64.dll' ) );
end;

procedure TTestUserGuide.Parameters_KeepAPathWithSpacesWhole;
begin
  Assert.AreEqual( '"C:\Some Folder\Guide.chm::/console.html"', GuideParameters( 'C:\Some Folder\Guide.chm', 'console.html' ) );
end;

procedure TTestUserGuide.EveryTopic_IsAHeadingOfTheGuide;
begin
  var oPages        := TStringList.Create;
  try
    var oAnchors    := TStringList.Create;
    try
      oPages.Add( cGuideStart );
      var sPage     := '';
      var bWhole    := False;
      for var oMatch in TRegEx.Matches( TFile.ReadAllText( InRepository( 'Users Guide.md' ), TEncoding.UTF8 ),
        '^(#{2,4}) ([^\r\n]+)', [ roMultiLine ] ) do
      begin
        var sTitle  := oMatch.Groups[ 2 ].Value;
        var sAnchor := AnchorOf( sTitle );
        var iLevel  := oMatch.Groups[ 1 ].Length;
        // genhelp.py makes a page of each heading of level 2 and 3, its name with single hyphens; the sections it keeps
        // whole are one page
        if iLevel = 2 then
          bWhole    := MatchStr( sTitle, [ 'Getting started', 'All features at a glance', 'Where to begin',
            'When something goes wrong' ] );
        if ( iLevel = 2 ) or ( ( iLevel = 3 ) and not bWhole ) then
        begin
          sPage     := TRegEx.Replace( sAnchor, '-+', '-' ) + '.html';
          oPages.Add( sPage );
        end;
        oAnchors.Add( sPage + '#' + sAnchor );
      end;
      Assert.IsTrue( oPages.Count > 50, 'the guide''s headings were not read' );
      for var rRow in cGuideTopics do
      begin
        var aParts  := rRow.Topic.Split( [ '#' ] );
        Assert.IsTrue( oPages.IndexOf( aParts[ 0 ] ) >= 0, rRow.Window + ': no page ' + aParts[ 0 ] );
        if Length( aParts ) > 1 then
          Assert.IsTrue( oAnchors.IndexOf( rRow.Topic ) >= 0, rRow.Window + ': no heading ' + rRow.Topic );
      end;
    finally
      oAnchors.Free;
    end;
  finally
    oPages.Free;
  end;
end;

procedure TTestUserGuide.EveryWindow_HasATopic;
begin
  var oNames        := TStringList.Create;
  try
    CollectClasses( 'TGuideForm|TGuideFrame|TFormBase|TFrameBase|TFormScanResults', oNames );
    // Ancestors only: no window is one of these itself
    for var sBase in [ 'TFormBase', 'TFrameBase', 'TFormScanResults' ] do
    begin
      var iIndex    := oNames.IndexOf( sBase );
      Assert.IsTrue( iIndex >= 0, sBase + ' was not found in the sources' );
      oNames.Delete( iIndex );
    end;
    for var sName in oNames do
      Assert.IsTrue( GuideTopicOf( sName ) <> '', sName );
    Assert.AreEqual( Integer( Length( cGuideTopics ) ), oNames.Count, 'the table names a window there is not' );
  finally
    oNames.Free;
  end;
end;

procedure TTestUserGuide.EveryWindow_AnswersF1;
begin
  var oNames        := TStringList.Create;
  try
    CollectClasses( 'TForm|TFrame', oNames );
    oNames.Sort;
    Assert.AreEqual( 'TGuideForm,TGuideFrame', oNames.CommaText );
  finally
    oNames.Free;
  end;
end;

procedure TTestUserGuide.UnknownWindow_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      GuideTopicOf( 'TNoSuchWindow' );
    end, EArgumentException );
end;

procedure TTestUserGuide.NoWindow_IsABareForm;
begin
  var nFiles        := 0;
  for var sFile in TDirectory.GetFiles( InRepository( 'Source' ), '*.pas', TSearchOption.soAllDirectories ) do
  begin
    Inc( nFiles );
    Assert.IsFalse( TRegEx.IsMatch( TFile.ReadAllText( sFile, TEncoding.UTF8 ), '\bT(Form|Frame)\.Create(New)?\b' ), sFile );
  end;
  Assert.IsTrue( nFiles > 100, 'the sources were not read' );
end;

procedure TTestUserGuide.HelpMessage_OpensTheFormsPage;
begin
  GAskedFor         := '';
  OpenGuidePage     := NotePage;
  try
    var oForm       := TActivateProjectForm.CreateNew( nil );
    try
      SendHelp( oForm.Handle );
      Assert.AreEqual( 'activate-project.html;', GAskedFor );
    finally
      oForm.Free;
    end;
  finally
    OpenGuidePage   := ShowUserGuide;
  end;
end;

procedure TTestUserGuide.HelpMessage_FromAControl_OpensTheFramesPage;
begin
  GAskedFor         := '';
  OpenGuidePage     := NotePage;
  try
    var oForm       := TActivateProjectForm.CreateNew( nil );
    try
      var oFrame    := TVisualFormsFrame.Create( oForm );
      oFrame.Parent := oForm;
      var oEdit     := TEdit.Create( oForm );
      oEdit.Parent  := oFrame;
      SendHelp( oEdit.Handle );
      Assert.AreEqual( 'visual-forms.html;', GAskedFor );
    finally
      oForm.Free;
    end;
  finally
    OpenGuidePage   := ShowUserGuide;
  end;
end;

procedure TTestUserGuide.SwitchNames_AreTheRegisteredOnes;
begin
  var oInGuide      := TStringList.Create( dupIgnore, True, False );
  try
    var oRegistered := TStringList.Create( dupIgnore, True, False );
    try
      var sTable    := GuidePart( '### Switching a feature off by its name', #10'### ' );
      for var oRow in TRegEx.Matches( sTable, '^\| [^|\r\n]+ \|([^|\r\n]+)\|', [ roMultiLine ] ) do
        for var oName in TRegEx.Matches( oRow.Groups[ 1 ].Value, '`(\w+)`' ) do
          oInGuide.Add( oName.Groups[ 1 ].Value );
      for var oName in TRegEx.Matches( TFile.ReadAllText( InRepository( 'Source\RegisterPlugins.pas' ), TEncoding.UTF8 ),
        'IsDisabled\( ''(\w+)'' \)' ) do
        oRegistered.Add( oName.Groups[ 1 ].Value );
      Assert.IsTrue( oRegistered.Count > 40, 'the registered names were not read' );
      Assert.AreEqual( oRegistered.CommaText, oInGuide.CommaText );

      var nFeatures := 0;
      for var oRow in TRegEx.Matches( GuidePart( '## All features at a glance', #10'## ' ), '^\| \[([^\]]+)\]\(', [ roMultiLine ] ) do
      begin
        var sFeature := oRow.Groups[ 1 ].Value;
        // The guide and the diagnostic report are no features that can be switched off: both are for when something is wrong
        if ( sFeature = 'User Guide' ) or ( sFeature = 'Copy Diagnostic Report' ) then
          Continue;
        Inc( nFeatures );
        Assert.Contains( sTable, #10'| ' + sFeature + ' | `', 'no row for ' + sFeature );
      end;
      Assert.IsTrue( nFeatures > 40, 'the features were not read' );
    finally
      oRegistered.Free;
    end;
  finally
    oInGuide.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUserGuide );

end.
