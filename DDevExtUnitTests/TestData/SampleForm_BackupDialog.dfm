object BackupDialog: TBackupDialog
  Left = 0
  Top = 0
  Caption = 'Back up the garden records'
  ClientHeight = 460
  ClientWidth = 620
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnShow = FormShow
  TextHeight = 15
  object lblTitle: TLabel
    Left = 16
    Top = 12
    Width = 300
    Height = 17
    Caption = 'Choose what to save (weekly set)'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object memHelp: TMemo
    Left = 16
    Top = 40
    Width = 588
    Height = 250
    Lines.Strings = (
      'Step 1: pick the folder [0] and press ''Next >'' to go on; it''s kept for ' +
        '30 days (at most), then <removed>.'
      'Step 2: pick the folder [1] and press ''Next >'' to go on; it''s kept for ' +
        '31 days (at most), then <removed>.'
      'Step 3: pick the folder [2] and press ''Next >'' to go on; it''s kept for ' +
        '32 days (at most), then <removed>.'
      'Step 4: pick the folder [3] and press ''Next >'' to go on; it''s kept for ' +
        '33 days (at most), then <removed>.'
      'Step 5: pick the folder [4] and press ''Next >'' to go on; it''s kept for ' +
        '34 days (at most), then <removed>.'
      'Step 6: pick the folder [5] and press ''Next >'' to go on; it''s kept for ' +
        '35 days (at most), then <removed>.'
      'Step 7: pick the folder [6] and press ''Next >'' to go on; it''s kept for ' +
        '36 days (at most), then <removed>.'
      'Step 8: pick the folder [7] and press ''Next >'' to go on; it''s kept for ' +
        '37 days (at most), then <removed>.'
      'Step 9: pick the folder [8] and press ''Next >'' to go on; it''s kept for ' +
        '38 days (at most), then <removed>.'
      'Step 10: pick the folder [9] and press ''Next >'' to go on; it''s kept for ' +
        '39 days (at most), then <removed>.'
      'Step 11: pick the folder [10] and press ''Next >'' to go on; it''s kept for ' +
        '40 days (at most), then <removed>.'
      'Step 12: pick the folder [11] and press ''Next >'' to go on; it''s kept for ' +
        '41 days (at most), then <removed>.'
      'Step 13: pick the folder [12] and press ''Next >'' to go on; it''s kept for ' +
        '42 days (at most), then <removed>.'
      'Step 14: pick the folder [13] and press ''Next >'' to go on; it''s kept for ' +
        '43 days (at most), then <removed>.'
      'Step 15: pick the folder [14] and press ''Next >'' to go on; it''s kept for ' +
        '44 days (at most), then <removed>.'
      'Step 16: pick the folder [15] and press ''Next >'' to go on; it''s kept for ' +
        '45 days (at most), then <removed>.'
      'Step 17: pick the folder [16] and press ''Next >'' to go on; it''s kept for ' +
        '46 days (at most), then <removed>.'
      'Step 18: pick the folder [17] and press ''Next >'' to go on; it''s kept for ' +
        '47 days (at most), then <removed>.'
      'Step 19: pick the folder [18] and press ''Next >'' to go on; it''s kept for ' +
        '48 days (at most), then <removed>.'
      'Step 20: pick the folder [19] and press ''Next >'' to go on; it''s kept for ' +
        '49 days (at most), then <removed>.'
      'Step 21: pick the folder [20] and press ''Next >'' to go on; it''s kept for ' +
        '50 days (at most), then <removed>.'
      'Step 22: pick the folder [21] and press ''Next >'' to go on; it''s kept for ' +
        '51 days (at most), then <removed>.'
      'Step 23: pick the folder [22] and press ''Next >'' to go on; it''s kept for ' +
        '52 days (at most), then <removed>.'
      'Step 24: pick the folder [23] and press ''Next >'' to go on; it''s kept for ' +
        '53 days (at most), then <removed>.'
      'Step 25: pick the folder [24] and press ''Next >'' to go on; it''s kept for ' +
        '54 days (at most), then <removed>.'
      'Step 26: pick the folder [25] and press ''Next >'' to go on; it''s kept for ' +
        '55 days (at most), then <removed>.'
      'Step 27: pick the folder [26] and press ''Next >'' to go on; it''s kept for ' +
        '56 days (at most), then <removed>.'
      'Step 28: pick the folder [27] and press ''Next >'' to go on; it''s kept for ' +
        '57 days (at most), then <removed>.'
      'Step 29: pick the folder [28] and press ''Next >'' to go on; it''s kept for ' +
        '58 days (at most), then <removed>.'
      'Step 30: pick the folder [29] and press ''Next >'' to go on; it''s kept for ' +
        '59 days (at most), then <removed>.'
      'Step 31: pick the folder [30] and press ''Next >'' to go on; it''s kept for ' +
        '60 days (at most), then <removed>.'
      'Step 32: pick the folder [31] and press ''Next >'' to go on; it''s kept for ' +
        '61 days (at most), then <removed>.'
      'Step 33: pick the folder [32] and press ''Next >'' to go on; it''s kept for ' +
        '62 days (at most), then <removed>.'
      'Step 34: pick the folder [33] and press ''Next >'' to go on; it''s kept for ' +
        '63 days (at most), then <removed>.'
      'Step 35: pick the folder [34] and press ''Next >'' to go on; it''s kept for ' +
        '64 days (at most), then <removed>.'
      'Step 36: pick the folder [35] and press ''Next >'' to go on; it''s kept for ' +
        '65 days (at most), then <removed>.'
      'Step 37: pick the folder [36] and press ''Next >'' to go on; it''s kept for ' +
        '66 days (at most), then <removed>.'
      'Step 38: pick the folder [37] and press ''Next >'' to go on; it''s kept for ' +
        '67 days (at most), then <removed>.'
      'Step 39: pick the folder [38] and press ''Next >'' to go on; it''s kept for ' +
        '68 days (at most), then <removed>.'
      'Step 40: pick the folder [39] and press ''Next >'' to go on; it''s kept for ' +
        '69 days (at most), then <removed>.'
      'Step 41: pick the folder [40] and press ''Next >'' to go on; it''s kept for ' +
        '70 days (at most), then <removed>.'
      'Step 42: pick the folder [41] and press ''Next >'' to go on; it''s kept for ' +
        '71 days (at most), then <removed>.'
      'Step 43: pick the folder [42] and press ''Next >'' to go on; it''s kept for ' +
        '72 days (at most), then <removed>.'
      'Step 44: pick the folder [43] and press ''Next >'' to go on; it''s kept for ' +
        '73 days (at most), then <removed>.'
      'Step 45: pick the folder [44] and press ''Next >'' to go on; it''s kept for ' +
        '74 days (at most), then <removed>.'
      'Step 46: pick the folder [45] and press ''Next >'' to go on; it''s kept for ' +
        '75 days (at most), then <removed>.'
      'Step 47: pick the folder [46] and press ''Next >'' to go on; it''s kept for ' +
        '76 days (at most), then <removed>.'
      'Step 48: pick the folder [47] and press ''Next >'' to go on; it''s kept for ' +
        '77 days (at most), then <removed>.'
      'Step 49: pick the folder [48] and press ''Next >'' to go on; it''s kept for ' +
        '78 days (at most), then <removed>.'
      'Step 50: pick the folder [49] and press ''Next >'' to go on; it''s kept for ' +
        '79 days (at most), then <removed>.'
      'Step 51: pick the folder [50] and press ''Next >'' to go on; it''s kept for ' +
        '80 days (at most), then <removed>.'
      'Step 52: pick the folder [51] and press ''Next >'' to go on; it''s kept for ' +
        '81 days (at most), then <removed>.'
      'Step 53: pick the folder [52] and press ''Next >'' to go on; it''s kept for ' +
        '82 days (at most), then <removed>.'
      'Step 54: pick the folder [53] and press ''Next >'' to go on; it''s kept for ' +
        '83 days (at most), then <removed>.'
      'Step 55: pick the folder [54] and press ''Next >'' to go on; it''s kept for ' +
        '84 days (at most), then <removed>.'
      'Step 56: pick the folder [55] and press ''Next >'' to go on; it''s kept for ' +
        '85 days (at most), then <removed>.'
      'Step 57: pick the folder [56] and press ''Next >'' to go on; it''s kept for ' +
        '86 days (at most), then <removed>.'
      'Step 58: pick the folder [57] and press ''Next >'' to go on; it''s kept for ' +
        '87 days (at most), then <removed>.'
      'Step 59: pick the folder [58] and press ''Next >'' to go on; it''s kept for ' +
        '88 days (at most), then <removed>.'
      'Step 60: pick the folder [59] and press ''Next >'' to go on; it''s kept for ' +
        '89 days (at most), then <removed>.')
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 0
  end
  object dlgSave: TSaveDialog
    Filter =
      'Garden records 0 (*.g00)|*.g00|'#13#10'Note {0}:'#9'kept = yes' +
      'Garden records 1 (*.g01)|*.g01|'#13#10'Note {1}:'#9'kept = yes' +
      'Garden records 2 (*.g02)|*.g02|'#13#10'Note {2}:'#9'kept = yes' +
      'Garden records 3 (*.g03)|*.g03|'#13#10'Note {3}:'#9'kept = yes' +
      'Garden records 4 (*.g04)|*.g04|'#13#10'Note {4}:'#9'kept = yes' +
      'Garden records 5 (*.g05)|*.g05|'#13#10'Note {5}:'#9'kept = yes' +
      'Garden records 6 (*.g06)|*.g06|'#13#10'Note {6}:'#9'kept = yes' +
      'Garden records 7 (*.g07)|*.g07|'#13#10'Note {7}:'#9'kept = yes' +
      'Garden records 8 (*.g08)|*.g08|'#13#10'Note {8}:'#9'kept = yes' +
      'Garden records 9 (*.g09)|*.g09|'#13#10'Note {9}:'#9'kept = yes' +
      'Garden records 10 (*.g10)|*.g10|'#13#10'Note {10}:'#9'kept = yes' +
      'Garden records 11 (*.g11)|*.g11|'#13#10'Note {11}:'#9'kept = yes' +
      'Garden records 12 (*.g12)|*.g12|'#13#10'Note {12}:'#9'kept = yes' +
      'Garden records 13 (*.g13)|*.g13|'#13#10'Note {13}:'#9'kept = yes' +
      'Garden records 14 (*.g14)|*.g14|'#13#10'Note {14}:'#9'kept = yes' +
      'Garden records 15 (*.g15)|*.g15|'#13#10'Note {15}:'#9'kept = yes' +
      'Garden records 16 (*.g16)|*.g16|'#13#10'Note {16}:'#9'kept = yes' +
      'Garden records 17 (*.g17)|*.g17|'#13#10'Note {17}:'#9'kept = yes' +
      'Garden records 18 (*.g18)|*.g18|'#13#10'Note {18}:'#9'kept = yes' +
      'Garden records 19 (*.g19)|*.g19|'#13#10'Note {19}:'#9'kept = yes' +
      'Garden records 20 (*.g20)|*.g20|'#13#10'Note {20}:'#9'kept = yes' +
      'Garden records 21 (*.g21)|*.g21|'#13#10'Note {21}:'#9'kept = yes' +
      'Garden records 22 (*.g22)|*.g22|'#13#10'Note {22}:'#9'kept = yes' +
      'Garden records 23 (*.g23)|*.g23|'#13#10'Note {23}:'#9'kept = yes' +
      'Garden records 24 (*.g24)|*.g24|'#13#10'Note {24}:'#9'kept = yes' +
      'Garden records 25 (*.g25)|*.g25|'#13#10'Note {25}:'#9'kept = yes' +
      'Garden records 26 (*.g26)|*.g26|'#13#10'Note {26}:'#9'kept = yes' +
      'Garden records 27 (*.g27)|*.g27|'#13#10'Note {27}:'#9'kept = yes' +
      'Garden records 28 (*.g28)|*.g28|'#13#10'Note {28}:'#9'kept = yes' +
      'Garden records 29 (*.g29)|*.g29|'#13#10'Note {29}:'#9'kept = yes' +
      'Garden records 30 (*.g30)|*.g30|'#13#10'Note {30}:'#9'kept = yes' +
      'Garden records 31 (*.g31)|*.g31|'#13#10'Note {31}:'#9'kept = yes' +
      'Garden records 32 (*.g32)|*.g32|'#13#10'Note {32}:'#9'kept = yes' +
      'Garden records 33 (*.g33)|*.g33|'#13#10'Note {33}:'#9'kept = yes' +
      'Garden records 34 (*.g34)|*.g34|'#13#10'Note {34}:'#9'kept = yes' +
      'Garden records 35 (*.g35)|*.g35|'#13#10'Note {35}:'#9'kept = yes' +
      'Garden records 36 (*.g36)|*.g36|'#13#10'Note {36}:'#9'kept = yes' +
      'Garden records 37 (*.g37)|*.g37|'#13#10'Note {37}:'#9'kept = yes' +
      'Garden records 38 (*.g38)|*.g38|'#13#10'Note {38}:'#9'kept = yes' +
      'Garden records 39 (*.g39)|*.g39|'#13#10'Note {39}:'#9'kept = yes' +
      'All files (*.*)|*.*'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 560
    Top = 400
  end
  object pnlOptions: TPanel
    Left = 16
    Top = 300
    Width = 588
    Height = 100
    Caption = ''
    TabOrder = 1
    object chkPlants: TCheckBox
      Left = 16
      Top = 16
      Width = 170
      Height = 17
      Caption = '&Plants'
      Checked = True
      State = cbChecked
      TabOrder = 0
    end
    object chkBeds: TCheckBox
      Left = 206
      Top = 16
      Width = 170
      Height = 17
      Caption = '&Beds'
      Checked = False
      State = cbUnchecked
      TabOrder = 1
    end
    object chkTools: TCheckBox
      Left = 396
      Top = 16
      Width = 170
      Height = 17
      Caption = '&Tools'
      Checked = True
      State = cbChecked
      TabOrder = 2
    end
    object chkWeather: TCheckBox
      Left = 16
      Top = 52
      Width = 170
      Height = 17
      Caption = '&Weather'
      Checked = False
      State = cbUnchecked
      TabOrder = 3
    end
    object chkHarvest: TCheckBox
      Left = 206
      Top = 52
      Width = 170
      Height = 17
      Caption = '&Harvest'
      Checked = True
      State = cbChecked
      TabOrder = 4
    end
    object chkNotes: TCheckBox
      Left = 396
      Top = 52
      Width = 170
      Height = 17
      Caption = '&Notes'
      Checked = False
      State = cbUnchecked
      TabOrder = 5
    end
  end
  object btnStart: TButton
    Left = 420
    Top = 416
    Width = 88
    Height = 28
    Caption = '&Start'
    Default = True
    TabOrder = 2
    OnClick = btnStartClick
  end
  object btnClose: TButton
    Left = 516
    Top = 416
    Width = 88
    Height = 28
    Cancel = True
    Caption = 'Close'
    ModalResult = 2
    TabOrder = 3
  end
end
