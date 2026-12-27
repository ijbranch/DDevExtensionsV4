object StatusViewer: TStatusViewer
  Left = 0
  Top = 0
  Caption = 'History of the beds'
  ClientHeight = 600
  ClientWidth = 900
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  Constraints.MinWidth = 800
  OnResize = FormResize
  TextHeight = 15
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 900
    Height = 60
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object pnlFilter0: TPanel
      Left = 8
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 0
      object cboFilter0: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (0)'
          'Row [0]')
      end
    end
    object pnlFilter1: TPanel
      Left = 154
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 1
      object cboFilter1: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (1)'
          'Row [1]')
      end
    end
    object pnlFilter2: TPanel
      Left = 300
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 2
      object cboFilter2: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (2)'
          'Row [2]')
      end
    end
    object pnlFilter3: TPanel
      Left = 446
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 3
      object cboFilter3: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (3)'
          'Row [3]')
      end
    end
    object pnlFilter4: TPanel
      Left = 592
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 4
      object cboFilter4: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (4)'
          'Row [4]')
      end
    end
    object pnlFilter5: TPanel
      Left = 738
      Top = 8
      Width = 140
      Height = 44
      BevelKind = bkFlat
      TabOrder = 5
      object cboFilter5: TComboBox
        Left = 4
        Top = 8
        Width = 128
        Height = 23
        Style = csDropDownList
        ItemIndex = 0
        TabOrder = 0
        Text = 'All'
        Items.Strings = (
          'All'
          'Bed (5)'
          'Row [5]')
      end
    end
  end
  object grdHistory: TDBGrid
    Left = 0
    Top = 60
    Width = 900
    Height = 480
    Align = alClient
    DataSource = dsHistory
    Options = [dgTitles, dgIndicator, dgColLines, dgRowLines, dgTabs, dgCancelOnExit]
    TabOrder = 1
    TitleFont.Style = [fsBold]
    Columns = <
      item
        Expanded = False
        FieldName = 'When'
        Title.Caption = 'When'#9'0'#9
        Width = 60
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Who'
        Title.Caption = 'Who'#9'1'#9
        Width = 65
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Bed'
        Title.Caption = 'Bed'#9'2'#9
        Width = 70
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Action'
        Title.Caption = 'Action'#9'3'#9
        Width = 75
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Before'
        Title.Caption = 'Before'#9'4'#9
        Width = 80
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'After'
        Title.Caption = 'After'#9'5'#9
        Width = 85
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Notes'
        Title.Caption = 'Notes'#9'6'#9
        Width = 90
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Weather'
        Title.Caption = 'Weather'#9'7'#9
        Width = 95
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Rain'
        Title.Caption = 'Rain'#9'8'#9
        Width = 100
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Sun'
        Title.Caption = 'Sun'#9'9'#9
        Width = 105
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Wind'
        Title.Caption = 'Wind'#9'10'#9
        Width = 110
        Visible = True
      end
      item
        Expanded = False
        FieldName = 'Checked'
        Title.Caption = 'Checked'#9'11'#9
        Width = 115
        Visible = True
      end>
  end
  object stbMain: TStatusBar
    Left = 0
    Top = 580
    Width = 900
    Height = 20
    Panels = <
      item
        Width = 300
      end
      item
        Width = 50
      end>
  end
  object aclMain: TActionList
    Left = 720
    Top = 120
    object actRefresh: TAction
      Category = 'View'
      Caption = '&Refresh...'
      ShortCut = 112
      OnExecute = actRefreshExecute
    end
    object actExport: TAction
      Category = 'View'
      Caption = '&Export...'
      ShortCut = 113
      OnExecute = actExportExecute
    end
    object actFind: TAction
      Category = 'View'
      Caption = '&Find...'
      ShortCut = 114
      OnExecute = actFindExecute
    end
    object actClear: TAction
      Category = 'View'
      Caption = '&Clear...'
      ShortCut = 115
      OnExecute = actClearExecute
    end
    object actFirst: TAction
      Category = 'View'
      Caption = '&First...'
      ShortCut = 116
      OnExecute = actFirstExecute
    end
    object actLast: TAction
      Category = 'View'
      Caption = '&Last...'
      ShortCut = 117
      OnExecute = actLastExecute
    end
    object actNext: TAction
      Category = 'View'
      Caption = '&Next...'
      ShortCut = 118
      OnExecute = actNextExecute
    end
    object actPrior: TAction
      Category = 'View'
      Caption = '&Prior...'
      ShortCut = 119
      OnExecute = actPriorExecute
    end
  end
  object mnuGrid: TPopupMenu
    Left = 800
    Top = 120
    object mniRefresh: TMenuItem
      Action = actRefresh
      object mniRefreshSub: TMenuItem
        Caption = '-'
      end
    end
    object mniExport: TMenuItem
      Action = actExport
      object mniExportSub: TMenuItem
        Caption = '-'
      end
    end
    object mniFind: TMenuItem
      Action = actFind
      object mniFindSub: TMenuItem
        Caption = '-'
      end
    end
  end
  object dsHistory: TDataSource
    DataSet = GardenModule.qryHistory
    OnDataChange = dsHistoryDataChange
    Left = 640
    Top = 120
  end
end
