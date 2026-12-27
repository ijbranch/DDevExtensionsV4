object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Sample App'
  ClientHeight = 300
  ClientWidth = 460
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnCreate = FormCreate
  TextHeight = 15
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 460
    Height = 49
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblCustomer: TLabel
      Left = 12
      Top = 16
      Width = 52
      Height = 15
      Caption = 'Customer'
    end
    object edtCustomer: TEdit
      Left = 76
      Top = 13
      Width = 180
      Height = 23
      TabOrder = 0
    end
    object btnFind: TButton
      Left = 268
      Top = 12
      Width = 80
      Height = 25
      Caption = 'Find'
      TabOrder = 1
      OnClick = btnFindClick
    end
    object btnInvoice: TButton
      Left = 360
      Top = 12
      Width = 80
      Height = 25
      Caption = 'Invoice'
      TabOrder = 2
      OnClick = btnInvoiceClick
    end
  end
  object lstOrders: TListBox
    Left = 0
    Top = 49
    Width = 460
    Height = 251
    Align = alClient
    ItemHeight = 15
    TabOrder = 1
  end
end
