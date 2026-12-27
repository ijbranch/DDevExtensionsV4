object LoginDialog: TLoginDialog
  Left = 0
  Top = 0
  Caption = 'Sign in to the greenhouse'
  ClientHeight = 330
  ClientWidth = 420
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  BorderStyle = bsDialog
  OnClose = FormClose
  TextHeight = 15
  object pgcMain: TPageControl
    Left = 8
    Top = 8
    Width = 404
    Height = 270
    ActivePage = tabLocal
    TabOrder = 0
    object tabLocal: TTabSheet
      Caption = '&Local'
      object grpLocal1: TGroupBox
        Left = 8
        Top = 8
        Width = 376
        Height = 108
        Caption = ' Local settings (1) '
        TabOrder = 0
        object lblLocal0Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtLocal0Name
        end
        object edtLocal0Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblLocal0Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtLocal0Place
        end
        object edtLocal0Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
      object grpLocal2: TGroupBox
        Left = 8
        Top = 124
        Width = 376
        Height = 108
        Caption = ' Local settings (2) '
        TabOrder = 1
        object lblLocal1Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtLocal1Name
        end
        object edtLocal1Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblLocal1Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtLocal1Place
        end
        object edtLocal1Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
    end
    object tabRemote: TTabSheet
      Caption = '&Remote'
      ImageIndex = 1
      object grpRemote1: TGroupBox
        Left = 8
        Top = 8
        Width = 376
        Height = 108
        Caption = ' Remote settings (1) '
        TabOrder = 0
        object lblRemote0Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtRemote0Name
        end
        object edtRemote0Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblRemote0Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtRemote0Place
        end
        object edtRemote0Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
      object grpRemote2: TGroupBox
        Left = 8
        Top = 124
        Width = 376
        Height = 108
        Caption = ' Remote settings (2) '
        TabOrder = 1
        object lblRemote1Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtRemote1Name
        end
        object edtRemote1Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblRemote1Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtRemote1Place
        end
        object edtRemote1Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
    end
    object tabOptions: TTabSheet
      Caption = '&Options'
      ImageIndex = 2
      object grpOptions1: TGroupBox
        Left = 8
        Top = 8
        Width = 376
        Height = 108
        Caption = ' Options settings (1) '
        TabOrder = 0
        object lblOptions0Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtOptions0Name
        end
        object edtOptions0Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblOptions0Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtOptions0Place
        end
        object edtOptions0Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
      object grpOptions2: TGroupBox
        Left = 8
        Top = 124
        Width = 376
        Height = 108
        Caption = ' Options settings (2) '
        TabOrder = 1
        object lblOptions1Name: TLabel
          Left = 12
          Top = 28
          Width = 60
          Height = 15
          Caption = 'Name:'
          FocusControl = edtOptions1Name
        end
        object edtOptions1Name: TEdit
          Left = 84
          Top = 24
          Width = 270
          Height = 23
          TabOrder = 0
          Text = ''
        end
        object lblOptions1Place: TLabel
          Left = 12
          Top = 60
          Width = 60
          Height = 15
          Caption = 'Place:'
          FocusControl = edtOptions1Place
        end
        object edtOptions1Place: TEdit
          Left = 84
          Top = 56
          Width = 270
          Height = 23
          TabOrder = 1
          Text = ''
        end
      end
    end
  end
  inline fraStatus: TfraStatus
    Left = 8
    Top = 284
    Width = 180
    Height = 32
    TabOrder = 3
    inherited lblState: TLabel
      Width = 120
      ExplicitWidth = 120
    end
  end
  object btnOK: TButton
    Left = 236
    Top = 290
    Width = 84
    Height = 28
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 328
    Top = 290
    Width = 84
    Height = 28
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
