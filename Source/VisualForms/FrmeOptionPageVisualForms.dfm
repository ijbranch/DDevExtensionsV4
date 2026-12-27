inherited FrameOptionPageVisualForms: TFrameOptionPageVisualForms
  Width = 507
  Height = 485
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 436
    object cbxCaptureOpenForms: TCheckBox
      Left = 8
      Top = 8
      Width = 480
      Height = 17
      Caption = '&Capture a form as it is opened or saved, while the window shows'
      TabOrder = 0
      OnClick = cbxCaptureOpenFormsClick
    end
    object cbxAskAfterSave: TCheckBox
      Left = 24
      Top = 32
      Width = 464
      Height = 17
      Caption = '&Ask before taking a saved form''s picture again'
      TabOrder = 1
    end
    object lblThumbWidth: TLabel
      Left = 8
      Top = 67
      Width = 200
      Height = 15
      Caption = 'Thumbnail &width (pixels):'
      FocusControl = edtThumbWidth
    end
    object edtThumbWidth: TEdit
      Left = 232
      Top = 64
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 2
      Text = '160'
    end
    object udThumbWidth: TUpDown
      Left = 289
      Top = 64
      Width = 16
      Height = 23
      Associate = edtThumbWidth
      Min = 40
      Max = 800
      Increment = 10
      Position = 160
      TabOrder = 3
      Thousands = False
    end
    object lblThumbHeight: TLabel
      Left = 8
      Top = 99
      Width = 200
      Height = 15
      Caption = 'Thumbnail &height (pixels):'
      FocusControl = edtThumbHeight
    end
    object edtThumbHeight: TEdit
      Left = 232
      Top = 96
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 4
      Text = '100'
    end
    object udThumbHeight: TUpDown
      Left = 289
      Top = 96
      Width = 16
      Height = 23
      Associate = edtThumbHeight
      Min = 20
      Max = 800
      Increment = 10
      Position = 100
      TabOrder = 5
      Thousands = False
    end
    object lblZoomPercent: TLabel
      Left = 8
      Top = 131
      Width = 200
      Height = 15
      Caption = '&Zoom step (percent):'
      FocusControl = edtZoomPercent
    end
    object edtZoomPercent: TEdit
      Left = 232
      Top = 128
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 6
      Text = '20'
    end
    object udZoomPercent: TUpDown
      Left = 289
      Top = 128
      Width = 16
      Height = 23
      Associate = edtZoomPercent
      Min = 5
      Max = 100
      Increment = 5
      Position = 20
      TabOrder = 7
      Thousands = False
    end
    object lblLayout: TLabel
      Left = 8
      Top = 163
      Width = 200
      Height = 15
      Caption = '&Layout:'
      FocusControl = cboLayout
    end
    object cboLayout: TComboBox
      Left = 232
      Top = 160
      Width = 240
      Height = 23
      Style = csDropDownList
      TabOrder = 8
      OnChange = cboLayoutChange
      Items.Strings = (
        'As many to a row as fit'
        'All on one row'
        'A fixed number to a row')
    end
    object lblPerRow: TLabel
      Left = 8
      Top = 195
      Width = 200
      Height = 15
      Caption = 'Thumbnails to a &row:'
      FocusControl = edtPerRow
    end
    object edtPerRow: TEdit
      Left = 232
      Top = 192
      Width = 57
      Height = 23
      NumbersOnly = True
      TabOrder = 9
      Text = '4'
    end
    object udPerRow: TUpDown
      Left = 289
      Top = 192
      Width = 16
      Height = 23
      Associate = edtPerRow
      Min = 1
      Max = 50
      Increment = 1
      Position = 4
      TabOrder = 10
      Thousands = False
    end
    object cbxShowPreview: TCheckBox
      Left = 8
      Top = 229
      Width = 480
      Height = 17
      Caption = '&Show a larger picture of the form under the mouse'
      TabOrder = 11
      OnClick = cbxShowPreviewClick
    end
    object cbxPreviewNeedsCtrl: TCheckBox
      Left = 24
      Top = 253
      Width = 464
      Height = 17
      Caption = 'Only while C&trl is held'
      TabOrder = 12
    end
    object cbxProjectInCaption: TCheckBox
      Left = 8
      Top = 277
      Width = 480
      Height = 17
      Caption = 'Show the project''s &name in the window''s caption'
      TabOrder = 13
    end
    object lblMessages: TLabel
      Left = 8
      Top = 312
      Width = 200
      Height = 15
      Caption = '&Messages:'
      FocusControl = cboMessages
    end
    object cboMessages: TComboBox
      Left = 232
      Top = 309
      Width = 240
      Height = 23
      Style = csDropDownList
      TabOrder = 14
      Items.Strings = (
        'None'
        'What went wrong'
        'What went wrong, and what it does')
    end
    object lblPictureFolder: TLabel
      Left = 8
      Top = 341
      Width = 480
      Height = 15
      Caption = '&Pictures folder (empty for the default):'
      FocusControl = edtPictureFolder
    end
    object edtPictureFolder: TEdit
      Left = 8
      Top = 360
      Width = 480
      Height = 23
      TabOrder = 15
    end
    object lblNote: TLabel
      Left = 8
      Top = 392
      Width = 480
      Height = 30
      Caption =
        'Pictures already taken stay where they were taken: in another folder they are taken again. The shortcut that opens the window is on the Key Bindings page.'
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
        'Pictures of the project''s forms, frames and data modules, in a window of their own (View > Visual Forms). Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
