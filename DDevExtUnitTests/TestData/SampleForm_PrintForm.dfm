object PrintForm: TPrintForm
  Left = 0
  Top = 0
  Caption = 'Print the planting list'
  ClientHeight = 220
  ClientWidth = 360
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnDestroy = FormDestroy
  TextHeight = 15
  object btnPrint: TButton
    Left = 16
    Top = 176
    Width = 100
    Height = 28
    Caption = '&Print'
    TabOrder = 0
    OnClick = btnPrintClick
  end
  object qryBeds: TFDQuery
    Active = False
    Connection = GardenModule.conGarden
    SQL.Strings = (
      'select BedID, Name, Planted'
      '  from Beds'
      ' where Season = :Season')
    Left = 40
    Top = 24
    ParamData = <
      item
        Name = 'SEASON'
        DataType = ftInteger
        ParamType = ptInput
        Value = 0
      end>
    object qryBedsBedID: TIntegerField
      DisplayLabel = 'BedID'
      FieldName = 'BedID'
    end
    object qryBedsName: TStringField
      DisplayLabel = 'Name'
      FieldName = 'Name'
      Size = 60
    end
    object qryBedsPlanted: TDateField
      DisplayLabel = 'Planted'
      FieldName = 'Planted'
    end
  end
  object dsBeds: TDataSource
    DataSet = qryBeds
    Left = 120
    Top = 24
  end
  object rptBeds: TppReport
    AutoStop = False
    PrinterSetup.DocumentName = 'Beds'
    PrinterSetup.PaperName = 'A4'
    Left = 200
    Top = 24
    Version = '1.0'
    mmColumnWidth = 0
    object banHeader: TppHeaderBand
      Background.Brush.Style = bsClear
      mmBottomOffset = 0
      mmHeight = 13229
      mmPrintPosition = 0
      object txtHeader0: TppLabel
        Caption = 'Header 0'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 2000
        mmTop = 2117
        mmWidth = 25000
        BandType = 0
      end
      object txtHeader1: TppLabel
        Caption = 'Header 1'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 32000
        mmTop = 2117
        mmWidth = 25000
        BandType = 1
      end
      object txtHeader2: TppLabel
        Caption = 'Header 2'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 62000
        mmTop = 2117
        mmWidth = 25000
        BandType = 2
      end
    end
    object banDetail: TppDetailBand
      Background.Brush.Style = bsClear
      mmBottomOffset = 0
      mmHeight = 13229
      mmPrintPosition = 0
      object txtDetail0: TppLabel
        Caption = 'Detail 0'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 2000
        mmTop = 2117
        mmWidth = 25000
        BandType = 0
      end
      object txtDetail1: TppLabel
        Caption = 'Detail 1'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 32000
        mmTop = 2117
        mmWidth = 25000
        BandType = 1
      end
      object txtDetail2: TppLabel
        Caption = 'Detail 2'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 62000
        mmTop = 2117
        mmWidth = 25000
        BandType = 2
      end
    end
    object banFooter: TppFooterBand
      Background.Brush.Style = bsClear
      mmBottomOffset = 0
      mmHeight = 13229
      mmPrintPosition = 0
      object txtFooter0: TppLabel
        Caption = 'Footer 0'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 2000
        mmTop = 2117
        mmWidth = 25000
        BandType = 0
      end
      object txtFooter1: TppLabel
        Caption = 'Footer 1'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 32000
        mmTop = 2117
        mmWidth = 25000
        BandType = 1
      end
      object txtFooter2: TppLabel
        Caption = 'Footer 2'
        Font.Style = [fsBold, fsItalic]
        mmHeight = 3969
        mmLeft = 62000
        mmTop = 2117
        mmWidth = 25000
        BandType = 2
      end
    end
  end
end
