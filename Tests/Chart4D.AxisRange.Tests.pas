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
unit Chart4D.AxisRange.Tests;

/// <summary>
/// Tests for the offsets added to an automatic axis range and for moving an automatic end
/// out to the next break (<c>MinOffset</c>, <c>MaxOffset</c>, <c>StartOnTick</c>,
/// <c>EndOnTick</c>), on the range itself, on the value axis and on a continuous X axis.
/// See SPEC.md 4.33.
/// </summary>

interface

uses
  DUnitX.TestFramework,
  Chart4D.Axis,
  Chart4D.Canvas.Interfaces,
  Chart4D.Tests.Asserts,
  Chart4D.Tests.RecordingCanvas,
  Chart4D.Types;

type
  [TestFixture]
  TAxisRangeTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;

    procedure AssertBreaksEqual(const Expected, Actual: TArray<Double>);
    function RenderValueAxis(const Kind: TChartKind; const Values: TArray<Double>;
                             const YAxis: TAxisOptions): TChartRenderLayout;
    procedure AssertValueRange(const Layout: TChartRenderLayout; const ExpectedMin, ExpectedMax: Double);
    procedure AssertBreakLabels(const Shown, Hidden: TArray<Double>);
    function RenderLineXAxisHasLabel(const XAxis: TAxisOptions; const LabelText: string): Boolean;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure WithOffsets_AutomaticEnds_AddsBothOffsets;

    [Test]
    procedure WithOffsets_ManualEnds_LeavesThemForWithOverrides;

    [Test]
    procedure ExtendedToTicks_EndOnTick_MovesMaxUpToNextMultiple;

    [Test]
    procedure ExtendedToTicks_StartOnTick_MovesMinDownToNextMultiple;

    [Test]
    procedure ExtendedToTicks_EndsAlreadyOnAMultiple_StayPut;

    [Test]
    procedure ExtendedToTicks_ManualEnds_StayPut;

    [Test]
    procedure NiceAxisRange_DefaultOptions_MatchesNiceBreaks;

    [Test]
    procedure NiceAxisRange_EndOnTick_KeepsTheStepOfTheUnwidenedRange;

    [Test]
    procedure Render_BarDefaultOptions_KeepsTheZeroBaselineAndHeadroom;

    [Test]
    [TestCase('Both offsets', '-10,10,-10,114')]
    [TestCase('Negative MaxOffset', '0,-4,0,100')]
    procedure Render_BarOffsets_MoveTheEndsOfZeroBaselineAndHeadroom(const MinOffset, MaxOffset: Double;
                                                                     const ExpectedMin, ExpectedMax: Double);

    [Test]
    procedure Render_ManualMinAndMax_IgnoreTheirOffsets;

    [Test]
    procedure Render_OffsetsThatReverseTheRange_RaisesException;

    [Test]
    procedure Render_DegenerateLineWithOffsets_UsesTheOffsetRange;

    [Test]
    procedure Render_BarEndOnTick_EndsOnTheLastBreakWithAStableStep;

    [Test]
    procedure Render_LineStartOnTick_StartsOnTheFirstBreak;

    [Test]
    procedure Render_OffsetsAndBothTickOptions_AlignsTheOffsetRange;

    [Test]
    procedure Render_ManualMaxWithEndOnTick_KeepsTheManualMax;

    [Test]
    procedure Render_ManualBreaksWithEndOnTick_KeepsTheRange;

    [Test]
    procedure Render_LogAxisOffsetBelowZero_RaisesException;

    [Test]
    procedure Render_LogAxisOffsetBelowZeroWithManualBreaks_RaisesException;

    [Test]
    procedure Render_LogAxisPositiveMaxOffset_RaisesTheMaximum;

    [Test]
    [TestCase('Default', '0,False,False')]
    [TestCase('EndOnTick', '0,True,True')]
    [TestCase('MaxOffset', '10,False,True')]
    procedure Render_ContinuousXAxis_ShowsABreakAtFortyWhenAsked(const MaxOffset: Double;
                                                                 const EndOnTick: Boolean;
                                                                 const Expected: Boolean);

    [Test]
    procedure Render_ContinuousXAxisNegativeMinOffset_ShowsABreakBelowTheData;
  end;

implementation

uses
  System.SysUtils,
  Chart4D.Plot,
  Chart4D.Renderer;

procedure TAxisRangeTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
end;

procedure TAxisRangeTests.TearDown;
begin
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

procedure TAxisRangeTests.AssertBreaksEqual(const Expected, Actual: TArray<Double>);
begin
  Assert.AreEqual(Length(Expected), Length(Actual), 'Break count mismatch');
  for var Index := 0 to High(Expected) do
  begin
    Assert.AreEqual(Expected[Index], Actual[Index], 1E-9,
      Format('Break at index %d mismatch', [Index]));
  end;
end;

function TAxisRangeTests.RenderValueAxis(const Kind: TChartKind; const Values: TArray<Double>;
                                         const YAxis: TAxisOptions): TChartRenderLayout;
begin
  const Plot = TChartPlot.Create;
  try
    var Categories: TArray<string>;
    SetLength(Categories, Length(Values));
    for var Index := 0 to High(Categories) do
    begin
      Categories[Index] := Format('C%d', [Index]);
    end;

    Plot.Kind := Kind;
    Plot.Categories := Categories;
    Plot.AddSeries('Only', Values);
    Plot.YAxis := YAxis;

    TChartRenderer.Render(Plot, FCanvas, 640, 450, Result);
  finally
    Plot.Free;
  end;
end;

procedure TAxisRangeTests.AssertValueRange(const Layout: TChartRenderLayout; const ExpectedMin, ExpectedMax: Double);
begin
  const MinPixel = Layout.Coordinates.YToPixel(ExpectedMin);
  const MaxPixel = Layout.Coordinates.YToPixel(ExpectedMax);

  Assert.AreEqual(Layout.PlotBounds.Bottom, MinPixel, 0.01,
    Format('the value axis must start at %g, on the bottom edge of the plot area', [ExpectedMin]));
  Assert.AreEqual(Layout.PlotBounds.Top, MaxPixel, 0.01,
    Format('the value axis must end at %g, on the top edge of the plot area', [ExpectedMax]));
end;

procedure TAxisRangeTests.AssertBreakLabels(const Shown, Hidden: TArray<Double>);
begin
  for var Value in Shown do
  begin
    const LabelText = TAxisScale.FormatValue(Value, False);
    Assert.IsTrue(FRecordingCanvas.HasTextEqualTo(LabelText), Format('expected a break label %s', [LabelText]));
  end;

  for var Value in Hidden do
  begin
    const LabelText = TAxisScale.FormatValue(Value, False);
    Assert.IsFalse(FRecordingCanvas.HasTextEqualTo(LabelText), Format('expected no break label %s', [LabelText]));
  end;
end;

function TAxisRangeTests.RenderLineXAxisHasLabel(const XAxis: TAxisOptions; const LabelText: string): Boolean;
begin
  const Plot = TChartPlot.Create;
  try
    { Y values far from the X values, so no value axis label can match an X label. }
    Plot.Kind := TChartKind.Line;
    Plot.AddLineSeries('S', [0, 10, 20, 33], [1000, 1500, 2000, 1200]);
    Plot.XAxis := XAxis;

    TChartRenderer.Render(Plot, FCanvas, 640, 450);

    Result := FRecordingCanvas.HasTextEqualTo(LabelText);
  finally
    Plot.Free;
  end;
end;

procedure TAxisRangeTests.WithOffsets_AutomaticEnds_AddsBothOffsets;
begin
  var Options := TAxisOptions.Default;
  Options.MinOffset := -10;
  Options.MaxOffset := 10;

  const Offset = TValueRange.Create(0, 100).WithOffsets(Options);

  Assert.AreEqual<Double>(-10, Offset.Min);
  Assert.AreEqual<Double>(110, Offset.Max);
end;

procedure TAxisRangeTests.WithOffsets_ManualEnds_LeavesThemForWithOverrides;
begin
  var Options := TAxisOptions.Default;
  Options.MinValue := 5;
  Options.MaxValue := 50;
  Options.MinOffset := -10;
  Options.MaxOffset := 10;

  const Offset = TValueRange.Create(0, 100).WithOffsets(Options);
  const Final = Offset.WithOverrides(Options);

  Assert.AreEqual<Double>(0, Offset.Min, 'an end set manually must not move by its offset');
  Assert.AreEqual<Double>(100, Offset.Max, 'an end set manually must not move by its offset');
  Assert.AreEqual<Double>(5, Final.Min);
  Assert.AreEqual<Double>(50, Final.Max);
end;

procedure TAxisRangeTests.ExtendedToTicks_EndOnTick_MovesMaxUpToNextMultiple;
begin
  var Options := TAxisOptions.Default;
  Options.EndOnTick := True;

  const Extended = TValueRange.Create(10, 104).ExtendedToTicks(20, Options);

  Assert.AreEqual<Double>(10, Extended.Min, 'StartOnTick is off, so the minimum stays');
  Assert.AreEqual(120, Extended.Max, 1E-9);
end;

procedure TAxisRangeTests.ExtendedToTicks_StartOnTick_MovesMinDownToNextMultiple;
begin
  var Options := TAxisOptions.Default;
  Options.StartOnTick := True;

  const Extended = TValueRange.Create(-7.5, 91).ExtendedToTicks(5, Options);

  Assert.AreEqual(-10, Extended.Min, 1E-9);
  Assert.AreEqual<Double>(91, Extended.Max, 'EndOnTick is off, so the maximum stays');
end;

procedure TAxisRangeTests.ExtendedToTicks_EndsAlreadyOnAMultiple_StayPut;
begin
  var Options := TAxisOptions.Default;
  Options.StartOnTick := True;
  Options.EndOnTick := True;

  const Extended = TValueRange.Create(0.2, 0.6).ExtendedToTicks(0.2, Options);

  Assert.AreEqual(0.2, Extended.Min, 1E-9);
  Assert.AreEqual(0.6, Extended.Max, 1E-9);
end;

procedure TAxisRangeTests.ExtendedToTicks_ManualEnds_StayPut;
begin
  var Options := TAxisOptions.Default;
  Options.StartOnTick := True;
  Options.EndOnTick := True;
  Options.MinValue := 3;
  Options.MaxValue := 104;

  const Extended = TValueRange.Create(3, 104).ExtendedToTicks(20, Options);

  Assert.AreEqual<Double>(3, Extended.Min);
  Assert.AreEqual<Double>(104, Extended.Max);
end;

procedure TAxisRangeTests.NiceAxisRange_DefaultOptions_MatchesNiceBreaks;
begin
  const Range = TValueRange.Create(0, 85);

  const NiceRange = TAxisScale.NiceAxisRange(Range, TAxisOptions.Default);

  Assert.AreEqual<Double>(0, NiceRange.Range.Min);
  Assert.AreEqual<Double>(85, NiceRange.Range.Max);
  AssertBreaksEqual(TAxisScale.NiceBreaks(0, 85), NiceRange.Breaks);
end;

procedure TAxisRangeTests.NiceAxisRange_EndOnTick_KeepsTheStepOfTheUnwidenedRange;
begin
  { 0..104 picks a step of 20. Recomputing the step from the widened 0..120 would pick 50
    and leave the last break at 100, short of the new maximum. }
  var Options := TAxisOptions.Default;
  Options.EndOnTick := True;
  const Expected: TArray<Double> = [0, 20, 40, 60, 80, 100, 120];

  const NiceRange = TAxisScale.NiceAxisRange(TValueRange.Create(0, 104), Options);

  Assert.AreEqual(120, NiceRange.Range.Max, 1E-9);
  AssertBreaksEqual(Expected, NiceRange.Breaks);
end;

procedure TAxisRangeTests.Render_BarDefaultOptions_KeepsTheZeroBaselineAndHeadroom;
begin
  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], TAxisOptions.Default);

  AssertValueRange(Layout, 0, 104);
  AssertBreakLabels([0, 20, 40, 60, 80, 100], [120]);
end;

procedure TAxisRangeTests.Render_BarOffsets_MoveTheEndsOfZeroBaselineAndHeadroom(const MinOffset, MaxOffset: Double;
                                                                                   const ExpectedMin, ExpectedMax: Double);
begin
  { The automatic range of 20, 50 and 100 is 0..104: the zero baseline plus 4% headroom. }
  var YAxis := TAxisOptions.Default;
  YAxis.MinOffset := MinOffset;
  YAxis.MaxOffset := MaxOffset;

  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);

  AssertValueRange(Layout, ExpectedMin, ExpectedMax);
end;

procedure TAxisRangeTests.Render_ManualMinAndMax_IgnoreTheirOffsets;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.MinValue := 5;
  YAxis.MaxValue := 200;
  YAxis.MinOffset := -10;
  YAxis.MaxOffset := 10;

  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);

  AssertValueRange(Layout, 5, 200);
end;

procedure TAxisRangeTests.Render_OffsetsThatReverseTheRange_RaisesException;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.MinOffset := 500;

  Assert.WillRaise(
    procedure
    begin
      RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);
    end,
    EChart4DException,
    'An offset that puts the minimum above the maximum must raise like a reversed manual range');
end;

procedure TAxisRangeTests.Render_DegenerateLineWithOffsets_UsesTheOffsetRange;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.MinOffset := -2;
  YAxis.MaxOffset := 2;

  const Layout = RenderValueAxis(TChartKind.Line, [5, 5, 5], YAxis);

  AssertValueRange(Layout, 3, 7);
end;

procedure TAxisRangeTests.Render_BarEndOnTick_EndsOnTheLastBreakWithAStableStep;
begin
  { 0..104 picks a step of 20. Recomputing it from the widened 0..120 would pick 50. }
  var YAxis := TAxisOptions.Default;
  YAxis.EndOnTick := True;

  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);

  AssertValueRange(Layout, 0, 120);
  AssertBreakLabels([0, 20, 40, 60, 80, 100, 120], [50, 140]);
end;

procedure TAxisRangeTests.Render_LineStartOnTick_StartsOnTheFirstBreak;
begin
  { 13..88 with 4% headroom on both sides gives 10..91, which picks a step of 20. }
  var YAxis := TAxisOptions.Default;
  YAxis.StartOnTick := True;

  const Layout = RenderValueAxis(TChartKind.Line, [13, 47, 88], YAxis);

  AssertValueRange(Layout, 0, 91);
  AssertBreakLabels([0, 20, 40, 60, 80], [100]);
end;

procedure TAxisRangeTests.Render_OffsetsAndBothTickOptions_AlignsTheOffsetRange;
begin
  { The offsets turn 0..104 into -10..114, which picks a step of 50; both ends then move
    out to a multiple of 50. }
  var YAxis := TAxisOptions.Default;
  YAxis.MinOffset := -10;
  YAxis.MaxOffset := 10;
  YAxis.StartOnTick := True;
  YAxis.EndOnTick := True;

  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);

  AssertValueRange(Layout, -50, 150);
  AssertBreakLabels([-50, 0, 50, 100, 150], [20]);
end;

procedure TAxisRangeTests.Render_ManualMaxWithEndOnTick_KeepsTheManualMax;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.MaxValue := 104.5;
  YAxis.EndOnTick := True;

  const Layout = RenderValueAxis(TChartKind.Bar, [20, 50, 100], YAxis);

  AssertValueRange(Layout, 0, 104.5);
end;

procedure TAxisRangeTests.Render_ManualBreaksWithEndOnTick_KeepsTheRange;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.Breaks := [0, 50, 100];
  YAxis.StartOnTick := True;
  YAxis.EndOnTick := True;

  const Layout = RenderValueAxis(TChartKind.Line, [13, 47, 88], YAxis);

  AssertValueRange(Layout, 10, 91);
end;

procedure TAxisRangeTests.Render_LogAxisOffsetBelowZero_RaisesException;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.Scale := TAxisScaleKind.Logarithmic;
  YAxis.MinOffset := -1;

  Assert.WillRaise(
    procedure
    begin
      RenderValueAxis(TChartKind.Line, [5, 3000], YAxis);
    end,
    EChart4DException,
    'An offset that takes a logarithmic axis to 0 or below must raise');
end;

procedure TAxisRangeTests.Render_LogAxisOffsetBelowZeroWithManualBreaks_RaisesException;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.Scale := TAxisScaleKind.Logarithmic;
  YAxis.Breaks := [1, 10, 100];
  YAxis.MinOffset := -5;

  Assert.WillRaise(
    procedure
    begin
      RenderValueAxis(TChartKind.Line, [5, 30], YAxis);
    end,
    EChart4DException,
    'The logarithmic guard must not depend on the automatic breaks');
end;

procedure TAxisRangeTests.Render_LogAxisPositiveMaxOffset_RaisesTheMaximum;
begin
  var YAxis := TAxisOptions.Default;
  YAxis.Scale := TAxisScaleKind.Logarithmic;
  YAxis.MaxOffset := 1000;

  const Layout = RenderValueAxis(TChartKind.Line, [5, 3000], YAxis);

  AssertValueRange(Layout, 1, 11000);
end;

procedure TAxisRangeTests.Render_ContinuousXAxis_ShowsABreakAtFortyWhenAsked(const MaxOffset: Double;
                                                                             const EndOnTick: Boolean;
                                                                             const Expected: Boolean);
begin
  { The data runs 0..33, which picks a step of 10, so the last break is 30 unless the
    axis is stretched to 40. }
  var XAxis := TAxisOptions.Default;
  XAxis.MaxOffset := MaxOffset;
  XAxis.EndOnTick := EndOnTick;

  const HasLabel = RenderLineXAxisHasLabel(XAxis, '40');

  Assert.AreEqual(Expected, HasLabel);
end;

procedure TAxisRangeTests.Render_ContinuousXAxisNegativeMinOffset_ShowsABreakBelowTheData;
begin
  var XAxis := TAxisOptions.Default;
  XAxis.MinOffset := -10;

  const HasLabel = RenderLineXAxisHasLabel(XAxis, '-10');

  Assert.IsTrue(HasLabel);
end;

end.
