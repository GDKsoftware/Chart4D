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
unit Chart4D.ValueLabelOverlap.Tests;

/// <summary>
/// Tests for what happens to value labels that would overlap
/// (<c>TChartPlot.ValueLabelOverlap</c> and <c>TChartPlot.ValueLabelSpacing</c>), against a
/// <c>TRecordingCanvas</c>.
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
  TChartValueLabelOverlapTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;

    function CreateOnePointPerSeriesPlot(const Values: TArray<Double>;
                                         const Overlap: TValueLabelOverlap): TChartPlot;
    function CreateGroupedBarPlot(const Overlap: TValueLabelOverlap): TChartPlot;
    procedure RenderPlot(const Plot: TChartPlot);
    function ValueLabelCalls: TArray<TCanvasCall>;
    function IsLabelDrawn(const Value: Double): Boolean;
    function CountOfLabel(const Value: Double): Integer;
    function LabelBox(const Value: Double): TRectF;
    function ValueLabelBoxes: TArray<TRectF>;
    function HasOverlappingBoxes(const Boxes: TArray<TRectF>): Boolean;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure ValueLabelOverlap_Hide_DrawsOnlyTheFirstOfTwoCollidingLabels;

    [Test]
    procedure ValueLabelOverlap_None_DrawsEveryCollidingLabel;

    [Test]
    [TestCase('NoSpacing', '0,1')]
    [TestCase('Spacing', '6,1')]
    [TestCase('SpacingAtDoubleScale', '6,2')]
    procedure ValueLabelOverlap_MoveOnVerticalChart_PushesTheLabelsApartBySpacing(const Spacing, ScaleFactor: Integer);

    [Test]
    procedure ValueLabelOverlap_MoveOnHorizontalChart_PushesTheLabelsApartAlongTheValueAxis;

    [Test]
    procedure ValueLabelOverlap_Move_KeepsTheLabelsInTheOrderOfTheirValues;

    [Test]
    procedure ValueLabelOverlap_MoveWithoutRoomForAll_DropsTheLastLabelsInFixedOrder;

    [Test]
    procedure ValueLabelOverlap_MoveWithoutCollisions_PlacesEveryLabelWhereHideDoes;

    [Test]
    procedure ValueLabelOverlap_MoveOnGroupedBars_PlacesTheLabelsAsHideDoes;

    [Test]
    procedure ValueLabelSpacing_Hide_DropsALabelCloserThanTheSpacing;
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

procedure TChartValueLabelOverlapTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
end;

procedure TChartValueLabelOverlapTests.TearDown;
begin
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

/// <summary>
/// A line chart with one category and one series per value, on a 0 to 1000 value axis, so
/// values close together put their labels on top of one another.
/// </summary>
function TChartValueLabelOverlapTests.CreateOnePointPerSeriesPlot(const Values: TArray<Double>;
                                                                  const Overlap: TValueLabelOverlap): TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Kind := TChartKind.Line;
  Result.Categories := ['Only'];
  for var Value in Values do
  begin
    Result.AddSeries(Format('Series %g', [Value]), [Value]);
  end;

  var YAxis := Result.YAxis;
  YAxis.MinValue := 0;
  YAxis.MaxValue := 1000;
  Result.YAxis := YAxis;
  Result.ValueLabels := TValueLabelMode.All;
  Result.ValueLabelOverlap := Overlap;
end;

/// <summary>
/// Two series of bars, 50 and 51 in each of twelve categories: the labels of a pair of bars
/// are wider than the bars, so they sit side by side at the same height and collide.
/// </summary>
function TChartValueLabelOverlapTests.CreateGroupedBarPlot(const Overlap: TValueLabelOverlap): TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Kind := TChartKind.GroupedBar;
  Result.Categories := ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  Result.AddSeries('Planned', [50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50]);
  Result.AddSeries('Actual', [51, 51, 51, 51, 51, 51, 51, 51, 51, 51, 51, 51]);
  Result.ValueLabels := TValueLabelMode.All;
  Result.ValueLabelOverlap := Overlap;
end;

procedure TChartValueLabelOverlapTests.RenderPlot(const Plot: TChartPlot);
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;

  TChartRenderer.Render(Plot, FCanvas, ChartWidth, ChartHeight);
end;

function TChartValueLabelOverlapTests.ValueLabelCalls: TArray<TCanvasCall>;
begin
  { A value label is the only text drawn Center/Middle aligned on these charts. }
  Result := [];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText) do
  begin
    const IsValueLabel = (Call.AlignH = TTextAlignH.Center) and (Call.AlignV = TTextAlignV.Middle);
    if IsValueLabel then
      Result := Result + [Call];
  end;
end;

function TChartValueLabelOverlapTests.IsLabelDrawn(const Value: Double): Boolean;
begin
  Result := (CountOfLabel(Value) > 0);
end;

function TChartValueLabelOverlapTests.CountOfLabel(const Value: Double): Integer;
begin
  const LabelText = TAxisScale.FormatValue(Value, False);

  Result := 0;
  for var Call in ValueLabelCalls do
  begin
    if Call.Text = LabelText then
      Inc(Result);
  end;
end;

/// <summary>The box drawn behind the label of <c>Value</c>: the white box centred on its text.</summary>
function TChartValueLabelOverlapTests.LabelBox(const Value: Double): TRectF;
begin
  Result := TRectF.Empty;
  const LabelText = TAxisScale.FormatValue(Value, False);

  for var Call in ValueLabelCalls do
  begin
    if Call.Text <> LabelText then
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

function TChartValueLabelOverlapTests.ValueLabelBoxes: TArray<TRectF>;
begin
  Result := [];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    if Call.Color = TAlphaColors.White then
      Result := Result + [Call.Bounds];
  end;
end;

/// <summary>
/// Whether two boxes overlap by more than the rounding of moving a box, so that boxes
/// pushed against one another still count as touching.
/// </summary>
function TChartValueLabelOverlapTests.HasOverlappingBoxes(const Boxes: TArray<TRectF>): Boolean;
begin
  const Rounding = 0.01;

  Result := False;
  for var First := 0 to High(Boxes) do
  begin
    for var Second := First + 1 to High(Boxes) do
    begin
      var ShrunkBox := Boxes[First];
      ShrunkBox.Inflate(-Rounding, -Rounding);
      if ShrunkBox.IntersectsWith(Boxes[Second]) then
        Exit(True);
    end;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_Hide_DrawsOnlyTheFirstOfTwoCollidingLabels;
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 502], TValueLabelOverlap.Hide);
  try
    RenderPlot(Plot);

    Assert.IsTrue(IsLabelDrawn(500), 'the first series is drawn first and keeps its label');
    Assert.IsFalse(IsLabelDrawn(502), 'the second label would cover the first one and is left out');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_None_DrawsEveryCollidingLabel;
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 502], TValueLabelOverlap.None);
  try
    RenderPlot(Plot);

    Assert.IsTrue(LabelBox(500).IntersectsWith(LabelBox(502)),
      'both labels must be drawn where they want to be, on top of one another');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_MoveOnVerticalChart_PushesTheLabelsApartBySpacing(
  const Spacing, ScaleFactor: Integer);
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 502], TValueLabelOverlap.Move);
  try
    Plot.ValueLabelSpacing := Spacing;
    var Style := Plot.Style;
    Style.ScaleFactor := ScaleFactor;
    Plot.Style := Style;

    RenderPlot(Plot);

    const UpperBox = LabelBox(502);
    const LowerBox = LabelBox(500);
    Assert.AreEqual(Spacing * ScaleFactor, LowerBox.Top - UpperBox.Bottom, 0.01,
      'the labels must be pushed apart just far enough to keep the spacing between them');
    Assert.AreEqual(UpperBox.CenterPoint.X, LowerBox.CenterPoint.X, 0.01,
      'a vertical chart moves its labels up and down only');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_MoveOnHorizontalChart_PushesTheLabelsApartAlongTheValueAxis;
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 502], TValueLabelOverlap.Move);
  try
    Plot.Orientation := TChartOrientation.Horizontal;

    RenderPlot(Plot);

    const LeftBox = LabelBox(500);
    const RightBox = LabelBox(502);
    Assert.AreEqual(LeftBox.Right, RightBox.Left, 0.01,
      'the larger value keeps its label further along the value axis, just clear of the other one');
    Assert.AreEqual(LeftBox.CenterPoint.Y, RightBox.CenterPoint.Y, 0.01,
      'a horizontal chart moves its labels left and right only');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_Move_KeepsTheLabelsInTheOrderOfTheirValues;
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 502, 501], TValueLabelOverlap.Move);
  try
    RenderPlot(Plot);

    const TopBox = LabelBox(502);
    const MiddleBox = LabelBox(501);
    const BottomBox = LabelBox(500);
    Assert.AreEqual(TopBox.Bottom, MiddleBox.Top, 0.01, 'the label of 502 must stay just above the label of 501');
    Assert.AreEqual(MiddleBox.Bottom, BottomBox.Top, 0.01, 'the label of 501 must stay just above the label of 500');
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_MoveWithoutRoomForAll_DropsTheLastLabelsInFixedOrder;
begin
  var Values: TArray<Double>;
  for var Index := 0 to 39 do
  begin
    Values := Values + [500 + Index];
  end;

  const HidePlot = CreateOnePointPerSeriesPlot(Values, TValueLabelOverlap.Hide);
  try
    RenderPlot(HidePlot);
  finally
    HidePlot.Free;
  end;
  const HiddenCount = Length(ValueLabelCalls);

  const Plot = CreateOnePointPerSeriesPlot(Values, TValueLabelOverlap.Move);
  try
    RenderPlot(Plot);

    const Boxes = ValueLabelBoxes;
    Assert.IsTrue(Length(Boxes) > HiddenCount, 'moving the labels must make room for more of them');
    Assert.IsTrue(Length(Boxes) < Length(Values), 'forty labels cannot all fit in the height of the plot');
    Assert.IsFalse(HasOverlappingBoxes(Boxes));

    for var Box in Boxes do
    begin
      const IsInsideTheChart = (Box.Top >= 0) and (Box.Bottom <= ChartHeight);
      Assert.IsTrue(IsInsideTheChart, 'a label that does not fit must be left out, not pushed off the chart');
    end;

    for var Index := 1 to High(Values) do
    begin
      const IsDrawnAfterADroppedOne = IsLabelDrawn(Values[Index]) and not IsLabelDrawn(Values[Index - 1]);
      Assert.IsFalse(IsDrawnAfterADroppedOne, 'labels must be left out last series first, as Hide does');
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_MoveWithoutCollisions_PlacesEveryLabelWhereHideDoes;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Line;
    Plot.Categories := ['A', 'B', 'C', 'D'];
    Plot.AddSeries('S', [10, 40, 20, 30]);
    Plot.ValueLabels := TValueLabelMode.All;

    RenderPlot(Plot);
    const HiddenCalls = ValueLabelCalls;

    Plot.ValueLabelOverlap := TValueLabelOverlap.Move;
    RenderPlot(Plot);
    const MovedCalls = ValueLabelCalls;

    Assert.AreEqual(Length(HiddenCalls), Length(MovedCalls));
    for var Index := 0 to High(HiddenCalls) do
    begin
      Assert.AreEqual(HiddenCalls[Index].Text, MovedCalls[Index].Text);
      Assert.AreEqual(HiddenCalls[Index].TextX, MovedCalls[Index].TextX, 0.01);
      Assert.AreEqual(HiddenCalls[Index].TextY, MovedCalls[Index].TextY, 0.01);
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelOverlap_MoveOnGroupedBars_PlacesTheLabelsAsHideDoes;
begin
  const HidePlot = CreateGroupedBarPlot(TValueLabelOverlap.Hide);
  try
    RenderPlot(HidePlot);
  finally
    HidePlot.Free;
  end;
  const HiddenCalls = ValueLabelCalls;
  Assert.IsTrue(CountOfLabel(51) < 12, 'the labels of a pair of bars must collide for this test to mean anything');

  const Plot = CreateGroupedBarPlot(TValueLabelOverlap.Move);
  try
    RenderPlot(Plot);
    const MovedCalls = ValueLabelCalls;

    Assert.AreEqual(Length(HiddenCalls), Length(MovedCalls), 'a label on a bar is never moved over the bar');
    for var Index := 0 to High(HiddenCalls) do
    begin
      Assert.AreEqual(HiddenCalls[Index].Text, MovedCalls[Index].Text);
      Assert.AreEqual(HiddenCalls[Index].TextY, MovedCalls[Index].TextY, 0.01);
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartValueLabelOverlapTests.ValueLabelSpacing_Hide_DropsALabelCloserThanTheSpacing;
begin
  const Plot = CreateOnePointPerSeriesPlot([500, 600], TValueLabelOverlap.Hide);
  try
    RenderPlot(Plot);
    const Gap = LabelBox(500).Top - LabelBox(600).Bottom;
    Assert.IsTrue(Gap > 2, 'the two labels must start a few pixels apart for this test to mean anything');

    Plot.ValueLabelSpacing := Floor(Gap) - 1;
    RenderPlot(Plot);
    Assert.IsTrue(IsLabelDrawn(600), 'a gap wider than the spacing keeps both labels');

    Plot.ValueLabelSpacing := Ceil(Gap) + 1;
    RenderPlot(Plot);
    Assert.IsTrue(IsLabelDrawn(500));
    Assert.IsFalse(IsLabelDrawn(600), 'a gap narrower than the spacing leaves the later label out');
  finally
    Plot.Free;
  end;
end;

end.
