inherited FrameOptionPageSettingsTransfer: TFrameOptionPageSettingsTransfer
  Width = 507
  Height = 261
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 212
    object btnExport: TBitBtn
      Left = 8
      Top = 8
      Width = 100
      Height = 25
      Caption = '&Export...'
      TabOrder = 0
      OnClick = btnExportClick
    end
    object btnImport: TBitBtn
      Left = 116
      Top = 8
      Width = 100
      Height = 25
      Caption = '&Import...'
      TabOrder = 1
      OnClick = btnImportClick
    end
    object cbxLibraryPathBackups: TCheckBox
      Left = 8
      Top = 44
      Width = 480
      Height = 17
      Caption = 'Include the IDE Path Sorter''s &backup history'
      TabOrder = 2
    end
    object lblState: TLabel
      Left = 8
      Top = 72
      Width = 480
      Height = 45
      Caption = 'lblState'
      Constraints.MinWidth = 480
      WordWrap = True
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
        'Exports every DDevExtensions option to one file, and imports one, for another machine or to go back to. The IDE''s own settings are Delphi''s migrationtool.exe''s job. Idea from XE Plus Pack''s Export Options by Jeremy North.'
    end
  end
end
