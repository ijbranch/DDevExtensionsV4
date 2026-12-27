inherited FormCodeQualityAnalyzer: TFormCodeQualityAnalyzer
  Caption = 'Code Quality Analyser'
  ClientHeight = 450
  ClientWidth = 750
  Position = poMainFormCenter
  OnClose = FormClose
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 13
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 750
    Height = 62
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      750
      62)
    object lblProgress: TLabel
      Left = 8
      Top = 42
      Width = 60
      Height = 13
      Caption = 'lblProgress'
      Visible = False
    end
    object lblSummary: TLabel
      Left = 8
      Top = 42
      Width = 734
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'lblSummary'
      EllipsisPosition = epEndEllipsis
      ParentShowHint = False
      ShowHint = True
      Visible = False
    end
    object lblCategory: TLabel
      Left = 370
      Top = 14
      Width = 49
      Height = 13
      Caption = 'Category:'
    end
    object lblSeverity: TLabel
      Left = 580
      Top = 14
      Width = 44
      Height = 13
      Caption = 'Severity:'
    end
    object btnScan: TBitBtn
      Left = 8
      Top = 8
      Width = 100
      Height = 25
      Caption = '&Check Project'
      TabOrder = 0
      OnClick = btnScanClick
    end
    object btnCancelScan: TBitBtn
      Left = 8
      Top = 8
      Width = 100
      Height = 25
      Caption = '&Cancel Scan'
      Visible = False
      OnClick = btnCancelScanClick
    end
    object cboCategory: TComboBox
      Left = 425
      Top = 10
      Width = 140
      Height = 21
      Style = csDropDownList
      TabOrder = 1
      OnChange = cboCategoryChange
    end
    object cboSeverity: TComboBox
      Left = 630
      Top = 10
      Width = 100
      Height = 21
      Style = csDropDownList
      TabOrder = 2
      OnChange = cboSeverityChange
    end
  end
  object pnlBottom: TGridPanel
    Left = 0
    Top = 409
    Width = 750
    Height = 41
    Align = alBottom
    BevelOuter = bvNone
    ColumnCollection = <
      item
        Value = 50.000000000000000000
      end
      item
        Value = 50.000000000000000000
      end>
    ControlCollection = <
      item
        Column = 0
        Control = btnExport
        Row = 0
      end
      item
        Column = 1
        Control = btnClose
        Row = 0
      end>
    RowCollection = <
      item
        Value = 100.000000000000000000
      end>
    TabOrder = 1
    object btnExport: TBitBtn
      AlignWithMargins = True
      Left = 4
      Top = 8
      Width = 90
      Height = 25
      Caption = '&Export CSV...'
      TabOrder = 0
      OnClick = btnExportClick
    end
    object btnClose: TBitBtn
      AlignWithMargins = True
      Left = 660
      Top = 8
      Width = 75
      Height = 25
      Cancel = True
      Caption = 'C&lose'
      TabOrder = 1
      OnClick = btnCloseClick
    end
  end
  object ListView: TListView
    Left = 0
    Top = 62
    Width = 750
    Height = 347
    Align = alClient
    Columns = <
      item
        Caption = 'Unit'
        Width = 120
      end
      item
        Alignment = taCenter
        Caption = 'Line'
        Width = 50
      end
      item
        Caption = 'Category'
        Width = 110
      end
      item
        Caption = 'Severity'
        Width = 60
      end
      item
        Caption = 'Description'
        Width = 300
      end
      item
        Caption = 'File'
        Width = 100
      end>
    DoubleBuffered = True
    HideSelection = False
    MultiSelect = True
    OwnerData = True
    ReadOnly = True
    RowSelect = True
    ParentDoubleBuffered = False
    PopupMenu = PopupMenu
    TabOrder = 2
    ViewStyle = vsReport
    OnColumnClick = ListViewColumnClick
    OnData = ListViewData
    OnDataFind = ListViewDataFind
    OnDblClick = ListViewDblClick
  end
  object PopupMenu: TPopupMenu
    Left = 344
    Top = 200
    object mnuOpenFile: TMenuItem
      Caption = '&Open File'
      Default = True
      OnClick = mnuOpenFileClick
    end
    object N1: TMenuItem
      Caption = '-'
    end
    object mnuCopyToClipboard: TMenuItem
      Caption = '&Copy to Clipboard'
      OnClick = mnuCopyToClipboardClick
    end
  end
  object SaveDialog: TSaveDialog
    DefaultExt = 'csv'
    Filter = 'CSV Files (*.csv)|*.csv|All Files (*.*)|*.*'
    Title = 'Export to CSV'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 408
    Top = 200
  end
end
