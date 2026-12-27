inherited FrameOptionPageBookmarkGuide: TFrameOptionPageBookmarkGuide
  Width = 507
  Height = 300
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 251
    object cbxEnabled: TCheckBox
      Left = 8
      Top = 8
      Width = 480
      Height = 17
      Caption = '&Show the Bookmark Guide column in the editor''s gutter'
      TabOrder = 0
      OnClick = cbxEnabledClick
    end
    object lblColumnPlace: TLabel
      Left = 8
      Top = 43
      Width = 200
      Height = 15
      Caption = 'Column &place:'
      FocusControl = cboColumnPlace
    end
    object cboColumnPlace: TComboBox
      Left = 232
      Top = 40
      Width = 200
      Height = 23
      Style = csDropDownList
      TabOrder = 1
      Items.Strings = (
        'Before the breakpoints'
        'After the breakpoints'
        'Before the line numbers'
        'After the line numbers')
    end
    object lblLinesBefore: TLabel
      Left = 8
      Top = 75
      Width = 200
      Height = 15
      Caption = 'Preview lines &before a bookmark:'
      FocusControl = edtLinesBefore
    end
    object edtLinesBefore: TEdit
      Left = 232
      Top = 72
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 2
      Text = '3'
    end
    object udLinesBefore: TUpDown
      Left = 289
      Top = 72
      Width = 16
      Height = 23
      Associate = edtLinesBefore
      Min = 0
      Max = 20
      Increment = 1
      Position = 3
      TabOrder = 3
      Thousands = False
    end
    object lblLinesAfter: TLabel
      Left = 8
      Top = 105
      Width = 200
      Height = 15
      Caption = 'Preview lines &after a bookmark:'
      FocusControl = edtLinesAfter
    end
    object edtLinesAfter: TEdit
      Left = 232
      Top = 102
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 4
      Text = '3'
    end
    object udLinesAfter: TUpDown
      Left = 289
      Top = 102
      Width = 16
      Height = 23
      Associate = edtLinesAfter
      Min = 0
      Max = 20
      Increment = 1
      Position = 3
      TabOrder = 5
      Thousands = False
    end
    object lblGoToPlace: TLabel
      Left = 8
      Top = 139
      Width = 200
      Height = 15
      Caption = 'Put a bookmark &gone to:'
      FocusControl = cboGoToPlace
    end
    object cboGoToPlace: TComboBox
      Left = 232
      Top = 136
      Width = 200
      Height = 23
      Style = csDropDownList
      TabOrder = 6
      Items.Strings = (
        'Just into view'
        'In the centre'
        'At the top')
    end
    object lblHoverDelay: TLabel
      Left = 8
      Top = 171
      Width = 200
      Height = 15
      Caption = 'Preview after the mouse &rests (ms):'
      FocusControl = edtHoverDelay
    end
    object edtHoverDelay: TEdit
      Left = 232
      Top = 168
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 7
      Text = '400'
    end
    object udHoverDelay: TUpDown
      Left = 289
      Top = 168
      Width = 16
      Height = 23
      Associate = edtHoverDelay
      Min = 100
      Max = 3000
      Increment = 100
      Position = 400
      TabOrder = 8
      Thousands = False
    end
    object lblNote: TLabel
      Left = 8
      Top = 208
      Width = 480
      Height = 30
      Caption = 'Delphi 13 marks bookmarks on the editor''s scroll bar itself (its Scroll bar annotations option, under Tools > Options > Editor).'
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
        'Arrows in the editor''s gutter on the top and bottom rows when bookmarks lie off screen: rest the mouse on one to see their code, then click a bookmark in the preview to go to it. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
