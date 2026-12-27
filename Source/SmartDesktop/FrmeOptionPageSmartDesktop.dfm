inherited FrameOptionPageSmartDesktop: TFrameOptionPageSmartDesktop
  Width = 507
  Height = 261
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 212
    object lblNote: TLabel
      AlignWithMargins = True
      Left = 8
      Top = 34
      Width = 491
      Height = 13
      Margins.Left = 8
      Margins.Top = 6
      Margins.Right = 8
      Margins.Bottom = 0
      Align = alTop
      Caption = 'Changes take effect the next time Delphi starts.'
      WordWrap = True
    end
    object cbxActive: TCheckBox
      AlignWithMargins = True
      Left = 8
      Top = 8
      Width = 491
      Height = 20
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 0
      Align = alTop
      Caption = '&Active: choose the desktops Delphi opens with by the number of monitors'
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
        'Chooses the Startup, Editing and Debugging desktops Delphi opens with by the number of monitors, for a computer that is sometimes docked. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
