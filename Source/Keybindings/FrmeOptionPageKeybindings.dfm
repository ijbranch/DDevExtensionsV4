inherited FrameOptionPageKeybindings: TFrameOptionPageKeybindings
  Width = 317
  Height = 571
  TabStop = True
  inherited pnlClient: TPanel
    Width = 317
    Height = 522
    object lblMoveLineUp: TLabel
      Left = 40
      Top = 193
      Width = 74
      Height = 13
      Caption = 'Move up shortcut:'
      FocusControl = hkMoveLineUp
    end
    object lblMoveLineDown: TLabel
      Left = 40
      Top = 217
      Width = 88
      Height = 13
      Caption = 'Move down shortcut:'
      FocusControl = hkMoveLineDown
    end
    object lblMoveLineNoShortCut: TLabel
      Left = 40
      Top = 237
      Width = 249
      Height = 13
      Caption = 'No shortcut is set, so this option does nothing.'
      Visible = False
    end
    object lblSectionUp: TLabel
      Left = 40
      Top = 281
      Width = 83
      Height = 13
      Caption = 'Toggle up shortcut:'
      FocusControl = hkSectionUp
    end
    object lblSectionDown: TLabel
      Left = 40
      Top = 305
      Width = 97
      Height = 13
      Caption = 'Toggle down shortcut:'
      FocusControl = hkSectionDown
    end
    object lblSectionNoShortCut: TLabel
      Left = 40
      Top = 325
      Width = 249
      Height = 13
      Caption = 'No shortcut is set, so this option does nothing.'
      Visible = False
    end
    object lblStructureViewCollapse: TLabel
      Left = 24
      Top = 348
      Width = 117
      Height = 13
      Caption = 'Collapse Structure View:'
      FocusControl = hkStructureViewCollapse
    end
    object lblActivateProject: TLabel
      Left = 24
      Top = 372
      Caption = 'Activate Project:'
      FocusControl = hkActivateProject
    end
    object lblSwitchProjectNext: TLabel
      Left = 24
      Top = 396
      Caption = 'Switch Project:'
      FocusControl = hkSwitchProjectNext
    end
    object lblSwitchProjectPrior: TLabel
      Left = 24
      Top = 420
      Caption = 'Switch Project back:'
      FocusControl = hkSwitchProjectPrior
    end
    object lblCreatePreview: TLabel
      Left = 24
      Top = 444
      Caption = 'Create preview:'
      FocusControl = hkCreatePreview
    end
    object lblWatchPropertyGroups: TLabel
      Left = 24
      Top = 468
      Caption = 'Watch Property Groups:'
      FocusControl = hkWatchPropertyGroups
    end
    object lblVisualForms: TLabel
      Left = 24
      Top = 492
      Caption = 'Visual Forms:'
      FocusControl = hkVisualForms
    end
    object cbxActive: TCheckBox
      Left = 8
      Top = 8
      Width = 57
      Height = 17
      Caption = '&Active'
      TabOrder = 0
      OnClick = cbxActiveClick
    end
    object cbxTabIndent: TCheckBox
      Left = 24
      Top = 31
      Width = 161
      Height = 17
      Hint =
        'Pressing TAB/Shift-TAB in a selected text block indents/unindent' +
        's'#13#10'the block.'
      Caption = 'Indent text block with TAB'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = cbxTabIndentClick
    end
    object cbxIndentSingleLine: TCheckBox
      Left = 40
      Top = 54
      Width = 225
      Height = 17
      Hint =
        'Indent/Unindent a selected text block that doesn'#39't include a lin' +
        'e break '
      Caption = 'Allow single line indentation'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
    end
    object cbxExtendedHome: TCheckBox
      Left = 24
      Top = 77
      Width = 161
      Height = 17
      Hint =
        'Pressing the HOME key in the first column moves the '#13#10'caret to t' +
        'he first non-whitespace char in the line.'
      Caption = 'Extended HOME'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
      OnClick = cbxExtendedHomeClick
    end
    object cbxSwitchExtendedHome: TCheckBox
      Left = 40
      Top = 100
      Width = 225
      Height = 17
      Hint =
        'Pressing the HOME key will position the caret at the first'#13#10'non-' +
        'whitespace char in the line. Pressing the HOME key'#13#10'again will m' +
        'ove it to the begin of the line.'
      Caption = 'First jump to first non-whitespace char'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 4
    end
    object cbxExtendedCtrlLeftRight: TCheckBox
      Left = 24
      Top = 123
      Width = 161
      Height = 17
      Hint = 'Ctrl+Left/Right like in VisualStudio'
      Caption = 'Extended Ctrl+Left/Right'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
    end
    object chkFindDeclOnCaret: TCheckBox
      Left = 24
      Top = 146
      Width = 241
      Height = 17
      Hint =
        'Find the declaration of the word under the caret on Ctrl+Alt+PgU' +
        'p'
      Caption = 'Find declaration on Ctrl+Alt+PgUp'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 6
    end
    object chkMoveLineBlock: TCheckBox
      Left = 24
      Top = 169
      Width = 281
      Height = 17
      Hint = 'Move the current line or selected block up/down.'
      Caption = 'Move line/block up/down'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 7
      OnClick = chkMoveLineBlockClick
    end
    object hkMoveLineUp: THotKey
      Left = 148
      Top = 190
      Width = 153
      Height = 19
      HotKey = 0
      Modifiers = []
      TabOrder = 8
      OnChange = hkShortCutChange
    end
    object hkMoveLineDown: THotKey
      Left = 148
      Top = 214
      Width = 153
      Height = 19
      HotKey = 0
      Modifiers = []
      TabOrder = 9
      OnChange = hkShortCutChange
    end
    object chkSectionToggle: TCheckBox
      Left = 24
      Top = 257
      Width = 281
      Height = 17
      Hint =
        'Toggle the caret between the unit'#39's interface and'#13#10'implementati' +
        'on sections. Leave shortcuts blank to keep the'#13#10'IDE'#39's native Ct' +
        'rl+Shift+Up/Down (jump between declaration'#13#10'and implementation ' +
        'body) unaffected.'
      Caption = 'Toggle interface/implementation section'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 10
      OnClick = chkSectionToggleClick
    end
    object hkSectionUp: THotKey
      Left = 148
      Top = 278
      Width = 153
      Height = 19
      HotKey = 0
      Modifiers = []
      TabOrder = 11
      OnChange = hkShortCutChange
    end
    object hkSectionDown: THotKey
      Left = 148
      Top = 302
      Width = 153
      Height = 19
      HotKey = 0
      Modifiers = []
      TabOrder = 12
      OnChange = hkShortCutChange
    end
    object hkStructureViewCollapse: THotKey
      Left = 148
      Top = 345
      Width = 153
      Height = 19
      Hint =
        'Collapses the Structure View tree. No default: Ctrl+Alt+Shift+S' +
        ' is Refactoring Light'#39's Change Signature.'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 14
    end
    object hkActivateProject: THotKey
      Left = 148
      Top = 369
      Width = 153
      Height = 19
      Hint = 'Opens the Activate Project list ( Project > Activate Project ). No default: Ctrl+Alt+A is GExperts'#39's Insert Date/Time.'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 15
    end
    object hkSwitchProjectNext: THotKey
      Left = 148
      Top = 393
      Width = 153
      Height = 19
      Hint = 'Opens the Switch Project popup, or steps it forwards. Default Ctrl+Alt+Shift+D.'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 16
    end
    object hkSwitchProjectPrior: THotKey
      Left = 148
      Top = 417
      Width = 153
      Height = 19
      Hint = 'Opens the Switch Project popup, or steps it backwards. Default Ctrl+Alt+Shift+B ( XE Plus Pack'#39's Ctrl+Alt+Shift+F is Refactoring Light'#39's Unit References ).'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 17
    end
    object hkCreatePreview: THotKey
      Left = 148
      Top = 441
      Width = 153
      Height = 19
      Hint = 'Saves the clipboard'#39's picture as the active project'#39's Switch Project picture. No default: Ctrl+Alt+Shift+S is Refactoring Light'#39's Change Signature.'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 18
    end
    object hkWatchPropertyGroups: THotKey
      Left = 148
      Top = 465
      Width = 153
      Height = 19
      Hint = 'Opens the Watch Property Groups window. No default: Ctrl+Shift+W (XE Plus Pack'#39's) is CnPack'#39's Create a Snapshot.'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 19
    end
    object hkVisualForms: THotKey
      Left = 148
      Top = 489
      Width = 153
      Height = 19
      Hint = 'Opens the Visual Forms window (default Ctrl+Shift+F12, as in XE Plus Pack).'
      HotKey = 0
      Modifiers = []
      ParentShowHint = False
      ShowHint = True
      TabOrder = 20
    end
  end
  inherited pnlDescription: TPanel
    Width = 317
    inherited bvlSplitter: TBevel
      Width = 317
    end
    inherited lblDescription: TLabel
      Width = 182
      Caption = 'Configure the enhanced key bindings.'
    end
  end
end
