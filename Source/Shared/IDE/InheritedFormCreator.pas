{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit InheritedFormCreator;

/// <summary>Asks the IDE for a new module that inherits from a form of a project.  Written from the comments of
/// <c>IOTACreator</c> and <c>IOTAModuleCreator</c> in ToolsAPI ( 4.4.17 ): every answer here is the one those comments
/// give for "let the IDE do it", and the project is the one named when the request was made, not whichever is active
/// when the IDE asks.</summary>

interface

uses
  System.SysUtils, ToolsAPI;

type
  /// <summary>One request for an inherited form.  Hold it in an interface variable for the length of
  /// <c>IOTAModuleServices.CreateModule</c>.</summary>
  TInheritedFormCreator = class( TInterfacedObject, IOTACreator, IOTAModuleCreator )
  private
    /// <summary>The project the new module joins.</summary>
    FProject: IOTAProject;
    /// <summary>The name of the form inherited from.</summary>
    FAncestor: string;
  protected
    { IOTACreator }
    /// <summary>The kind of module: one with a form designer, which serves a frame or a data module ancestor too.</summary>
    /// <returns><c>sForm</c>.</returns>
    function GetCreatorType: string;
    /// <summary>Whether the module is already on disk.</summary>
    /// <returns>False: it is new.</returns>
    function GetExisting: Boolean;
    /// <summary>The file system of the module.</summary>
    /// <returns>Empty: the default one.</returns>
    function GetFileSystem: string;
    /// <summary>The module's owner.</summary>
    /// <returns>The project named at the request.</returns>
    function GetOwner: IOTAModule;
    /// <summary>Whether the IDE asks for a name at the first save.</summary>
    /// <returns>True.</returns>
    function GetUnnamed: Boolean;
    { IOTAModuleCreator }
    /// <summary>The form inherited from.</summary>
    /// <returns>Its name.</returns>
    function GetAncestorName: string;
    /// <summary>The unit's file name.</summary>
    /// <returns>Empty: the IDE makes a unique one.</returns>
    function GetImplFileName: string;
    /// <summary>The header's file name ( C++ only ).</summary>
    /// <returns>Empty.</returns>
    function GetIntfFileName: string;
    /// <summary>The new form's name.</summary>
    /// <returns>Empty: the IDE makes a unique one.</returns>
    function GetFormName: string;
    /// <summary>Whether the new form becomes the project's main form.</summary>
    /// <returns>False.</returns>
    function GetMainForm: Boolean;
    /// <summary>Whether the designer is shown.</summary>
    /// <returns>True.</returns>
    function GetShowForm: Boolean;
    /// <summary>Whether the unit is shown.</summary>
    /// <returns>True.</returns>
    function GetShowSource: Boolean;
    /// <summary>The form's resource.</summary>
    /// <param name="FormIdent">The new form's name.</param>
    /// <param name="AncestorIdent">The ancestor's name.</param>
    /// <returns>nil: the IDE writes it from the ancestor.</returns>
    function NewFormFile( const FormIdent, AncestorIdent: string ): IOTAFile;
    /// <summary>The unit's source.</summary>
    /// <param name="ModuleIdent">The unit's name.</param>
    /// <param name="FormIdent">The new form's name.</param>
    /// <param name="AncestorIdent">The ancestor's name.</param>
    /// <returns>nil: the IDE writes it.</returns>
    function NewImplSource( const ModuleIdent, FormIdent, AncestorIdent: string ): IOTAFile;
    /// <summary>The header's source ( C++ only ).</summary>
    /// <param name="ModuleIdent">The unit's name.</param>
    /// <param name="FormIdent">The new form's name.</param>
    /// <param name="AncestorIdent">The ancestor's name.</param>
    /// <returns>nil.</returns>
    function NewIntfSource( const ModuleIdent, FormIdent, AncestorIdent: string ): IOTAFile;
    /// <summary>The IDE has made the form; nothing is added to it.</summary>
    /// <param name="FormEditor">The new form's editor.</param>
    procedure FormCreated( const FormEditor: IOTAFormEditor );
  public
    /// <summary>Makes the request.</summary>
    /// <param name="AProject">The project that holds the ancestor and gets the new module.</param>
    /// <param name="AAncestor">The name of the form to inherit from.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">No project was given.</exception>
    /// <exception cref="System.SysUtils.EArgumentException">The name is empty.</exception>
    constructor Create( const AProject: IOTAProject; const AAncestor: string );
  end;

implementation

{ TInheritedFormCreator }

constructor TInheritedFormCreator.Create( const AProject: IOTAProject; const AAncestor: string );
begin
  if AProject = nil then
    raise EArgumentNilException.Create( 'TInheritedFormCreator.Create: no project' );
  if AAncestor = '' then
    raise EArgumentException.Create( 'TInheritedFormCreator.Create: no form to inherit from' );
  inherited Create;
  FProject          := AProject;
  FAncestor         := AAncestor;
end;

function TInheritedFormCreator.GetAncestorName: string;
begin
  Result            := FAncestor;
end;

function TInheritedFormCreator.GetOwner: IOTAModule;
begin
  Result            := FProject;
end;

function TInheritedFormCreator.GetCreatorType: string;
begin
  Result            := sForm;
end;

function TInheritedFormCreator.GetExisting: Boolean;
begin
  Result            := False;
end;

function TInheritedFormCreator.GetMainForm: Boolean;
begin
  Result            := False;
end;

function TInheritedFormCreator.GetUnnamed: Boolean;
begin
  Result            := True;
end;

function TInheritedFormCreator.GetShowForm: Boolean;
begin
  Result            := True;
end;

function TInheritedFormCreator.GetShowSource: Boolean;
begin
  Result            := True;
end;

function TInheritedFormCreator.GetFileSystem: string;
begin
  Result            := '';
end;

function TInheritedFormCreator.GetFormName: string;
begin
  Result            := '';
end;

function TInheritedFormCreator.GetImplFileName: string;
begin
  Result            := '';
end;

function TInheritedFormCreator.GetIntfFileName: string;
begin
  Result            := '';
end;

function TInheritedFormCreator.NewFormFile( const FormIdent, AncestorIdent: string ): IOTAFile;
begin
  Result            := nil;
end;

function TInheritedFormCreator.NewImplSource( const ModuleIdent, FormIdent, AncestorIdent: string ): IOTAFile;
begin
  Result            := nil;
end;

function TInheritedFormCreator.NewIntfSource( const ModuleIdent, FormIdent, AncestorIdent: string ): IOTAFile;
begin
  Result            := nil;
end;

procedure TInheritedFormCreator.FormCreated( const FormEditor: IOTAFormEditor );
begin
end;

end.
