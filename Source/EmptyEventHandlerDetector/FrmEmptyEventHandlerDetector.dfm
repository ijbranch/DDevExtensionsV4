inherited FormEmptyEventHandlerDetector: TFormEmptyEventHandlerDetector
  Caption = 'Empty Event Handler Detector'
  ClientHeight = 450
  ClientWidth = 700
  Position = poScreenCenter
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 700
    Height = 62
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      700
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
      Width = 684
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'lblSummary'
      EllipsisPosition = epEndEllipsis
      ParentShowHint = False
      ShowHint = True
      Visible = False
    end
    object btnScan: TBitBtn
      Left = 8
      Top = 8
      Width = 89
      Height = 25
      Caption = '&Scan Project'
      TabOrder = 0
      OnClick = btnScanClick
    end
    object btnExport: TBitBtn
      Left = 103
      Top = 8
      Width = 75
      Height = 25
      Caption = '&Export...'
      TabOrder = 1
      OnClick = btnExportClick
    end
  end
  object pnlBottom: TGridPanel
    Left = 0
    Top = 409
    Width = 700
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
        Column = 1
        Control = btnClose
        Row = 0
      end>
    RowCollection = <
      item
        Value = 100.000000000000000000
      end>
    TabOrder = 1
    object btnClose: TBitBtn
      AlignWithMargins = True
      Left = 617
      Top = 8
      Width = 75
      Height = 25
      Cancel = True
      Caption = 'C&lose'
      TabOrder = 0
      OnClick = btnCloseClick
    end
  end
  object ListView: TListView
    Left = 0
    Top = 62
    Width = 700
    Height = 347
    Align = alClient
    Columns = <
      item
        Caption = 'Unit'
        Width = 150
      end
      item
        Caption = 'Method'
        Width = 250
      end
      item
        Caption = 'Line'
        Width = 60
      end
      item
        Caption = 'File'
        Width = 220
      end>
    GridLines = True
    MultiSelect = True
    ReadOnly = True
    RowSelect = True
    PopupMenu = PopupMenu
    TabOrder = 2
    ViewStyle = vsReport
    OnDblClick = ListViewDblClick
  end
  object PopupMenu: TPopupMenu
    Left = 344
    Top = 160
    object mnuOpenFile: TMenuItem
      Caption = '&Open File'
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
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Title = 'Export Empty Event Handlers'
    Left = 408
    Top = 160
  end
end
