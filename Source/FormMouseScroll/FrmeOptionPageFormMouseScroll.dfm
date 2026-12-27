inherited FrameOptionPageFormMouseScroll: TFrameOptionPageFormMouseScroll
  Width = 507
  Height = 261
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 212
    object cbxActive: TCheckBox
      Left = 8
      Top = 8
      Width = 480
      Height = 17
      Caption = '&Active: the mouse wheel scrolls the form designer'
      TabOrder = 0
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
        'Scrolls the form designer with the mouse wheel: up and down, or sideways with Shift or Ctrl held or the wheel tilted. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
