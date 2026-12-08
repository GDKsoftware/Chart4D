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
unit Chart4D.ValueAxisLabels.Tests;

/// <summary>
/// Tests for how many breaks the value axis aims for in the room it gets
/// (<c>TAxisScale.FittingTargetCount</c>), and for the labels the renderer leaves out when
/// neighbouring breaks still sit too close together for their labels. See SPEC.md 4.5 and
/// 4.8.
/// </summary>

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Tests.Asserts,
  Chart4D.Tests.RecordingCanvas,
  Chart4D.Types;

type
  [TestFixture]
  TAxisScaleFittingTargetCountTests = class
  public
    [Test]
    procedure FittingTargetCount_LongAxis_KeepsTheDefaultTargetCount;

    [Test]
    procedure FittingTargetCount_LowAxis_AimsForFewerBreaks;

    [Test]
    procedure FittingTargetCount_NoLabelPitch_KeepsTheDefaultTargetCount;

    [Test]
    procedure FittingTargetCount_AxisTooShortForAnyStep_KeepsTwoBreaks;

    [Test]
    procedure FittingTargetCount_EndOnTick_MeasuresTheWidenedRange;

    [Test]
    procedure FittingTargetCount_SingleValueRange_FitsTheOpenedRange;
  end;

  [TestFixture]
  TValueAxisLabelDensityTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;

    procedure RenderBarChart(const Values: TArray<Double>; const Orientation: TChartOrientation;
                             const Width, Height: Single);
    procedure RenderPlot(const Plot: TChartPlot; const Width, Height: Single);
    function ValueAxisLabelCalls(const IsHorizontal: Boolean): TArray<TCanvasCall>;
    function DrawnTexts(const Calls: TArray<TCanvasCall>): string;
    function GridlineCount: Integer;
    function SmallestGapBetweenNeighbours(const Calls: TArray<TCanvasCall>; const IsHorizontal: Boolean): Single;
    function GapBetween(const Previous, Current: TCanvasCall; const IsHorizontal: Boolean): Single;
    function PositionAlongAxis(const Call: TCanvasCall; const IsHorizontal: Boolean): Single;
    function ParseValues(const SpaceSeparatedValues: string): TArray<Double>;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Render_LowVerticalChart_DrawsFewerBreaks;

    [Test]
    procedure Render_NarrowHorizontalBarChart_DrawsFewerBreaks;

    [Test]
    procedure Render_NormalVerticalChart_KeepsItsBreaks;

    [Test]
    procedure Render_NormalHorizontalBarChart_KeepsItsBreaks;

    [Test]
    procedure Render_BreaksStillTooClose_LabelsMultiplesOfTheStrideAndKeepsEveryGridline;

    [Test]
    procedure Render_StrideReachesTheLastBreak_LabelsTheFirstAndLastBreak;

    [Test]
    procedure Render_NegativeBreaksTooClose_LabelsZeroAndItsMultiples;

    [Test]
    procedure Render_StrideLeavesOneLabel_LabelsTheFirstAndLastBreakInstead;

    [Test]
    procedure Render_CanvasMeasuresInk_SpacesVerticalLabelsByTheirInkHeight;

    [Test]
    [TestCase('Visitors', '12 34 51 47 63 70 85 66')]
    [TestCase('Millions', '1250000 2340000 1780000 3120000')]
    [TestCase('SingleValue', '42')]
    [TestCase('AllZero', '0 0 0')]
    [TestCase('Negative', '-12 -34 -85')]
    procedure Render_LowAndNarrowCharts_KeepTheGapBetweenValueLabels(
      const SpaceSeparatedValues: string);
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.SysUtils,
  Chart4D.Axis,
  Chart4D.Consts,
  Chart4D.Renderer,
  Chart4D.Style;

const
  { With the recording canvas a value label is 1.2 times the axis font size high, and the
    renderer keeps 5 px between two axis labels (SPEC.md 4.8), so neighbouring breaks on a
    vertical axis need this many pixels between them. }
  VerticalLabelPitch = 18 * 1.2 + 5;
  MinimumAxisLabelGap = 5;

  { The vertical room the default chart spends outside the plot area without a title,
    legend or footer: the outer padding above and below, and the category labels under the
    plot with their margins (5 + 21.6 + 10). Adding it to a plot height gives the chart
    height that leaves exactly that plot height. }
  VerticalChrome = 16 + 16 + 5 + 18 * 1.2 + 10;

  { Bar values from 12 to 85, so the automatic axis runs from 0 to 88.4 and aims for the
    breaks 0, 20, 40, 60 and 80. }
  MonthlyVisitors: TArray<Double> = [12, 34, 51, 47, 63, 70, 85, 66];

  { Values in the millions with a thousand separator, so every value label is wide. }
  RegionalRevenue: TArray<Double> = [1250000, 2340000, 1780000, 3120000];

  { One name per bar, as many as the longest series above needs. }
  CategoryNames: TArray<string> = ['North', 'South', 'East', 'West', 'Centre', 'Coast', 'Inland', 'Islands'];

  NormalChartWidth = 640;
  NormalChartHeight = 450;
  NarrowChartHeight = 300;
  LowChartWidth = 640;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_LongAxis_KeepsTheDefaultTargetCount;
begin
  const Range = TValueRange.Create(0, 88.4);

  const Actual = TAxisScale.FittingTargetCount(Range, TAxisOptions.Default, 300, VerticalLabelPitch);

  Assert.AreEqual(DefaultBreakTargetCount, Actual);
end;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_LowAxis_AimsForFewerBreaks;
begin
  { At 80 px a step of 20 puts the breaks 18 px apart, too close for a 26.6 px label pitch.
    A target of 4 still rounds to a step of 20; 3 gives a step of 50, 45 px apart. }
  const Range = TValueRange.Create(0, 88.4);

  const Actual = TAxisScale.FittingTargetCount(Range, TAxisOptions.Default, 80, VerticalLabelPitch);

  Assert.AreEqual(3, Actual);
end;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_NoLabelPitch_KeepsTheDefaultTargetCount;
begin
  const Range = TValueRange.Create(0, 88.4);

  const Actual = TAxisScale.FittingTargetCount(Range, TAxisOptions.Default, 10, 0);

  Assert.AreEqual(DefaultBreakTargetCount, Actual);
end;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_AxisTooShortForAnyStep_KeepsTwoBreaks;
begin
  { No target fits 10 px. A target of 2 would round to a step of 100 and leave the single
    break 0, an axis without a scale, so the search stops at 3, the last target that keeps
    two breaks, and leaves the rest to the label thinning. }
  const Range = TValueRange.Create(0, 88.4);

  const Actual = TAxisScale.FittingTargetCount(Range, TAxisOptions.Default, 10, VerticalLabelPitch);

  Assert.AreEqual(3, Actual);
  const Breaks = TAxisScale.NiceAxisRange(Range, TAxisOptions.Default, Actual).Breaks;
  Assert.AreEqual(2, Length(Breaks));
end;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_EndOnTick_MeasuresTheWidenedRange;
begin
  { EndOnTick moves the maximum up to 100 for a step of 20 and of 50 alike, so the
    spacing is measured over 0..100: 16 px for a step of 20, 40 px for 50. }
  const Range = TValueRange.Create(0, 88.4);
  var Options := TAxisOptions.Default;
  Options.EndOnTick := True;

  const Actual = TAxisScale.FittingTargetCount(Range, Options, 80, VerticalLabelPitch);

  Assert.AreEqual(3, Actual);
  const Breaks = TAxisScale.NiceAxisRange(Range, Options, Actual).Breaks;
  Assert.AreEqual(3, Length(Breaks));
end;

procedure TAxisScaleFittingTargetCountTests.FittingTargetCount_SingleValueRange_FitsTheOpenedRange;
begin
  { A single value opens up to 4..6; a step of 0.5 puts the breaks 20 px apart on 80 px,
    a step of 1 puts them 40 px apart. }
  const Range = TValueRange.Create(5, 5);

  const Actual = TAxisScale.FittingTargetCount(Range, TAxisOptions.Default, 80, VerticalLabelPitch);

  Assert.AreEqual(3, Actual);
end;

procedure TValueAxisLabelDensityTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
end;

procedure TValueAxisLabelDensityTests.TearDown;
begin
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

procedure TValueAxisLabelDensityTests.RenderBarChart(const Values: TArray<Double>;
                                                     const Orientation: TChartOrientation;
                                                     const Width, Height: Single);
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Bar;
    Plot.Orientation := Orientation;
    Plot.Categories := Copy(CategoryNames, 0, Length(Values));
    Plot.AddSeries('Only', Values);

    var AxisOptions := Plot.YAxis;
    AxisOptions.UseThousandSeparator := True;
    Plot.YAxis := AxisOptions;

    RenderPlot(Plot, Width, Height);
  finally
    Plot.Free;
  end;
end;

/// <summary>Renders <c>Plot</c> on a fresh recording canvas, so a sweep sees one render only.</summary>
procedure TValueAxisLabelDensityTests.RenderPlot(const Plot: TChartPlot; const Width, Height: Single);
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
  TChartRenderer.Render(Plot, FCanvas, Width, Height);
end;

/// <summary>
/// The value axis labels of the last render. Without a title or a legend the only other
/// text is the category labels, and the two axes align their labels differently: a value
/// label sits right-aligned beside a vertical axis and centred under a horizontal one,
/// where a category label is centred under a vertical chart and right-aligned beside a
/// horizontal one.
/// </summary>
function TValueAxisLabelDensityTests.ValueAxisLabelCalls(const IsHorizontal: Boolean): TArray<TCanvasCall>;
begin
  Result := [];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText) do
  begin
    var IsValueLabel: Boolean;
    if IsHorizontal then
      IsValueLabel := (Call.AlignH = TTextAlignH.Center) and (Call.AlignV = TTextAlignV.Top)
    else
      IsValueLabel := (Call.AlignH = TTextAlignH.Right) and (Call.AlignV = TTextAlignV.Middle);

    if IsValueLabel then
      Result := Result + [Call];
  end;
end;

/// <summary>The drawn texts joined with '|', since a label can hold a thousand separator.</summary>
function TValueAxisLabelDensityTests.DrawnTexts(const Calls: TArray<TCanvasCall>): string;
begin
  var Texts: TArray<string>;
  for var Call in Calls do
  begin
    Texts := Texts + [Call.Text];
  end;

  Result := string.Join('|', Texts);
end;

function TValueAxisLabelDensityTests.GridlineCount: Integer;
begin
  const DefaultStyle = TChartStyle.Default;
  Result := FRecordingCanvas.CountOfColor(TCanvasCallKind.DrawLine, DefaultStyle.GridColor);
end;

/// <summary>
/// The smallest clear space between two neighbouring value labels along the axis, or
/// <c>MaxSingle</c> when fewer than two were drawn.
/// </summary>
function TValueAxisLabelDensityTests.SmallestGapBetweenNeighbours(const Calls: TArray<TCanvasCall>;
                                                                  const IsHorizontal: Boolean): Single;
begin
  var Sorted := Copy(Calls);
  TArray.Sort<TCanvasCall>(Sorted, TComparer<TCanvasCall>.Construct(
    function(const Left, Right: TCanvasCall): Integer
    begin
      Result := CompareValue(PositionAlongAxis(Left, IsHorizontal), PositionAlongAxis(Right, IsHorizontal));
    end));

  Result := MaxSingle;
  for var Index := 1 to High(Sorted) do
  begin
    Result := Min(Result, GapBetween(Sorted[Index - 1], Sorted[Index], IsHorizontal));
  end;
end;

function TValueAxisLabelDensityTests.PositionAlongAxis(const Call: TCanvasCall; const IsHorizontal: Boolean): Single;
begin
  if IsHorizontal then
    Result := Call.TextX
  else
    Result := Call.TextY;
end;

/// <summary>The clear space along the value axis between two labels centred on their break.</summary>
function TValueAxisLabelDensityTests.GapBetween(const Previous, Current: TCanvasCall;
                                                const IsHorizontal: Boolean): Single;
begin
  const PreviousSize = FRecordingCanvas.MeasureText(Previous.Text, Previous.TextStyle);
  const CurrentSize = FRecordingCanvas.MeasureText(Current.Text, Current.TextStyle);

  if IsHorizontal then
    Result := (Current.TextX - CurrentSize.Width / 2) - (Previous.TextX + PreviousSize.Width / 2)
  else
    Result := (Current.TextY - CurrentSize.Height / 2) - (Previous.TextY + PreviousSize.Height / 2);
end;

function TValueAxisLabelDensityTests.ParseValues(const SpaceSeparatedValues: string): TArray<Double>;
begin
  Result := [];
  for var ValueText in SpaceSeparatedValues.Split([' ']) do
  begin
    Result := Result + [StrToFloat(ValueText, TFormatSettings.Invariant)];
  end;
end;

procedure TValueAxisLabelDensityTests.Render_LowVerticalChart_DrawsFewerBreaks;
begin
  { An 80 px plot: the breaks 0, 20, .. 80 would sit 18 px apart, closer than a label is
    high, so the axis aims for fewer and lands on a step of 50 (see the fitting tests). }
  RenderBarChart(MonthlyVisitors, TChartOrientation.Vertical, LowChartWidth, 80 + VerticalChrome);

  Assert.AreEqual('0|50', DrawnTexts(ValueAxisLabelCalls(False)));
  Assert.AreEqual(2, GridlineCount);
end;

procedure TValueAxisLabelDensityTests.Render_NarrowHorizontalBarChart_DrawsFewerBreaks;
begin
  { 260 px leaves a plot about 117 px wide for 0 .. 3,244,800. A label of nine characters
    is 97 px wide, so a step of one million (36 px) does not fit and two million does. }
  RenderBarChart(RegionalRevenue, TChartOrientation.Horizontal, 260, NarrowChartHeight);

  Assert.AreEqual('0|2,000,000', DrawnTexts(ValueAxisLabelCalls(True)));
end;

procedure TValueAxisLabelDensityTests.Render_NormalVerticalChart_KeepsItsBreaks;
begin
  RenderBarChart(MonthlyVisitors, TChartOrientation.Vertical, NormalChartWidth, NormalChartHeight);

  Assert.AreEqual('0|20|40|60|80', DrawnTexts(ValueAxisLabelCalls(False)));
end;

procedure TValueAxisLabelDensityTests.Render_NormalHorizontalBarChart_KeepsItsBreaks;
begin
  RenderBarChart(RegionalRevenue, TChartOrientation.Horizontal, NormalChartWidth, NormalChartHeight);

  Assert.AreEqual('0|1,000,000|2,000,000|3,000,000', DrawnTexts(ValueAxisLabelCalls(True)));
end;

procedure TValueAxisLabelDensityTests.Render_BreaksStillTooClose_LabelsMultiplesOfTheStrideAndKeepsEveryGridline;
begin
  { A line chart of 12..85 runs from 9.08 to 87.92. On a 70 px plot every target from 5
    down to 4 gives the breaks 20, 40, 60, 80, 18 px apart, and 3 leaves the single break
    50, so the axis keeps four breaks and draws every second label: the multiples of 40,
    not 20 and 60. }
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Line;
    Plot.Categories := ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
    Plot.AddSeries('Only', MonthlyVisitors);

    RenderPlot(Plot, LowChartWidth, 70 + VerticalChrome);

    Assert.AreEqual('40|80', DrawnTexts(ValueAxisLabelCalls(False)));
    Assert.AreEqual(4, GridlineCount, 'Every break keeps its gridline, labelled or not');
  finally
    Plot.Free;
  end;
end;

procedure TValueAxisLabelDensityTests.Render_StrideReachesTheLastBreak_LabelsTheFirstAndLastBreak;
begin
  { Manual breaks are never replaced, so on an 80 px plot they stay 18 px apart; with five
    of them every second label lands on both the first and the last break. }
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Bar;
    Plot.Categories := ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
    Plot.AddSeries('Only', MonthlyVisitors);

    var AxisOptions := Plot.YAxis;
    AxisOptions.Breaks := [0, 20, 40, 60, 80];
    Plot.YAxis := AxisOptions;

    RenderPlot(Plot, LowChartWidth, 80 + VerticalChrome);

    Assert.AreEqual('0|40|80', DrawnTexts(ValueAxisLabelCalls(False)));
    Assert.AreEqual(5, GridlineCount);
  finally
    Plot.Free;
  end;
end;

procedure TValueAxisLabelDensityTests.Render_NegativeBreaksTooClose_LabelsZeroAndItsMultiples;
begin
  { Six manual breaks from -60 to 40 on a plot of about 90 px sit 18 px apart. Every second
    label cannot reach both ends, so it lands on the multiples of 40: -40, 0 and 40, rather
    than -60, -20 and 20, which would leave the zero line unlabelled. }
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Bar;
    Plot.Categories := ['A', 'B'];
    Plot.AddSeries('Only', [-55, 35]);

    var AxisOptions := Plot.YAxis;
    AxisOptions.MinValue := -60;
    AxisOptions.MaxValue := 40;
    AxisOptions.Breaks := [-60, -40, -20, 0, 20, 40];
    Plot.YAxis := AxisOptions;

    RenderPlot(Plot, LowChartWidth, 100 + VerticalChrome);

    Assert.AreEqual('-40|0|40', DrawnTexts(ValueAxisLabelCalls(False)));
  finally
    Plot.Free;
  end;
end;

procedure TValueAxisLabelDensityTests.Render_StrideLeavesOneLabel_LabelsTheFirstAndLastBreakInstead;
begin
  { Five manual breaks from 20 to 100 on a plot of about 49 px: every second label (20, 60,
    100) is 20 px apart, too close. Every third label would only be 60, the one multiple of
    60 among them, which gives no scale; 20 and 100 are 39 px apart and fit. }
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Bar;
    Plot.Categories := ['A', 'B'];
    Plot.AddSeries('Only', [55, 95]);

    var AxisOptions := Plot.YAxis;
    AxisOptions.MinValue := 0;
    AxisOptions.MaxValue := 100;
    AxisOptions.Breaks := [20, 40, 60, 80, 100];
    Plot.YAxis := AxisOptions;

    RenderPlot(Plot, LowChartWidth, 60 + VerticalChrome);

    Assert.AreEqual('20|100', DrawnTexts(ValueAxisLabelCalls(False)));
  finally
    Plot.Free;
  end;
end;

procedure TValueAxisLabelDensityTests.Render_CanvasMeasuresInk_SpacesVerticalLabelsByTheirInkHeight;
begin
  { The line chart of 12..85 on a plot of about 31 px keeps the breaks 20, 40, 60 and 80.
    20 and 80 lie about 24 px apart: too close for two text lines of 21.6 px and the gap,
    but far enough for two digits 13 px high and the gap, so a canvas that measures ink
    labels both ends where one that only measures text lines labels 20 alone. }
  const ChartHeight = 31.4 + VerticalChrome;
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Line;
    Plot.Categories := ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
    Plot.AddSeries('Only', MonthlyVisitors);

    FRecordingCanvas := TInkRecordingCanvas.Create;
    FCanvas := FRecordingCanvas;
    TChartRenderer.Render(Plot, FCanvas, LowChartWidth, ChartHeight);
    Assert.AreEqual('20|80', DrawnTexts(ValueAxisLabelCalls(False)));

    RenderPlot(Plot, LowChartWidth, ChartHeight);
    Assert.AreEqual('20', DrawnTexts(ValueAxisLabelCalls(False)));
  finally
    Plot.Free;
  end;
end;

/// <summary>
/// Renders the values as a bar chart at every plot height from 20 to 160 px and as a
/// horizontal bar chart at every width from 200 to 420 px; every render draws at least one
/// value label and keeps the axis label gap between neighbours.
/// </summary>
procedure TValueAxisLabelDensityTests.Render_LowAndNarrowCharts_KeepTheGapBetweenValueLabels(
  const SpaceSeparatedValues: string);
begin
  const Values = ParseValues(SpaceSeparatedValues);

  for var PlotHeight := 20 to 160 do
  begin
    RenderBarChart(Values, TChartOrientation.Vertical, LowChartWidth, PlotHeight + VerticalChrome);

    const Calls = ValueAxisLabelCalls(False);
    Assert.IsTrue(Length(Calls) > 0, Format('A %d px plot drew no value label', [PlotHeight]));
    const Gap = SmallestGapBetweenNeighbours(Calls, False);
    Assert.IsTrue(Gap >= MinimumAxisLabelGap - 0.01,
      Format('At a %d px plot two value labels keep %.2f px between them, less than %d (%s)',
             [PlotHeight, Gap, MinimumAxisLabelGap, DrawnTexts(Calls)]));
  end;

  for var Width := 200 to 420 do
  begin
    RenderBarChart(Values, TChartOrientation.Horizontal, Width, NarrowChartHeight);

    const Calls = ValueAxisLabelCalls(True);
    Assert.IsTrue(Length(Calls) > 0, Format('A %d px wide chart drew no value label', [Width]));
    const Gap = SmallestGapBetweenNeighbours(Calls, True);
    Assert.IsTrue(Gap >= MinimumAxisLabelGap - 0.01,
      Format('At %d px wide two value labels keep %.2f px between them, less than %d (%s)',
             [Width, Gap, MinimumAxisLabelGap, DrawnTexts(Calls)]));
  end;
end;

end.
