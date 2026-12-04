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
unit Chart4D.Tooltip.Tests;

/// <summary>
/// Tests for the hover hit map produced by <c>TChartRenderer.Render</c> and for
/// <c>TChartTooltip.FindTarget</c>/<c>TChartTooltip.Draw</c>.
/// </summary>

interface

uses
  System.Types,
  System.UITypes,
  DUnitX.TestFramework,
  Chart4D.Canvas.Interfaces,
  Chart4D.Tests.Asserts,
  Chart4D.Tests.RecordingCanvas,
  Chart4D.Plot,
  Chart4D.Types;

type
  [TestFixture]
  TChartTooltipTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;

    function BuildCircleTarget(const Center: TPointF; const Radius: Single; const SeriesName: string): TChartHitTarget;
    function BuildRectTarget(const Bounds: TRectF; const SeriesName: string): TChartHitTarget;
    function BuildSectorTarget(const Center: TPointF; const InnerRadius, OuterRadius, StartAngle, SweepAngle: Single;
                              const CategoryLabel: string): TChartHitTarget;
    function BuildInfo(const SeriesName, CategoryLabel: string; const Value: Double;
                       const AnchorX, AnchorY: Single; const Color: TAlphaColor): TChartHitInfo;
    function BuildInfoWithPercentage(const Percentage: Double): TChartHitInfo;
    function RenderHitMap(const Plot: TChartPlot): TArray<TChartHitTarget>;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Render_LineChart_HitMap_OneTargetPerDataPoint;

    [Test]
    procedure Render_BarChart_HitMap_OneTargetPerBar;

    [Test]
    procedure FindTarget_PointInsideNearestCircularTarget_ReturnsItsInfo;

    [Test]
    procedure FindTarget_PointInsideTwoOverlappingTargets_ReturnsNearestOne;

    [Test]
    procedure FindTarget_PointOutsideEveryTarget_ReturnsFalse;

    [Test]
    procedure FindTarget_PointInsideRectangularTarget_ReturnsItsInfo;

    [Test]
    procedure FindTarget_PointJustOutsideRectangularTarget_ReturnsFalse;

    [Test]
    procedure Draw_ValidInfo_DrawsBoxHighlightAndText;

    [Test]
    procedure Draw_InfoWithoutSeriesName_DrawsOnlyTheValueLine;

    [Test]
    [TestCase('Empty category', ';2020;2020: 94.5', ';')]
    [TestCase('Whitespace category', '   ;2020;2020: 94.5', ';')]
    [TestCase('Empty category without series name', ';;94.5', ';')]
    procedure Draw_BlankCategoryLabel_DrawsOneLineWithoutTheCategory(const CategoryLabel, SeriesName, Expected: string);

    [Test]
    procedure Draw_StackedBarWithEmptyCategory_DrawsSeriesNameAndValueOnOneLine;

    [Test]
    procedure Draw_DutchLocale_FormatsValueWithLocaleDecimalSeparator;

    [Test]
    procedure Draw_TwoDecimals_FormatsValueWithTrailingZeros;

    [Test]
    procedure Draw_StyleWithTransparentLabelBackground_KeepsTheWhiteTooltipBox;

    [Test]
    procedure Draw_DefaultStyle_DrawsTextInCaptionFontSize;

    [Test]
    procedure Draw_TooltipFontSizeSet_DrawsTextInThatSize;

    [Test]
    procedure Draw_ScaleFactorTwo_DoublesTheTextSize;

    [Test]
    procedure Draw_ThousandSeparator_GroupsTheValueDigits;

    [Test]
    procedure Draw_DefaultFormatting_LeavesTheValueUngrouped;

    [Test]
    procedure Draw_AnchorAtTopLeftCorner_BoxStaysInsideChartBounds;

    [Test]
    procedure Draw_AnchorAtBottomRightCorner_BoxStaysInsideChartBounds;

    [Test]
    procedure Draw_AnchorAtTopRightCorner_BoxStaysInsideChartBounds;

    [Test]
    procedure Draw_AnchorAtBottomLeftCorner_BoxStaysInsideChartBounds;

    [Test]
    procedure FindTarget_PointBetweenInnerAndOuterRadiusWithinAngularSpan_FindsSectorTarget;

    [Test]
    procedure FindTarget_PointStraddlingZeroThreeSixtyWraparound_FindsSectorTarget;

    [Test]
    procedure FindTarget_PointOutsideSectorRadialBounds_Misses;

    [Test]
    procedure FindTarget_PointOutsideSectorAngularSpan_Misses;

    [Test]
    procedure Render_PieChart_HitInfoCarriesTheShareOfTheTotal;

    [Test]
    procedure Render_StackedBarChart_HitInfoCarriesTheShareOfTheStack;

    [Test]
    procedure Render_LineChart_HitInfoHasNoPercentage;

    [Test]
    procedure BuildText_EmptyFormat_ReturnsTheDefaultTwoLines;

    [Test]
    procedure BuildText_EmptyFormatAndBlankCategory_ReturnsTheDefaultSingleLine;

    [Test]
    [TestCase('Series', '{Series};Netherlands', ';')]
    [TestCase('Category', '{Category};1992', ';')]
    [TestCase('Value', '{Value};77.4', ';')]
    [TestCase('Percentage', '{Percentage}%;45%', ';')]
    [TestCase('All four', '{Series}, {Category}: {Value} ({Percentage}%);Netherlands, 1992: 77.4 (45%)', ';')]
    [TestCase('Lower case', '{series} {category} {value} {percentage};Netherlands 1992 77.4 45', ';')]
    [TestCase('Unknown placeholder', '{Country}: {Value};{Country}: 77.4', ';')]
    [TestCase('No placeholder', 'Life expectancy;Life expectancy', ';')]
    procedure BuildText_Format_FillsThePlaceholders(const TooltipFormat, Expected: string);

    [Test]
    procedure BuildText_LineBreakEscape_StartsANewLine;

    [Test]
    procedure BuildText_PointWithoutPercentage_LeavesThePercentageEmpty;

    [Test]
    procedure BuildText_ValueOptions_FormatsTheValueLikeTheAxis;

    [Test]
    procedure BuildText_PercentageDecimals_FormatsThePercentageWithThem;

    [Test]
    procedure BuildText_StackedBarWithEmptyCategory_FillsSeriesValueAndPercentage;

    [Test]
    procedure Draw_TextWithLineBreaks_DrawsOneLinePerLine;

    [Test]
    procedure Draw_EmptyText_DrawsTheHighlightWithoutABox;
  end;

implementation

uses
  System.Math,
  Chart4D.Axis,
  Chart4D.Consts,
  Chart4D.Renderer,
  Chart4D.Style,
  Chart4D.Tooltip;

procedure TChartTooltipTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
end;

procedure TChartTooltipTests.TearDown;
begin
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

procedure TChartTooltipTests.Render_LineChart_HitMap_OneTargetPerDataPoint;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.AddSeries('Netherlands', [72.1, 73.2, 77.4, 79.8]);
    Plot.AddSeries('Belgium', [68.0, 71.1, 76.0, 79.4]);

    var HitMap: TArray<TChartHitTarget>;
    TChartRenderer.Render(Plot, FCanvas, 640, 450, HitMap);

    Assert.AreEqual(8, Length(HitMap));
    for var Target in HitMap do
    begin
      Assert.IsTrue(Target.Radius > 0, 'Line chart hit targets must be circular');
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.Render_BarChart_HitMap_OneTargetPerBar;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Bar;
    Plot.Categories := ['North', 'South', 'East', 'West'];
    Plot.AddSeries('Count', [3, -2, 5, 1]);

    var HitMap: TArray<TChartHitTarget>;
    TChartRenderer.Render(Plot, FCanvas, 640, 450, HitMap);

    Assert.AreEqual(4, Length(HitMap));
    for var Target in HitMap do
    begin
      Assert.AreEqual<Single>(0, Target.Radius, 'Bar chart hit targets must be rectangular');
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.FindTarget_PointInsideNearestCircularTarget_ReturnsItsInfo;
begin
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildCircleTarget(TPointF.Create(100, 100), 12, 'Near')];
  HitMap := HitMap + [BuildCircleTarget(TPointF.Create(300, 300), 12, 'Far')];

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, 102, 101, Info);

  Assert.IsTrue(Found);
  Assert.AreEqual('Near', Info.SeriesName);
end;

procedure TChartTooltipTests.FindTarget_PointInsideTwoOverlappingTargets_ReturnsNearestOne;
begin
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildCircleTarget(TPointF.Create(100, 100), 20, 'A')];
  HitMap := HitMap + [BuildCircleTarget(TPointF.Create(110, 100), 20, 'B')];

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, 108, 100, Info);

  Assert.IsTrue(Found);
  Assert.AreEqual('B', Info.SeriesName);
end;

procedure TChartTooltipTests.FindTarget_PointOutsideEveryTarget_ReturnsFalse;
begin
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildCircleTarget(TPointF.Create(100, 100), 12, 'Near')];

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, 500, 500, Info);

  Assert.IsFalse(Found);
  Assert.IsFalse(Info.HasHit);
end;

procedure TChartTooltipTests.FindTarget_PointInsideRectangularTarget_ReturnsItsInfo;
begin
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildRectTarget(TRectF.Create(50, 100, 90, 200), 'Bar')];

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, 55, 195, Info);

  Assert.IsTrue(Found, 'A point anywhere inside a rectangular target''s bounds must hit it');
  Assert.AreEqual('Bar', Info.SeriesName);
end;

procedure TChartTooltipTests.FindTarget_PointJustOutsideRectangularTarget_ReturnsFalse;
begin
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildRectTarget(TRectF.Create(50, 100, 90, 200), 'Bar')];

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, 91, 150, Info);

  Assert.IsFalse(Found, 'A point just outside a rectangular target''s bounds must miss it');
  Assert.IsFalse(Info.HasHit);
end;

procedure TChartTooltipTests.Draw_ValidInfo_DrawsBoxHighlightAndText;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.FillRect));
  Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.FillCircle));
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('Netherlands'));
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 77.4'));

  const Circle = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillCircle)[0];
  Assert.AreEqual(Info.AnchorX, Circle.CenterX, 0.01, 'the highlight circle must be centered on the hovered anchor');
  Assert.AreEqual(Info.AnchorY, Circle.CenterY, 0.01, 'the highlight circle must be centered on the hovered anchor');
  Assert.AreEqual<TAlphaColor>(Info.Color, Circle.Color, 'the highlight circle must use the hovered point''s own color');

  { The anchor sits well clear of every chart edge, so the box's own edge clamp cannot move
    it: this fixture exercises the placement rule (above the anchor, straddling its X)
    rather than the clamp, which the four corner tests below cover separately. }
  const Box = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect)[0].Bounds;
  Assert.IsTrue(Box.Bottom < Info.AnchorY, 'the tooltip box must sit above the hovered anchor');
  Assert.IsTrue(Box.Left <= Info.AnchorX, 'the tooltip box must straddle the anchor''s X position');
  Assert.IsTrue(Box.Right >= Info.AnchorX, 'the tooltip box must straddle the anchor''s X position');
end;

procedure TChartTooltipTests.Draw_InfoWithoutSeriesName_DrawsOnlyTheValueLine;
begin
  const Info = BuildInfo('', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawText),
    'A tooltip without a series name must draw the value line and nothing else');
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 77.4'));
end;

procedure TChartTooltipTests.Draw_BlankCategoryLabel_DrawsOneLineWithoutTheCategory(const CategoryLabel, SeriesName, Expected: string);
begin
  const Info = BuildInfo(SeriesName, CategoryLabel, 94.5, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawText),
    'A tooltip without a category must draw a single line');
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo(Expected));
end;

procedure TChartTooltipTests.Draw_StackedBarWithEmptyCategory_DrawsSeriesNameAndValueOnOneLine;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.StackedBar;
    Plot.Orientation := TChartOrientation.Horizontal;
    Plot.Categories := [''];
    Plot.AddSeries('2020', [94.5]);
    Plot.AddSeries('2021', [25.5]);
    Plot.AddSeries('2022', [63.5]);

    const RenderCanvas: IChartCanvas = TRecordingCanvas.Create;
    var HitMap: TArray<TChartHitTarget>;
    TChartRenderer.Render(Plot, RenderCanvas, 640, 450, HitMap);

    TChartTooltip.Draw(FCanvas, Plot.Style, HitMap[0].Info, 640, 450);

    Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawText));
    Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('2020: 94.5'));
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.Draw_DutchLocale_FormatsValueWithLocaleDecimalSeparator;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450, 'nl-NL');

  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 77,4'));
end;

procedure TChartTooltipTests.Draw_TwoDecimals_FormatsValueWithTrailingZeros;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450, '', 2);

  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 77.40'));
end;

procedure TChartTooltipTests.Draw_StyleWithTransparentLabelBackground_KeepsTheWhiteTooltipBox;
begin
  { The tooltip floats over whatever ink is under the pointer, with no one color to
    contrast against, so it keeps its opaque box whatever the labels do (SPEC.md 4.29). }
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);
  var Style := TChartStyle.Default;
  Style.LabelBackgroundColor := TAlphaColors.Null;

  TChartTooltip.Draw(FCanvas, Style, Info, 640, 450);

  Assert.AreEqual(1, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, ChartLabelBackground),
    'The tooltip box must stay opaque white');
end;

procedure TChartTooltipTests.Draw_DefaultStyle_DrawsTextInCaptionFontSize;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);
  var Style := TChartStyle.Default;
  Style.CaptionFontSize := 20;

  TChartTooltip.Draw(FCanvas, Style, Info, 640, 450);

  const Text = FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText)[0];
  Assert.AreEqual<Single>(20, Text.TextStyle.Size);
end;

procedure TChartTooltipTests.Draw_TooltipFontSizeSet_DrawsTextInThatSize;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);
  var Style := TChartStyle.Default;
  Style.TooltipFontSize := 12;

  TChartTooltip.Draw(FCanvas, Style, Info, 640, 450);

  const Text = FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText)[0];
  Assert.AreEqual<Single>(12, Text.TextStyle.Size);
end;

procedure TChartTooltipTests.Draw_ScaleFactorTwo_DoublesTheTextSize;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);
  var Style := TChartStyle.Default;
  Style.TooltipFontSize := 12;
  Style.ScaleFactor := 2.0;

  TChartTooltip.Draw(FCanvas, Style, Info, 640, 450);

  const Text = FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawText)[0];
  Assert.AreEqual<Single>(24, Text.TextStyle.Size);
end;

procedure TChartTooltipTests.Draw_ThousandSeparator_GroupsTheValueDigits;
begin
  const Info = BuildInfo('Netherlands', '1992', 40000, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450, '', AutomaticDecimals, True);

  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 40,000'));
end;

procedure TChartTooltipTests.Draw_DefaultFormatting_LeavesTheValueUngrouped;
begin
  const Info = BuildInfo('Netherlands', '1992', 40000, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('1992: 40000'));
end;

procedure TChartTooltipTests.Draw_AnchorAtTopLeftCorner_BoxStaysInsideChartBounds;
begin
  const Info = BuildInfo('Series', 'Cat', 1, 0, 0, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  const Bounds = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect)[0].Bounds;
  Assert.IsTrue(Bounds.Left >= 0);
  Assert.IsTrue(Bounds.Top >= 0);
  Assert.IsTrue(Bounds.Right <= 640);
  Assert.IsTrue(Bounds.Bottom <= 450);
end;

procedure TChartTooltipTests.Draw_AnchorAtBottomRightCorner_BoxStaysInsideChartBounds;
begin
  const Info = BuildInfo('Series', 'Cat', 1, 640, 450, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  const Bounds = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect)[0].Bounds;
  Assert.IsTrue(Bounds.Left >= 0);
  Assert.IsTrue(Bounds.Top >= 0);
  Assert.IsTrue(Bounds.Right <= 640);
  Assert.IsTrue(Bounds.Bottom <= 450);
end;

procedure TChartTooltipTests.Draw_AnchorAtTopRightCorner_BoxStaysInsideChartBounds;
begin
  const Info = BuildInfo('Series', 'Cat', 1, 640, 0, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  const Bounds = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect)[0].Bounds;
  Assert.IsTrue(Bounds.Left >= 0);
  Assert.IsTrue(Bounds.Top >= 0);
  Assert.IsTrue(Bounds.Right <= 640);
  Assert.IsTrue(Bounds.Bottom <= 450);
end;

procedure TChartTooltipTests.Draw_AnchorAtBottomLeftCorner_BoxStaysInsideChartBounds;
begin
  const Info = BuildInfo('Series', 'Cat', 1, 0, 450, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 640, 450);

  const Bounds = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect)[0].Bounds;
  Assert.IsTrue(Bounds.Left >= 0);
  Assert.IsTrue(Bounds.Top >= 0);
  Assert.IsTrue(Bounds.Right <= 640);
  Assert.IsTrue(Bounds.Bottom <= 450);
end;

function TChartTooltipTests.BuildCircleTarget(const Center: TPointF; const Radius: Single; const SeriesName: string): TChartHitTarget;
begin
  Result := Default(TChartHitTarget);
  Result.Center := Center;
  Result.Radius := Radius;
  Result.Info.HasHit := True;
  Result.Info.SeriesName := SeriesName;
end;

function TChartTooltipTests.BuildRectTarget(const Bounds: TRectF; const SeriesName: string): TChartHitTarget;
begin
  Result := Default(TChartHitTarget);
  Result.Bounds := Bounds;
  Result.Info.HasHit := True;
  Result.Info.SeriesName := SeriesName;
end;

function TChartTooltipTests.BuildSectorTarget(const Center: TPointF; const InnerRadius, OuterRadius, StartAngle, SweepAngle: Single;
                                              const CategoryLabel: string): TChartHitTarget;
begin
  Result := Default(TChartHitTarget);
  Result.IsSector := True;
  Result.Center := Center;
  Result.InnerRadius := InnerRadius;
  Result.OuterRadius := OuterRadius;
  Result.StartAngle := StartAngle;
  Result.SweepAngle := SweepAngle;
  Result.Info.HasHit := True;
  Result.Info.CategoryLabel := CategoryLabel;
end;

procedure TChartTooltipTests.FindTarget_PointBetweenInnerAndOuterRadiusWithinAngularSpan_FindsSectorTarget;
begin
  const Center = TPointF.Create(100, 100);
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildSectorTarget(Center, 20, 50, -90, 90, 'Quarter')];

  const Angle = DegToRad(-45);
  const TestPoint = TPointF.Create(Center.X + 35 * Cos(Angle), Center.Y + 35 * Sin(Angle));

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, TestPoint.X, TestPoint.Y, Info);

  Assert.IsTrue(Found, 'A point between InnerRadius and OuterRadius, within the angular span, must hit the sector');
  Assert.AreEqual('Quarter', Info.CategoryLabel);
end;

procedure TChartTooltipTests.FindTarget_PointStraddlingZeroThreeSixtyWraparound_FindsSectorTarget;
begin
  const Center = TPointF.Create(100, 100);
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildSectorTarget(Center, 10, 50, 340, 40, 'Wraparound')];

  { Angle 0 degrees is within [340, 380), which wraps past 360. }
  const TestPoint = TPointF.Create(Center.X + 35, Center.Y);

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, TestPoint.X, TestPoint.Y, Info);

  Assert.IsTrue(Found, 'A sector straddling the 0/360 wraparound must still be found');
  Assert.AreEqual('Wraparound', Info.CategoryLabel);
end;

procedure TChartTooltipTests.FindTarget_PointOutsideSectorRadialBounds_Misses;
begin
  const Center = TPointF.Create(100, 100);
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildSectorTarget(Center, 20, 50, -90, 90, 'Quarter')];

  const Angle = DegToRad(-45);
  const InsideHoleTestPoint = TPointF.Create(Center.X + 10 * Cos(Angle), Center.Y + 10 * Sin(Angle));
  const OutsideOuterTestPoint = TPointF.Create(Center.X + 80 * Cos(Angle), Center.Y + 80 * Sin(Angle));

  var Info: TChartHitInfo;
  Assert.IsFalse(TChartTooltip.FindTarget(HitMap, InsideHoleTestPoint.X, InsideHoleTestPoint.Y, Info),
    'A point closer to the center than InnerRadius must miss');
  Assert.IsFalse(TChartTooltip.FindTarget(HitMap, OutsideOuterTestPoint.X, OutsideOuterTestPoint.Y, Info),
    'A point farther from the center than OuterRadius must miss');
end;

procedure TChartTooltipTests.FindTarget_PointOutsideSectorAngularSpan_Misses;
begin
  const Center = TPointF.Create(100, 100);
  var HitMap: TArray<TChartHitTarget> := [];
  HitMap := HitMap + [BuildSectorTarget(Center, 20, 50, -90, 90, 'Quarter')];

  const Angle = DegToRad(90);
  const TestPoint = TPointF.Create(Center.X + 35 * Cos(Angle), Center.Y + 35 * Sin(Angle));

  var Info: TChartHitInfo;
  const Found = TChartTooltip.FindTarget(HitMap, TestPoint.X, TestPoint.Y, Info);

  Assert.IsFalse(Found, 'A point at the correct radius but outside the angular span must miss');
end;

function TChartTooltipTests.RenderHitMap(const Plot: TChartPlot): TArray<TChartHitTarget>;
begin
  const RenderCanvas: IChartCanvas = TRecordingCanvas.Create;
  TChartRenderer.Render(Plot, RenderCanvas, 640, 450, Result);
end;

function TChartTooltipTests.BuildInfoWithPercentage(const Percentage: Double): TChartHitInfo;
begin
  Result := BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);
  Result.HasPercentage := True;
  Result.Percentage := Percentage;
end;

procedure TChartTooltipTests.Render_PieChart_HitInfoCarriesTheShareOfTheTotal;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.Pie;
    Plot.Categories := ['Wind', 'Solar', 'Gas'];
    Plot.AddSeries('Share', [1, 1, 2]);

    const HitMap = RenderHitMap(Plot);

    Assert.AreEqual(3, Length(HitMap));
    for var Target in HitMap do
    begin
      Assert.IsTrue(Target.Info.HasPercentage, 'Every wedge is a share of the whole pie');
      const ExpectedPercentage = 100 * Target.Info.Value / 4;
      Assert.AreEqual(ExpectedPercentage, Target.Info.Percentage, 0.0001);
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.Render_StackedBarChart_HitInfoCarriesTheShareOfTheStack;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.StackedBar;
    Plot.Categories := ['North', 'South'];
    Plot.AddSeries('Bikes', [1, 3]);
    Plot.AddSeries('Cars', [3, 1]);
    Plot.AddSeries('Buses', [0, 4]);

    const HitMap = RenderHitMap(Plot);

    Assert.AreEqual(6, Length(HitMap));
    for var Target in HitMap do
    begin
      Assert.IsTrue(Target.Info.HasPercentage, 'Every segment is a share of its stack');
      const StackTotal = IfThen(Target.Info.PointIndex = 0, 4, 8);
      const ExpectedPercentage = 100 * Target.Info.Value / StackTotal;
      Assert.AreEqual(ExpectedPercentage, Target.Info.Percentage, 0.0001,
        'A segment''s share is of its own stack, not of the whole chart');
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.Render_LineChart_HitInfoHasNoPercentage;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.AddSeries('Netherlands', [72.1, 73.2, 77.4]);

    const HitMap = RenderHitMap(Plot);

    Assert.AreEqual(3, Length(HitMap));
    for var Target in HitMap do
    begin
      Assert.IsFalse(Target.Info.HasPercentage, 'A line point is not a share of a total');
    end;
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.BuildText_EmptyFormat_ReturnsTheDefaultTwoLines;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  const Text = TChartTooltip.BuildText(Info, '', TAxisOptions.Default, AutomaticDecimals);

  Assert.AreEqual('Netherlands' + sLineBreak + '1992: 77.4', Text);
end;

procedure TChartTooltipTests.BuildText_EmptyFormatAndBlankCategory_ReturnsTheDefaultSingleLine;
begin
  const Info = BuildInfo('2020', '  ', 94.5, 320, 225, ChartBlue);

  const Text = TChartTooltip.BuildText(Info, '', TAxisOptions.Default, AutomaticDecimals);

  Assert.AreEqual('2020: 94.5', Text);
end;

procedure TChartTooltipTests.BuildText_Format_FillsThePlaceholders(const TooltipFormat, Expected: string);
begin
  const Info = BuildInfoWithPercentage(45.4);

  const Text = TChartTooltip.BuildText(Info, TooltipFormat, TAxisOptions.Default, AutomaticDecimals);

  Assert.AreEqual(Expected, Text);
end;

procedure TChartTooltipTests.BuildText_LineBreakEscape_StartsANewLine;
begin
  const Info = BuildInfoWithPercentage(45.4);

  const Text = TChartTooltip.BuildText(Info, '{Category}\n{Value} ({Percentage}%)', TAxisOptions.Default,
                                       AutomaticDecimals);

  Assert.AreEqual('1992' + sLineBreak + '77.4 (45%)', Text);
end;

procedure TChartTooltipTests.BuildText_PointWithoutPercentage_LeavesThePercentageEmpty;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  const Text = TChartTooltip.BuildText(Info, '{Value} ({Percentage}%)', TAxisOptions.Default, AutomaticDecimals);

  Assert.AreEqual('77.4 (%)', Text);
end;

procedure TChartTooltipTests.BuildText_ValueOptions_FormatsTheValueLikeTheAxis;
begin
  const Info = BuildInfo('Netherlands', '1992', 40000, 320, 225, ChartBlue);
  var Options := TAxisOptions.Default;
  Options.UseThousandSeparator := True;
  Options.Decimals := 1;

  const Text = TChartTooltip.BuildText(Info, '{Value}', Options, AutomaticDecimals);

  Assert.AreEqual('40,000.0', Text);
end;

procedure TChartTooltipTests.BuildText_PercentageDecimals_FormatsThePercentageWithThem;
begin
  const Info = BuildInfoWithPercentage(45.4);

  const Text = TChartTooltip.BuildText(Info, '{Percentage}', TAxisOptions.Default, 1);

  Assert.AreEqual('45.4', Text);
end;

procedure TChartTooltipTests.BuildText_StackedBarWithEmptyCategory_FillsSeriesValueAndPercentage;
begin
  const Plot = TChartPlot.Create;
  try
    Plot.Kind := TChartKind.StackedBar;
    Plot.Orientation := TChartOrientation.Horizontal;
    Plot.Categories := [''];
    Plot.AddSeries('2020', [94.5]);
    Plot.AddSeries('2021', [25.5]);
    Plot.AddSeries('2022', [63.5]);

    const HitMap = RenderHitMap(Plot);
    const Text = TChartTooltip.BuildText(HitMap[0].Info, '{Series}: {Value} ({Percentage}%)', Plot.YAxis,
                                         Plot.SegmentLabelDecimals);

    Assert.AreEqual('2020: 94.5 (51%)', Text);
  finally
    Plot.Free;
  end;
end;

procedure TChartTooltipTests.Draw_TextWithLineBreaks_DrawsOneLinePerLine;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, 'First' + sLineBreak + 'Second', 640, 450);

  Assert.AreEqual(2, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawText));
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('First'));
  Assert.IsTrue(FRecordingCanvas.HasTextEqualTo('Second'));
end;

procedure TChartTooltipTests.Draw_EmptyText_DrawsTheHighlightWithoutABox;
begin
  const Info = BuildInfo('Netherlands', '1992', 77.4, 320, 225, ChartBlue);

  TChartTooltip.Draw(FCanvas, TChartStyle.Default, Info, '', 640, 450);

  Assert.AreEqual(1, FRecordingCanvas.CountOfKind(TCanvasCallKind.FillCircle),
    'The hovered point keeps its highlight');
  Assert.AreEqual(0, FRecordingCanvas.CountOfKind(TCanvasCallKind.FillRect), 'An empty text draws no box');
  Assert.AreEqual(0, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawText));
end;

function TChartTooltipTests.BuildInfo(const SeriesName, CategoryLabel: string; const Value: Double;
                                      const AnchorX, AnchorY: Single; const Color: TAlphaColor): TChartHitInfo;
begin
  Result := Default(TChartHitInfo);
  Result.HasHit := True;
  Result.SeriesName := SeriesName;
  Result.CategoryLabel := CategoryLabel;
  Result.Value := Value;
  Result.AnchorX := AnchorX;
  Result.AnchorY := AnchorY;
  Result.Color := Color;
end;

end.
