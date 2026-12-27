inherited FormUnreachableCodeDetector: TFormUnreachableCodeDetector
  Caption = 'Unreachable Code Detector'
  ClientHeight = 450
  ClientWidth = 750
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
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
      Width = 734
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ParentShowHint = False
      ShowHint = True
    end
    object lblFilter: TLabel
      Left = 136
      Top = 14
      Width = 28
      Height = 13
      Caption = '&Filter:'
      FocusControl = cmbFilter
    end
    object lblProject: TLabel
      Left = 312
      Top = 14
      Width = 3
      Height = 13
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clNavy
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object btnScan: TBitBtn
      Left = 8
      Top = 8
      Width = 113
      Height = 25
      Caption = '&Scan Project'
      TabOrder = 0
      OnClick = btnScanClick
    end
    object cmbFilter: TComboBox
      Left = 170
      Top = 10
      Width = 130
      Height = 21
      Style = csDropDownList
      TabOrder = 1
      OnChange = cmbFilterChange
    end
  end
  object pnlBottom: TPanel
    Left = 0
    Top = 401
    Width = 750
    Height = 49
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    DesignSize = (
      750
      49)
    object lblCount: TLabel
      Left = 96
      Top = 18
      Width = 3
      Height = 13
    end
    object btnExport: TBitBtn
      Left = 8
      Top = 12
      Width = 75
      Height = 25
      Caption = '&Export CSV'
      TabOrder = 0
      OnClick = btnExportClick
    end
    object btnClose: TBitBtn
      Left = 667
      Top = 12
      Width = 75
      Height = 25
      Anchors = [akTop, akRight]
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
    Height = 339
    Align = alClient
    Columns = <
      item
        Caption = 'Unit'
        Width = 150
      end
      item
        Caption = 'Line'
        Width = 60
      end
      item
        Caption = 'Reason'
        Width = 100
      end
      item
        Caption = 'Code Preview'
        Width = 400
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
    Left = 328
    Top = 200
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
    FileName = 'UnreachableCode.csv'
    Filter = 'CSV Files (*.csv)|*.csv|All Files (*.*)|*.*'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Title = 'Export Unreachable Code'
    Left = 392
    Top = 200
  end
end
