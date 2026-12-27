inherited FrameOptionPageActionHints: TFrameOptionPageActionHints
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
      Caption = '&Active: hints of controls bound to an action show the action''s own text'
      TabOrder = 0
    end
    object lblState: TLabel
      Left = 8
      Top = 40
      Width = 480
      Height = 30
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
        'Toolbar buttons and other controls bound to an IDE action show a hint of their own: the command in bold with its shortcut, the action''s longer description below it, and a note when the command is unavailable. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
