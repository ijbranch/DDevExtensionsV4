inherited FrameOptionPageDSUFeatures: TFrameOptionPageDSUFeatures
  Width = 385
  Height = 389
  TabStop = True
  ExplicitWidth = 385
  ExplicitHeight = 389
  inherited pnlClient: TPanel
    Width = 385
    Height = 340
    ExplicitWidth = 385
    ExplicitHeight = 340
    object lblEditorTabDblClickAction: TLabel
      Left = 8
      Top = 147
      Width = 140
      Height = 13
      Caption = 'Editor tab double click action:'
      FocusControl = cbxEditorTabDblClickAction
    end
    object cbxEditorTabDblClickAction: TComboBox
      Left = 8
      Top = 163
      Width = 140
      Height = 21
      Style = csDropDownList
      TabOrder = 6
      Items.Strings = (
        'Disabled'
        'Zoom'
        'Super-Zoom')
    end
    object chkDisableSourceFormatterHotkey: TCheckBox
      Left = 8
      Top = 8
      Width = 337
      Height = 17
      Caption = 'Disable Source Formatter hotkey (Ctrl+D)'
      TabOrder = 0
    end
    object chkReplaceOpenFileAtCursor: TCheckBox
      Left = 8
      Top = 31
      Width = 337
      Height = 17
      Caption = 'Replace Open File At Cursor (Projectgroup support)'
      TabOrder = 1
    end
    object chkShowAllFrames: TCheckBox
      Left = 8
      Top = 54
      Width = 337
      Height = 17
      Caption = 'Show all inheritable modules (Projectgroup support)'
      TabOrder = 2
    end
    object chkDontBreakOnSpawnedProcesses: TCheckBox
      Left = 8
      Top = 77
      Width = 337
      Height = 17
      Hint = 
        'The debugger breaks the application when a spawned process is st' +
        'arted.'#13#10'With this option you can disable this "feature", so you ' +
        'do not have to'#13#10'resume the process after a CreateProcess call.'
      Caption = 'Don'#39't break when starting spawned processes'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
    end
    object chkConfirmDlgOnDebugCtrlF1: TCheckBox
      Left = 8
      Top = 100
      Width = 337
      Height = 17
      Hint = 
        'During debugging sometimes it happens that you press Ctrl+F1 (He' +
        'lp) instead of'#13#10'Ctrl+F2 (Stop) and then you have to wait for dex' +
        'plore.exe to start.'#13#10'If this option is active, Ctrl+F1 will show' +
        ' a confirmation dialog before invoking the help.'
      Caption = 'Show confirmation dialog for Ctrl+F1 while debugging'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 4
    end
    object chkDisableAlphaSortClassCompletion: TCheckBox
      Left = 8
      Top = 123
      Width = 337
      Height = 17
      Caption = 'Disable alpha-sort class completion'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
    end
    object chkTopSearchBar: TCheckBox
      Left = 8
      Top = 190
      Width = 337
      Height = 17
      Hint = 'The IDE'#39's own setting ( Globals\TopSearchBar ), read when the IDE starts'
      Caption = 'Search bar at the top of the editor (requires IDE restart)'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 7
    end
    object chkCleanupDebuggeeAtoms: TCheckBox
      Left = 8
      Top = 213
      Width = 361
      Height = 17
      Hint = 
        'A Delphi program that is killed ( Program Reset, a crash, a stop' +
        'ped test run )'#13#10'leaves entries in a Windows table that is cleared ' +
        'only when you log off.'#13#10'When the table is full, the clipboard and ' +
        'the administrator prompt stop working.'#13#10'This removes what killed p' +
        'rograms left behind, and never anything of a running program.'
      Caption = 'Delete the global atoms a killed program left behind'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 8
    end
  end
  inherited pnlDescription: TPanel
    Width = 385
    ExplicitWidth = 385
    inherited bvlSplitter: TBevel
      Width = 385
      ExplicitWidth = 385
    end
    inherited lblDescription: TLabel
      Width = 157
      Caption = 'Configure extended IDE settings'
      ExplicitWidth = 157
    end
  end
end
