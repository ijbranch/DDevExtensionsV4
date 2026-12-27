inherited FrameOptionPageFormDesigner: TFrameOptionPageFormDesigner
  Width = 372
  Height = 440
  inherited pnlClient: TPanel
    Width = 372
    Height = 391
    object cbxActive: TCheckBox
      Left = 8
      Top = 8
      Width = 113
      Height = 17
      Caption = '&Active'
      TabOrder = 0
      OnClick = cbxActiveClick
    end
    object cbxLabelMargin: TCheckBox
      Left = 24
      Top = 31
      Width = 313
      Height = 17
      Caption = 'Set TLabel.Margins.&Bottom to zero'
      TabOrder = 1
    end
    object chkRemoveExplicitProperties: TCheckBox
      Left = 24
      Top = 54
      Width = 313
      Height = 17
      Caption = 'Do not store the &Explicit* properties into the DFM'
      TabOrder = 2
    end
    object chkRemoveTextHeightProperty: TCheckBox
      Left = 24
      Top = 77
      Width = 340
      Height = 17
      Caption = 'Do not store the &TextHeight property into the DFM'
      TabOrder = 3
    end
    object chkSizeGuides: TCheckBox
      Left = 24
      Top = 100
      Width = 340
      Height = 17
      Caption = 'Show &window size guides around the designed form'
      TabOrder = 4
      OnClick = chkSizeGuidesClick
    end
    object clbSizeGuides: TCheckListBox
      Left = 40
      Top = 123
      Width = 220
      Height = 150
      ItemHeight = 15
      TabOrder = 5
    end
    object btnSizeGuideAdd: TBitBtn
      Left = 268
      Top = 123
      Width = 90
      Height = 25
      Caption = 'A&dd...'
      TabOrder = 6
      OnClick = btnSizeGuideAddClick
    end
    object btnSizeGuideRemove: TBitBtn
      Left = 268
      Top = 154
      Width = 90
      Height = 25
      Caption = 'Re&move'
      TabOrder = 7
      OnClick = btnSizeGuideRemoveClick
    end
    object chkSizeGuideSameColor: TCheckBox
      Left = 40
      Top = 281
      Width = 220
      Height = 17
      Caption = '&Same colour for every guide'
      TabOrder = 8
      OnClick = chkSizeGuideSameColorClick
    end
    object btnSizeGuideColor: TBitBtn
      Left = 268
      Top = 277
      Width = 90
      Height = 25
      Caption = 'C&olour...'
      TabOrder = 9
      OnClick = btnSizeGuideColorClick
    end
    object lblSizeGuidePenStyle: TLabel
      Left = 40
      Top = 312
      Width = 52
      Height = 15
      Caption = '&Line style:'
      FocusControl = cbSizeGuidePenStyle
    end
    object cbSizeGuidePenStyle: TComboBox
      Left = 120
      Top = 308
      Width = 140
      Height = 23
      Style = csDropDownList
      TabOrder = 10
      OnChange = cbSizeGuidePenStyleChange
      Items.Strings = (
        'Solid'
        'Dash'
        'Dot'
        'Dash dot'
        'Dash dot dot')
    end
    object shpSizeGuidePreview: TShape
      Left = 268
      Top = 308
      Width = 90
      Height = 23
      Brush.Style = bsClear
    end
    object chkSizeGuideWindowSize: TCheckBox
      Left = 40
      Top = 339
      Width = 320
      Height = 17
      Caption = 'Show the designed window''s own si&ze'
      TabOrder = 11
    end
  end
  inherited pnlDescription: TPanel
    Width = 372
    inherited bvlSplitter: TBevel
      Width = 372
    end
    inherited lblDescription: TLabel
      Width = 212
      Caption = 'Configure the form designer enhancements.'
    end
  end
  object dlgSizeGuideColor: TColorDialog
    Left = 312
    Top = 8
  end
end
