{*******************************************************}
{                                                       }
{       Chart4D Library - Editorial data charts         }
{                                                       }
{          Copyright(c) 2026 GDK Software               }
{                All rights reserved                    }
{                                                       }
{             Licensed under MIT License                }
{                                                       }
{*******************************************************}
unit Chart4D.ValueLabelPlacement.Tests;

/// <summary>
/// Tests for where a value label sits relative to what it labels
/// (<c>TChartPlot.ValueLabelDistance</c> and <c>TChartPlot.BarValueLabelPosition</c>),
/// against a <c>TRecordingCanvas</c>.
/// </summary>

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Types,
  Chart4D.Tests.RecordingCanvas;

type
  [TestFixture]
  TChartValueLabelPlacementTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;
    FLayout: TChartRenderLayout;

    function CreateLinePlot(const Value: Double): TChartPlot;
    function CreateBarPlot(const Kind: TChartKind; const Orientation: TChartOrientation;
                           const Value: Double): TChartPlot;
    function CreateThinBarPlot(const Kind: TChartKind; const Orientation: TChartOrientation;
                               const Value: Double): TChartPlot;
    function ThinHistogramValues(const CountPerBin: Double): TArray<Double>;
    procedure RenderPlot(const Plot: TChartPlot);
    function ValueLabelBoxes: TArray<TRectF>;
    function LabelBox(const Value: Double): TRectF;
    function DataPoint(const Value: Double): TChartHitTarget;
    function GapAlongValueAxis(const Bar, Box: TRectF; const Orientation: TChartOrientation): Single;
    function InsetFromBarEnd(const Bar, Box: TRectF; const Orientation: TChartOrientation): Single;
    function IsInsideAlongValueAxis(const Bar, Box: TRectF; const Orientation: TChartOrientation): Boolean;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Vertical', 'Vertical')]
    [TestCase('Horizontal', 'Horizontal')]
    procedure ValueLabelDistance_Default_KeepsTheLabelFourPixelsPastTheBarEnd(const Orientation: TChartOrientation);

    [Test]
    [TestCase('Zero', '0,1')]
    [TestCase('Twelve', '12,1')]
    [TestCase('TwelveAtDoubleScale', '12,2')]
    procedure ValueLabelDistance_Set_KeepsTheLabelThatFarPastTheBarEndScaled(const Distance, ScaleFactor: Integer);

    [Test]
    procedure ValueLabelDistance_Set_MovesTheLabelOfALinePointAsWell;

    [Test]
    [TestCase('BarVertical', 'Bar,Vertical')]
    [TestCase('BarHorizontal', 'Bar,Horizontal')]
    [TestCase('GroupedBarVertical', 'GroupedBar,Vertical')]
    [TestCase('StackedBarHorizontal', 'StackedBar,Horizontal')]
    [TestCase('HistogramVertical', 'Histogram,Vertical')]
    procedure BarValueLabelPosition_Inside_PutsTheLabelInsideTheBarEnd(const Kind: TChartKind;
                                                                      const Orientation: TChartOrientation);

    [Test]
    [TestCase('BarVertical', 'Bar,Vertical')]
    [TestCase('BarHorizontal', 'Bar,Horizontal')]
    [TestCase('GroupedBarHorizontal', 'GroupedBar,Horizontal')]
    [TestCase('StackedBarVertical', 'StackedBar,Vertical')]
    [TestCase('HistogramVertical', 'Histogram,Vertical')]
    procedure BarValueLabelPosition_Outside_PutsTheLabelPastTheBarEnd(const Kind: TChartKind;
                                                                     const Orientation: TChartOrientation);

    [Test]
    [TestCase('Vertical', 'Vertical')]
    [TestCase('Horizontal', 'Horizontal')]
    procedure BarValueLabelPosition_InsideOnABarTooShort_FallsBackToOutside(const Orientation: TChartOrientation);

    [Test]
    [TestCase('BarVertical', 'Bar,Vertical')]
    [TestCase('BarHorizontal', 'Bar,Horizontal')]
    [TestCase('GroupedBarVertical', 'GroupedBar,Vertical')]
    [TestCase('StackedBarHorizontal', 'StackedBar,Horizontal')]
    [TestCase('HistogramVertical', 'Histogram,Vertical')]
    procedure BarValueLabelPosition_InsideOnABarThinnerThanTheLabel_FallsBackToOutside(
      const Kind: TChartKind; const Orientation: TChartOrientation);

    [Test]
    [TestCase('Vertical', 'Vertical')]
    [TestCase('Horizontal', 'Horizontal')]
    procedure BarValueLabelPosition_Auto_PutsTheLabelPastTheEndOrInsideWithoutRoom(const Orientation: TChartOrientation);

    [Test]
    procedure BarValueLabelPosition_Outside_KeepsTheLabelOfAFullBarInsideTheChart;

    [Test]
    procedure BarValueLabelPosition_InsideOnStackedBars_PutsEachLabelInItsOwnSegment;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  System.UITypes,
  Chart4D.Axis,
  Chart4D.Renderer;

const
  ChartWidth = 640;
  ChartHeight = 450;
  DefaultDistance = 4;
  ThinBarCount = 30;

procedure TChartValueLabelPlacementTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
end;

procedure TChartValueLabelPlacementTests.TearDown;
begin
  FLayout := Default(TChartRenderLayout);
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

/// <summary>A line chart with a single point of <c>Value</c> on a 0 to 1000 value axis.</summary>
function TChartValueLabelPlacementTests.CreateLinePlot(const Value: Double): TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Kind := TChartKind.Line;
  Result.Categories := ['Only'];
  Result.AddSeries('Line', [Value]);

  var YAxis := Result.YAxis;
  YAxis.MinValue := 0;
  YAxis.MaxValue := 1000;
  Result.YAxis := YAxis;
  Result.ValueLabels := TValueLabelMode.All;
end;

/// <summary>
/// One bar of <c>Value</c> on a 0 to 1000 value axis, of the given bar-shaped kind. A
/// histogram gets a single bin holding <c>Value</c> values.
/// </summary>
function TChartValueLabelPlacementTests.CreateBarPlot(const Kind: TChartKind; const Orientation: TChartOrientation;
                                                      const Value: Double): TChartPlot;
begin
  Result := TChartPlot.Create;
  const IsHistogram = (Kind = TChartKind.Histogram);
  if IsHistogram then
  begin
    var BinValues: TArray<Double>;
    SetLength(BinValues, Round(Value));
    Result.SetHistogramData(BinValues, 1);
  end
  else
  begin
    Result.Kind := Kind;
    Result.Categories := ['Only'];
    Result.AddSeries('Bars', [Value]);
  end;

  Result.Orientation := Orientation;
  var YAxis := Result.YAxis;
  YAxis.MinValue := 0;
  YAxis.MaxValue := 1000;
  Result.YAxis := YAxis;
  Result.ValueLabels := TValueLabelMode.All;
end;

/// <summary>
/// <c>ThinBarCount</c> bars of <c>Value</c> on a 0 to 1000 value axis, of the given
/// bar-shaped kind: long enough to hold their labels, but thinner than a label box is
/// across them. A histogram gets as many bins, each holding <c>Value</c> values.
/// </summary>
function TChartValueLabelPlacementTests.CreateThinBarPlot(const Kind: TChartKind;
                                                          const Orientation: TChartOrientation;
                                                          const Value: Double): TChartPlot;
begin
  Result := TChartPlot.Create;
  const IsHistogram = (Kind = TChartKind.Histogram);
  if IsHistogram then
  begin
    Result.SetHistogramData(ThinHistogramValues(Value), 1);
  end
  else
  begin
    var Categories: TArray<string>;
    var Values: TArray<Double>;
    SetLength(Categories, ThinBarCount);
    SetLength(Values, ThinBarCount);
    for var Index := 0 to ThinBarCount - 1 do
    begin
      Categories[Index] := Format('C%d', [Index]);
      Values[Index] := Value;
    end;
    Result.Kind := Kind;
    Result.Categories := Categories;
    Result.AddSeries('Bars', Values);
  end;

  Result.Orientation := Orientation;
  var YAxis := Result.YAxis;
  YAxis.MinValue := 0;
  YAxis.MaxValue := 1000;
  Result.YAxis := YAxis;
  Result.ValueLabels := TValueLabelMode.All;
end;

/// <summary>
/// Values for <c>ThinBarCount</c> histogram bins of width 1, each holding
/// <c>CountPerBin</c> of them.
/// </summary>
function TChartValueLabelPlacementTests.ThinHistogramValues(const CountPerBin: Double): TArray<Double>;
begin
  const ValuesPerBin = Round(CountPerBin);
  SetLength(Result, ThinBarCount * ValuesPerBin);
  for var Index := 0 to High(Result) do
  begin
    const Bin = Index div ValuesPerBin;
    Result[Index] := Bin + 0.5;
  end;
end;

procedure TChartValueLabelPlacementTests.RenderPlot(const Plot: TChartPlot);
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;

  TChartRenderer.Render(Plot, FCanvas, ChartWidth, ChartHeight, FLayout);
end;

function TChartValueLabelPlacementTests.ValueLabelBoxes: TArray<TRectF>;
begin
  Result := [];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    if Call.Color = TAlphaColors.White then
      Result := Result + [Call.Bounds];
  end;
end;

/// <summary>The box drawn behind the label of <c>Value</c>: the white box centred on its text.</summary>
function TChartValueLabelPlacementTests.LabelBox(const Value: Double): TRectF;
begin
  const LabelText = TAxisScale.FormatValue(Value, False);

  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText) do
  begin
    const IsValueLabel = (Call.Text = LabelText) and (Call.AlignH = TTextAlignH.Center) and
                         (Call.AlignV = TTextAlignV.Middle);
    if not IsValueLabel then
      Continue;

    for var Box in ValueLabelBoxes do
    begin
      const Center = Box.CenterPoint;
      const IsBoxOfLabel = SameValue(Center.X, Call.TextX, 0.01) and SameValue(Center.Y, Call.TextY, 0.01);
      if IsBoxOfLabel then
        Exit(Box);
    end;
  end;

  Assert.Fail(Format('no value label box was drawn for %s', [LabelText]));
end;

function TChartValueLabelPlacementTests.DataPoint(const Value: Double): TChartHitTarget;
begin
  for var Target in FLayout.DataPoints do
  begin
    if SameValue(Target.Info.Value, Value) then
      Exit(Target);
  end;

  Assert.Fail(Format('no data point was drawn for %g', [Value]));
end;

/// <summary>
/// How far the label box lies past the end of the bar along the value axis: positive past
/// the end, negative when the box sits inside the bar.
/// </summary>
function TChartValueLabelPlacementTests.GapAlongValueAxis(const Bar, Box: TRectF;
                                                          const Orientation: TChartOrientation): Single;
begin
  if Orientation = TChartOrientation.Horizontal then
    Result := Box.Left - Bar.Right
  else
    Result := Bar.Top - Box.Bottom;
end;

/// <summary>How far the label box lies inside the end of the bar along the value axis.</summary>
function TChartValueLabelPlacementTests.InsetFromBarEnd(const Bar, Box: TRectF;
                                                        const Orientation: TChartOrientation): Single;
begin
  if Orientation = TChartOrientation.Horizontal then
    Result := Bar.Right - Box.Right
  else
    Result := Box.Top - Bar.Top;
end;

function TChartValueLabelPlacementTests.IsInsideAlongValueAxis(const Bar, Box: TRectF;
                                                               const Orientation: TChartOrientation): Boolean;
begin
  if Orientation = TChartOrientation.Horizontal then
    Result := (Box.Left >= Bar.Left) and (Box.Right <= Bar.Right)
  else
    Result := (Box.Top >= Bar.Top) and (Box.Bottom <= Bar.Bottom);
end;

procedure TChartValueLabelPlacementTests.ValueLabelDistance_Default_KeepsTheLabelFourPixelsPastTheBarEnd(
  const Orientation: TChartOrientation);
begin
  const Plot = CreateBarPlot(TChartKind.Bar, Orientation, 500);
  try
    RenderPlot(Plot);

    const Gap = GapAlongValueAxis(DataPoint(500).Bounds, LabelBox(500), Orientation);
    Assert.AreEqual(Single(DefaultDistance), Gap, 0.01,
      'a chart that does not set a distance keeps its labels 4 px past the bar end');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.ValueLabelDistance_Set_KeepsTheLabelThatFarPastTheBarEndScaled(
  const Distance, ScaleFactor: Integer);
begin
  const Plot = CreateBarPlot(TChartKind.Bar, TChartOrientation.Vertical, 500);
  try
    Plot.ValueLabelDistance := Distance;
    var Style := Plot.Style;
    Style.ScaleFactor := ScaleFactor;
    Plot.Style := Style;

    RenderPlot(Plot);

    const Gap = GapAlongValueAxis(DataPoint(500).Bounds, LabelBox(500), TChartOrientation.Vertical);
    Assert.AreEqual(Single(Distance * ScaleFactor), Gap, 0.01);
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.ValueLabelDistance_Set_MovesTheLabelOfALinePointAsWell;
begin
  const Plot = CreateLinePlot(500);
  try
    Plot.ValueLabelDistance := 12;

    RenderPlot(Plot);

    const PointY = DataPoint(500).Info.AnchorY;
    Assert.AreEqual(Single(12), PointY - LabelBox(500).Bottom, 0.01,
      'the label sits above its point, the distance away');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_Inside_PutsTheLabelInsideTheBarEnd(
  const Kind: TChartKind; const Orientation: TChartOrientation);
begin
  const Plot = CreateBarPlot(Kind, Orientation, 500);
  try
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Inside;

    RenderPlot(Plot);

    const Bar = DataPoint(500).Bounds;
    const Box = LabelBox(500);
    Assert.IsTrue(IsInsideAlongValueAxis(Bar, Box, Orientation), 'the label must sit inside the bar');
    Assert.AreEqual(Single(DefaultDistance), InsetFromBarEnd(Bar, Box, Orientation), 0.01,
      'the label must sit at the end of the bar, the distance inside it');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_Outside_PutsTheLabelPastTheBarEnd(
  const Kind: TChartKind; const Orientation: TChartOrientation);
begin
  const Plot = CreateBarPlot(Kind, Orientation, 500);
  try
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Outside;

    RenderPlot(Plot);

    const Gap = GapAlongValueAxis(DataPoint(500).Bounds, LabelBox(500), Orientation);
    Assert.AreEqual(Single(DefaultDistance), Gap, 0.01, 'the label must sit just past the end of the bar');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_InsideOnABarTooShort_FallsBackToOutside(
  const Orientation: TChartOrientation);
begin
  const Plot = CreateBarPlot(TChartKind.Bar, Orientation, 5);
  try
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Inside;

    RenderPlot(Plot);

    const Gap = GapAlongValueAxis(DataPoint(5).Bounds, LabelBox(5), Orientation);
    Assert.AreEqual(Single(DefaultDistance), Gap, 0.01,
      'a label that does not fit inside its bar must sit past its end instead');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_InsideOnABarThinnerThanTheLabel_FallsBackToOutside(
  const Kind: TChartKind; const Orientation: TChartOrientation);
begin
  const Plot = CreateThinBarPlot(Kind, Orientation, 500);
  try
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Inside;

    RenderPlot(Plot);

    const Gap = GapAlongValueAxis(DataPoint(500).Bounds, LabelBox(500), Orientation);
    Assert.AreEqual(Single(DefaultDistance), Gap, 0.01,
      'a label wider than its bar is thick must sit past the end of the bar instead');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_Auto_PutsTheLabelPastTheEndOrInsideWithoutRoom(
  const Orientation: TChartOrientation);
begin
  const Plot = CreateBarPlot(TChartKind.Bar, Orientation, 500);
  try
    RenderPlot(Plot);
    const HalfBarGap = GapAlongValueAxis(DataPoint(500).Bounds, LabelBox(500), Orientation);
    Assert.AreEqual(Single(DefaultDistance), HalfBarGap, 0.01, 'a bar with room past its end has its label there');
  finally
    Plot.Free;
  end;

  const FullPlot = CreateBarPlot(TChartKind.Bar, Orientation, 1000);
  try
    RenderPlot(FullPlot);
    const Bar = DataPoint(1000).Bounds;
    const Box = LabelBox(1000);
    Assert.IsTrue(IsInsideAlongValueAxis(Bar, Box, Orientation), 'a bar up to the end of the axis has its label inside');
  finally
    FullPlot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_Outside_KeepsTheLabelOfAFullBarInsideTheChart;
begin
  const Plot = CreateBarPlot(TChartKind.Bar, TChartOrientation.Vertical, 1000);
  try
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Outside;

    RenderPlot(Plot);

    const Box = LabelBox(1000);
    Assert.IsTrue(Box.Top >= 0, 'a label without room past the bar end is kept inside the chart');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelPlacementTests.BarValueLabelPosition_InsideOnStackedBars_PutsEachLabelInItsOwnSegment;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.StackedBar;
    Plot.Categories := ['Only'];
    Plot.AddSeries('Lower', [300]);
    Plot.AddSeries('Upper', [400]);
    var YAxis := Plot.YAxis;
    YAxis.MinValue := 0;
    YAxis.MaxValue := 1000;
    Plot.YAxis := YAxis;
    Plot.ValueLabels := TValueLabelMode.All;
    Plot.BarValueLabelPosition := TBarValueLabelPosition.Inside;

    RenderPlot(Plot);

    const Vertical = TChartOrientation.Vertical;
    Assert.IsTrue(IsInsideAlongValueAxis(DataPoint(300).Bounds, LabelBox(300), Vertical),
      'the label of the lower segment must sit inside that segment');
    Assert.IsTrue(IsInsideAlongValueAxis(DataPoint(400).Bounds, LabelBox(400), Vertical),
      'the label of the upper segment must sit inside that segment');
  finally
    Plot.Free;
  end;
end;

end.
