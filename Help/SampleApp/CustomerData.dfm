object dmCustomers: TdmCustomers
  Height = 200
  Width = 300
  object tmrRefresh: TTimer
    Interval = 60000
    OnTimer = tmrRefreshTimer
    Left = 48
    Top = 32
  end
  object tmrIdle: TTimer
    Left = 136
    Top = 32
  end
end
