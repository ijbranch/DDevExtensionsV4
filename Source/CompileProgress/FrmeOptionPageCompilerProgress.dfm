inherited FrameOptionPageCompilerProgress: TFrameOptionPageCompilerProgress
  Width = 403
  Height = 247
  TabStop = True
  inherited pnlClient: TPanel
    Width = 403
    Height = 198
    object chkAutoSaveAfterSuccessfulCompile: TCheckBox
      Left = 8
      Top = 52
      Width = 361
      Height = 19
      Caption = 'AutoSave &editor files after successful compile'
      TabOrder = 2
    end
    object chkReleaseCompilerUnitCache: TCheckBox
      Left = 8
      Top = 7
      Width = 361
      Height = 19
      Caption = 'Release compiler unit cache of other projects before compiling'
      TabOrder = 0
      OnClick = chkReleaseCompilerUnitCacheClick
    end
    object chkReleaseCompilerUnitCacheHigh: TCheckBox
      Left = 24
      Top = 29
      Width = 361
      Height = 19
      Caption = 'Release only if memory usage is high'
      TabOrder = 1
    end
    object chkEnableBuildStatistics: TCheckBox
      Left = 8
      Top = 75
      Width = 361
      Height = 19
      Caption = 'Enable &build time statistics'
      TabOrder = 3
      OnClick = chkEnableBuildStatisticsClick
    end
    object chkShowBuildStatisticsAfterCompile: TCheckBox
      Left = 24
      Top = 97
      Width = 361
      Height = 19
      Caption = 'Show statistics dialog after compile'
      TabOrder = 4
    end
    object chkRunStyleCheckAfterCompile: TCheckBox
      Left = 24
      Top = 119
      Width = 361
      Height = 19
      Caption = 'Run code style check after compile'
      TabOrder = 5
    end
  end
  inherited pnlDescription: TPanel
    Width = 403
    inherited bvlSplitter: TBevel
      Width = 403
    end
    inherited lblDescription: TLabel
      Width = 191
      Caption = 'Configures the IDE'#39's compile behaviour.'
      ExplicitWidth = 191
    end
  end
end
