inherited FrameOptionPageFileActions: TFrameOptionPageFileActions
  Width = 507
  Height = 330
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 281
    object lblDeleteHeading: TLabel
      Left = 8
      Top = 8
      Caption = 'Delete File'
    end
    object lblAssociates: TLabel
      Left = 24
      Top = 32
      Caption = '&Associated extensions:'
      FocusControl = edtAssociates
    end
    object lblAssociatesNote: TLabel
      Left = 24
      Top = 60
      Width = 475
      Caption =
        'When the chosen file is a unit'#39's source (.pas), Delete File offers these files with it: the same name with each extension, in its folder and, for .dcu, in every unit output folder of each platform and configuration of the projects holding it. Any other file (a .dfm, a .dcu) is deleted alone. Separate them with ; (for example .pas;.dfm;.dcu). Leave it empty to delete the chosen file only.'
      WordWrap = True
    end
    object lblMenusHeading: TLabel
      Left = 8
      Top = 112
      Caption = 'Menus'
    end
    object lblNameLength: TLabel
      Left = 24
      Top = 136
      Caption = 'File &name length in menu captions:'
      FocusControl = edtNameLength
    end
    object lblNameLengthNote: TLabel
      Left = 24
      Top = 164
      Width = 475
      Caption = 'A longer file name is shortened in the middle.'
      WordWrap = True
    end
    object lblRecycleNote: TLabel
      Left = 24
      Top = 196
      Width = 475
      Caption =
        'Deleted files go to the Recycle Bin only, and only from a fixed drive: a file on a network share, a mapped network drive or a removable drive is not deleted. Delete it yourself if you mean it to be gone for good. Should Windows still be unable to recycle a file, it warns before any permanent delete, and File Actions cancels such a deletion.'
      WordWrap = True
    end
    object edtAssociates: TEdit
      Left = 240
      Top = 29
      Width = 259
      Height = 21
      TabOrder = 0
    end
    object edtNameLength: TEdit
      Left = 240
      Top = 133
      Width = 50
      Height = 21
      NumbersOnly = True
      TabOrder = 1
      Text = '30'
    end
    object udNameLength: TUpDown
      Left = 290
      Top = 133
      Width = 16
      Height = 21
      Associate = edtNameLength
      Min = 10
      Max = 120
      Position = 30
      TabOrder = 2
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
        'File Actions: commands on a file in the Project Manager, on the editor tab, in the File Actions menu and under Tools > DDevExtensions. From XE Plus Pack by Jeremy North.'
    end
  end
end
