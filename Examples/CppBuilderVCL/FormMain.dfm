object FormMain: TFormMain
  Left = 0
  Top = 0
  Caption = 'Chart4D in C++Builder (VCL)'
  ClientHeight = 480
  ClientWidth = 720
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  TextHeight = 15
  object PanelToolbar: TPanel
    Left = 0
    Top = 0
    Width = 720
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object LabelHover: TLabel
      Left = 140
      Top = 12
      Width = 3
      Height = 15
    end
    object ButtonOrientation: TButton
      Left = 8
      Top = 8
      Width = 120
      Height = 25
      Caption = 'Switch orientation'
      TabOrder = 0
      OnClick = ButtonOrientationClick
    end
  end
  object Chart: TChart4D
    Left = 0
    Top = 40
    Width = 720
    Height = 440
    Kind = Bar
    Title = 'Almost everyone is online'
    Subtitle = 'Share of the population using the internet, 2020'
    Source = 'Source: World Bank'
    Orientation = Horizontal
    Align = alClient
    OnDataPointHover = ChartDataPointHover
  end
end
