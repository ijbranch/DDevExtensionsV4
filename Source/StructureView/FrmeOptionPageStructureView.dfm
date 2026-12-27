inherited FrameOptionPageStructureView: TFrameOptionPageStructureView
  Width = 507
  Height = 261
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 212
    object lblShortCut: TLabel
      Left = 8
      Top = 89
      Width = 480
      Height = 13
      Caption = 'Collapse shortcut: (none) ( set it on the Key Bindings page )'
    end
    object cbxActive: TCheckBox
      Left = 8
      Top = 8
      Width = 480
      Height = 17
      Caption = '&Active: a shortcut can collapse the Structure View'
      TabOrder = 0
      OnClick = cbxActiveClick
    end
    object cbxMakeActive: TCheckBox
      Left = 24
      Top = 31
      Width = 464
      Height = 17
      Caption = '&Make the Structure View active after the shortcut collapses it'
      TabOrder = 1
    end
    object cbxAutoCollapse: TCheckBox
      Left = 24
      Top = 54
      Width = 464
      Height = 17
      Caption = 'Collapse it by itself on a switch to the &code editor'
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
        'Collapses the Structure View tree with a shortcut, or by itself when the code editor becomes active. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
