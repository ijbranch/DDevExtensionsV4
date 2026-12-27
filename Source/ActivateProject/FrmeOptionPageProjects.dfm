inherited FrameOptionPageProjects: TFrameOptionPageProjects
  Width = 507
  Height = 330
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 281
    object lblActivateHeading: TLabel
      Left = 8
      Top = 8
      Caption = 'Activate Project'
    end
    object lblIconSize: TLabel
      Left = 24
      Top = 32
      Caption = '&Picture size on the Switch Project popup (pixels):'
      FocusControl = cbxIconSize
    end
    object lblButtonsPerRow: TLabel
      Left = 24
      Top = 60
      Caption = '&Buttons per row:'
      FocusControl = edtButtonsPerRow
    end
    object lblShortCuts: TLabel
      Left = 24
      Top = 88
      Width = 475
      AutoSize = True
      Caption = 'Shortcuts: set on the Key Bindings page.'
      WordWrap = True
    end
    object lblSwitchToModuleHeading: TLabel
      Left = 8
      Top = 136
      Caption = 'Switch Project for File'
    end
    object lblShowProjectHeading: TLabel
      Left = 8
      Top = 192
      Caption = 'Show project for active file'
    end
    object cbxIconSize: TComboBox
      Left = 300
      Top = 29
      Width = 90
      Height = 21
      Style = csDropDownList
      TabOrder = 0
    end
    object edtButtonsPerRow: TEdit
      Left = 300
      Top = 57
      Width = 50
      Height = 21
      NumbersOnly = True
      TabOrder = 1
      Text = '7'
    end
    object udButtonsPerRow: TUpDown
      Left = 350
      Top = 57
      Width = 16
      Height = 21
      Associate = edtButtonsPerRow
      Min = 1
      Max = 20
      Position = 7
      TabOrder = 2
    end
    object chkAskCompileFromDiffProject: TCheckBox
      Left = 24
      Top = 158
      Width = 475
      Height = 19
      Caption = '&Ask before compiling if the current file is from a different project'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
    end
    object chkShowFileProjectInPrjMgr: TCheckBox
      Left = 24
      Top = 214
      Width = 475
      Height = 19
      Caption = '&Show the project of the selected file in the Project Manager'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 4
    end
  end
  inherited pnlDescription: TPanel
    Width = 507
    inherited bvlSplitter: TBevel
      Width = 507
    end
    inherited lblDescription: TLabel
      Width = 480
      Caption =
        'Settings of the three features that list projects or show which project a file belongs to. Activate Project is from XE Plus Pack by Jeremy North.'
    end
  end
end
