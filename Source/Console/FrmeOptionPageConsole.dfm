inherited FrameOptionPageConsole: TFrameOptionPageConsole
  Width = 507
  Height = 330
  TabStop = True
  inherited pnlClient: TPanel
    Width = 507
    Height = 281
    object lblShell: TLabel
      Left = 8
      Top = 8
      Width = 230
      Height = 15
      Caption = 'Shell ( used the next time the console starts ):'
    end
    object lblTextColor: TLabel
      Left = 8
      Top = 151
      Width = 61
      Height = 15
      Caption = '&Text colour:'
      FocusControl = cbTextColor
    end
    object lblBackColor: TLabel
      Left = 8
      Top = 181
      Width = 67
      Height = 15
      Caption = '&Background:'
      FocusControl = cbBackColor
    end
    object rbCmd: TRadioButton
      Left = 16
      Top = 30
      Width = 400
      Height = 19
      Caption = '&Command Prompt (cmd)'
      TabOrder = 0
    end
    object rbWindowsPowerShell: TRadioButton
      Left = 16
      Top = 54
      Width = 400
      Height = 19
      Caption = '&Windows PowerShell'
      TabOrder = 1
    end
    object rbPowerShell: TRadioButton
      Left = 16
      Top = 78
      Width = 400
      Height = 19
      Caption = '&PowerShell 7 (pwsh)'
      TabOrder = 2
    end
    object btnFont: TBitBtn
      Left = 8
      Top = 110
      Width = 90
      Height = 25
      Caption = '&Font...'
      TabOrder = 3
      OnClick = btnFontClick
    end
    object cbTextColor: TColorBox
      Left = 118
      Top = 148
      Width = 160
      Height = 22
      Style = [cbStandardColors, cbExtendedColors, cbCustomColor, cbPrettyNames]
      TabOrder = 4
      OnChange = ColorChange
    end
    object cbBackColor: TColorBox
      Left = 118
      Top = 178
      Width = 160
      Height = 22
      Style = [cbStandardColors, cbExtendedColors, cbCustomColor, cbPrettyNames]
      TabOrder = 5
      OnChange = ColorChange
    end
    object pnlSample: TPanel
      Left = 8
      Top = 214
      Width = 400
      Height = 48
      BevelOuter = bvNone
      Caption = 'C:\Projects> dir'
      ParentBackground = False
      StyleElements = []
      TabOrder = 6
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
        'A command prompt or PowerShell inside the IDE: View > Tool Windows > Console, and Run > Run in Console to make the active project and run it there with its Run Parameters. Idea from XE Plus Pack by Jeremy North.'
    end
  end
end
