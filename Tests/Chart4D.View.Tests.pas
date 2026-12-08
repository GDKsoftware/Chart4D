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
unit Chart4D.View.Tests;

/// <summary>
/// Tests for <c>TChartView</c>: when a render is skipped or repeated, which hover events
/// and repaint requests pointer moves produce, when the tooltip overlay is drawn, and
/// that the view lets go of the plot's <c>OnChanged</c> when it is destroyed.
/// </summary>

interface

uses
  DUnitX.TestFramework,
  Chart4D.Tests.Asserts,
  Chart4D.Canvas.Interfaces,
  Chart4D.Types,
  Chart4D.Plot,
  Chart4D.View,
  Chart4D.Tests.RecordingCanvas;

type
  [TestFixture]
  TChartViewTests = class
  private const
    ViewWidth = 640;
    ViewHeight = 450;
    LineSeriesName = 'Visitors';

  private
    FPlot: TChartPlot;
    FView: TChartView;
    FHoverEventCount: Integer;
    FLastHoverInfo: TChartHitInfo;
    FLastHoverSender: TObject;
    FRepaintRequestCount: Integer;
    FAfterRenderCount: Integer;
    FAfterRenderSender: TObject;
    FAfterRenderLayout: TChartRenderLayout;
    FTooltipTextCount: Integer;
    FTooltipTextSender: TObject;
    FTooltipTextInfo: TChartHitInfo;
    FTooltipTextReceived: string;
    FTooltipTextReplacement: string;

    procedure HandleDataPointHover(Sender: TObject; const Info: TChartHitInfo);
    procedure HandleRepaintRequest(Sender: TObject);
    procedure HandleAfterRenderDrawingAMarker(Sender: TObject; const Canvas: IChartCanvas;
                                              const Layout: TChartRenderLayout);
    procedure HandleTooltipTextReplacingIt(Sender: TObject; const Info: TChartHitInfo; var Text: string);
    function RenderCallCount(const Width, Height: Single): NativeInt;
    function FirstBarTarget: TChartHitTarget;
    function DataPointTarget(const Index: Integer): TChartHitTarget;
    procedure HoverFirstBar;
    procedure HoverBar(const Index: Integer);
    procedure ShowLineOver(const XValues: TArray<Double>; const DateMode: TAxisDateMode);
    procedure HoverPoint(const Index: Integer);

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Render_FirstCall_DrawsPlot;

    [Test]
    procedure Render_WhileStillValid_DrawsNothing;

    [Test]
    procedure Render_AfterPlotChange_DrawsAgain;

    [Test]
    procedure Render_AfterSizeChange_DrawsAgain;

    [Test]
    procedure Render_AfterInvalidate_DrawsAgain;

    [Test]
    procedure NeedsRender_AfterRenderAtSameSize_ReturnsFalse;

    [Test]
    procedure PlotChange_RequestsRepaintWithoutHoverEvent;

    [Test]
    procedure Invalidate_RequestsNoRepaint;

    [Test]
    procedure MouseMove_OntoDataPoint_FiresHoverEventAndRequestsRepaint;

    [Test]
    procedure MouseMove_WithinSameDataPoint_FiresNothing;

    [Test]
    procedure MouseMove_BeforeFirstRender_FiresNothing;

    [Test]
    procedure MouseMove_ShowTooltipsFalse_FiresNothing;

    [Test]
    procedure MouseLeave_AfterHover_FiresMissAndRequestsRepaint;

    [Test]
    procedure MouseLeave_NothingHovered_FiresNothing;

    [Test]
    procedure DrawOverlay_NothingHovered_DrawsNothing;

    [Test]
    procedure DrawOverlay_ShowTooltipsFalse_DrawsNothing;

    [Test]
    procedure DrawOverlay_DataPointHovered_DrawsTooltip;

    [Test]
    procedure DrawOverlay_ValueAxisFormatting_TooltipReadsTheWayTheAxisDoes;

    [Test]
    procedure DrawOverlay_DateXAxis_TooltipShowsThePointsDate;

    [Test]
    procedure DrawOverlay_DateXAxisCoarserThanTheData_TooltipKeepsTheDayOfThePoint;

    [Test]
    procedure DrawOverlay_LocalizedDateXAxis_TooltipFollowsTheAxisLocale;

    [Test]
    procedure DrawOverlay_NumericContinuousXAxis_TooltipShowsTheFormattedNumber;

    [Test]
    procedure DrawOverlay_DateModeOnCategoryAxis_TooltipShowsTheCategory;

    [Test]
    procedure DrawOverlay_TooltipFormatSet_DrawsTheFormattedText;

    [Test]
    procedure DrawOverlay_TooltipFormatWithPercentageOnPie_DrawsTheShare;

    [Test]
    procedure OnTooltipText_DataPointHovered_ReceivesThePointAndTheDefaultText;

    [Test]
    procedure OnTooltipText_TooltipFormatSet_ReceivesTheFormattedText;

    [Test]
    procedure OnTooltipText_TextAssigned_ReplacesTheTooltip;

    [Test]
    procedure OnTooltipText_TextEmptied_DrawsTheHighlightWithoutABox;

    [Test]
    procedure OnTooltipText_DateXAxis_ReceivesTheDateAndReplacesIt;

    [Test]
    procedure Destroy_ReleasesPlotOnChanged;

    [Test]
    procedure Destroy_PlotOnChangedReassigned_LeavesItAlone;

    [Test]
    procedure OnAfterRender_Render_FiresOnceOnTopOfTheChart;

    [Test]
    procedure OnAfterRender_RenderWhileStillValid_DoesNotFire;

    [Test]
    procedure OnAfterRender_Layout_DescribesTheRender;

    [Test]
    procedure RenderSnapshot_WhileStillValid_DrawsAndFires;

    [Test]
    procedure RenderSnapshot_AtAnotherSize_LeavesTheScreenRenderAlone;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.UITypes,
  Chart4D.Renderer;

const
  /// <summary>The color of the line the after-render handler draws, so the tests can find it.</summary>
  MarkerColor = TAlphaColor($FFFF00FF);

procedure TChartViewTests.Setup;
begin
  FPlot := TChartPlot.Create;
  FPlot.Kind := TChartKind.Bar;
  FPlot.Title := 'Life expectancy';
  FPlot.Categories := ['Netherlands', 'Belgium', 'France'];
  FPlot.AddSeries('2020', [81.4, 80.7, 82.2]);

  FView := TChartView.Create(FPlot);
  FView.OnDataPointHover := HandleDataPointHover;
  FView.OnRepaintRequest := HandleRepaintRequest;

  FHoverEventCount := 0;
  FLastHoverInfo := Default(TChartHitInfo);
  FLastHoverSender := nil;
  FRepaintRequestCount := 0;
  FAfterRenderCount := 0;
  FAfterRenderSender := nil;
  FAfterRenderLayout := Default(TChartRenderLayout);
  FTooltipTextCount := 0;
  FTooltipTextSender := nil;
  FTooltipTextInfo := Default(TChartHitInfo);
  FTooltipTextReceived := '';
  FTooltipTextReplacement := '';
end;

procedure TChartViewTests.TearDown;
begin
  FView.Free;
  FView := nil;
  FPlot.Free;
  FPlot := nil;
end;

procedure TChartViewTests.HandleDataPointHover(Sender: TObject; const Info: TChartHitInfo);
begin
  Inc(FHoverEventCount);
  FLastHoverInfo := Info;
  FLastHoverSender := Sender;
end;

procedure TChartViewTests.HandleRepaintRequest(Sender: TObject);
begin
  Inc(FRepaintRequestCount);
end;

/// <summary>
/// Records the event and draws a diagonal line in <c>MarkerColor</c>, the way an
/// application would draw its own addition on top of the chart.
/// </summary>
procedure TChartViewTests.HandleAfterRenderDrawingAMarker(Sender: TObject; const Canvas: IChartCanvas;
                                                          const Layout: TChartRenderLayout);
begin
  Inc(FAfterRenderCount);
  FAfterRenderSender := Sender;
  FAfterRenderLayout := Layout;
  Canvas.DrawLine(0, 0, Layout.Width, Layout.Height, MarkerColor, 1, False);
end;

/// <summary>
/// Records the event and what it received, then replaces the text with
/// <c>FTooltipTextReplacement</c>.
/// </summary>
procedure TChartViewTests.HandleTooltipTextReplacingIt(Sender: TObject; const Info: TChartHitInfo; var Text: string);
begin
  Inc(FTooltipTextCount);
  FTooltipTextSender := Sender;
  FTooltipTextInfo := Info;
  FTooltipTextReceived := Text;
  Text := FTooltipTextReplacement;
end;

function TChartViewTests.RenderCallCount(const Width, Height: Single): NativeInt;
begin
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;
  FView.Render(CanvasReference, Width, Height);
  Result := Canvas.Calls.Count;
end;

function TChartViewTests.FirstBarTarget: TChartHitTarget;
begin
  Result := DataPointTarget(0);
end;

function TChartViewTests.DataPointTarget(const Index: Integer): TChartHitTarget;
begin
  { The recording canvas measures text deterministically, so an independent render at the
    view's size lays the bars out at exactly the pixels the view hit-tests against. }
  const CanvasReference: IChartCanvas = TRecordingCanvas.Create;
  var HitMap: TArray<TChartHitTarget>;
  TChartRenderer.Render(FPlot, CanvasReference, ViewWidth, ViewHeight, HitMap);
  Assert.IsTrue(Length(HitMap) > Index, 'The fixture plot must produce a hit target for every data point');
  Result := HitMap[Index];
end;

procedure TChartViewTests.HoverFirstBar;
begin
  HoverBar(0);
end;

procedure TChartViewTests.HoverBar(const Index: Integer);
begin
  RenderCallCount(ViewWidth, ViewHeight);
  const Target = DataPointTarget(Index);
  FView.MouseMove(Target.Bounds.CenterPoint.X, Target.Bounds.CenterPoint.Y);
end;

procedure TChartViewTests.ShowLineOver(const XValues: TArray<Double>; const DateMode: TAxisDateMode);
begin
  FPlot.Kind := TChartKind.Line;
  FPlot.ClearSeries;
  const Series = FPlot.AddSeries(LineSeriesName, [120, 150, 90]);
  Series.XValues := XValues;

  var AxisOptions := FPlot.XAxis;
  AxisOptions.DateMode := DateMode;
  FPlot.XAxis := AxisOptions;
end;

procedure TChartViewTests.HoverPoint(const Index: Integer);
begin
  RenderCallCount(ViewWidth, ViewHeight);
  const Target = DataPointTarget(Index);
  FView.MouseMove(Target.Info.AnchorX, Target.Info.AnchorY);
end;

procedure TChartViewTests.Render_FirstCall_DrawsPlot;
begin
  Assert.IsTrue(RenderCallCount(ViewWidth, ViewHeight) > 0, 'The first render must draw the plot');
end;

procedure TChartViewTests.Render_WhileStillValid_DrawsNothing;
begin
  RenderCallCount(ViewWidth, ViewHeight);

  Assert.AreEqual(0, RenderCallCount(ViewWidth, ViewHeight),
    'A render at the same size with no plot change must draw nothing');
end;

procedure TChartViewTests.Render_AfterPlotChange_DrawsAgain;
begin
  RenderCallCount(ViewWidth, ViewHeight);
  FPlot.Subtitle := 'Years at birth';

  Assert.IsTrue(RenderCallCount(ViewWidth, ViewHeight) > 0, 'A plot change must make the next render draw');
end;

procedure TChartViewTests.Render_AfterSizeChange_DrawsAgain;
begin
  RenderCallCount(ViewWidth, ViewHeight);

  Assert.IsTrue(RenderCallCount(ViewWidth + 10, ViewHeight) > 0, 'A wider render must draw');
  Assert.IsTrue(RenderCallCount(ViewWidth + 10, ViewHeight + 10) > 0, 'A taller render must draw');
end;

procedure TChartViewTests.Render_AfterInvalidate_DrawsAgain;
begin
  RenderCallCount(ViewWidth, ViewHeight);
  FView.Invalidate;

  Assert.IsTrue(RenderCallCount(ViewWidth, ViewHeight) > 0, 'Invalidate must make the next render draw');
end;

procedure TChartViewTests.NeedsRender_AfterRenderAtSameSize_ReturnsFalse;
begin
  Assert.IsTrue(FView.NeedsRender(ViewWidth, ViewHeight), 'A view that never rendered needs a render');

  RenderCallCount(ViewWidth, ViewHeight);

  Assert.IsFalse(FView.NeedsRender(ViewWidth, ViewHeight), 'A fresh render at this size is still valid');
  Assert.IsTrue(FView.NeedsRender(ViewWidth, ViewHeight + 1), 'Another size needs a render');
end;

procedure TChartViewTests.PlotChange_RequestsRepaintWithoutHoverEvent;
begin
  FPlot.Subtitle := 'Years at birth';

  Assert.AreEqual(1, FRepaintRequestCount, 'A plot change must request exactly one repaint');
  Assert.AreEqual(0, FHoverEventCount, 'A plot change must not fire OnDataPointHover');
end;

procedure TChartViewTests.Invalidate_RequestsNoRepaint;
begin
  FView.Invalidate;

  Assert.AreEqual(0, FRepaintRequestCount, 'Invalidate is for a caller that repaints anyway');
end;

procedure TChartViewTests.MouseMove_OntoDataPoint_FiresHoverEventAndRequestsRepaint;
begin
  HoverFirstBar;

  Assert.AreEqual(1, FHoverEventCount, 'Entering a bar must fire OnDataPointHover once');
  Assert.IsTrue(FLastHoverInfo.HasHit, 'The event must report a hit');
  Assert.AreEqual('Netherlands', FLastHoverInfo.CategoryLabel, 'The event must report the hovered bar');
  Assert.AreSame(FView, FLastHoverSender, 'The view must pass itself as Sender');
  Assert.AreEqual(1, FRepaintRequestCount, 'Entering a bar must request one repaint');
end;

procedure TChartViewTests.MouseMove_WithinSameDataPoint_FiresNothing;
begin
  HoverFirstBar;
  const Target = FirstBarTarget;

  FView.MouseMove(Target.Bounds.CenterPoint.X, Target.Bounds.CenterPoint.Y + 1);

  Assert.AreEqual(1, FHoverEventCount, 'Moving within the hovered bar must not fire again');
  Assert.AreEqual(1, FRepaintRequestCount, 'Moving within the hovered bar must not request a repaint');
end;

procedure TChartViewTests.MouseMove_BeforeFirstRender_FiresNothing;
begin
  const Target = FirstBarTarget;

  FView.MouseMove(Target.Bounds.CenterPoint.X, Target.Bounds.CenterPoint.Y);

  Assert.AreEqual(0, FHoverEventCount, 'Without a render there is no hit map to hover');
  Assert.AreEqual(0, FRepaintRequestCount, 'Without a hover change there is nothing to repaint');
end;

procedure TChartViewTests.MouseMove_ShowTooltipsFalse_FiresNothing;
begin
  FView.ShowTooltips := False;

  HoverFirstBar;

  Assert.AreEqual(0, FHoverEventCount, 'With tooltips off, hovering must not fire OnDataPointHover');
  Assert.AreEqual(0, FRepaintRequestCount, 'With tooltips off, hovering must not request a repaint');
end;

procedure TChartViewTests.MouseLeave_AfterHover_FiresMissAndRequestsRepaint;
begin
  HoverFirstBar;

  FView.MouseLeave;

  Assert.AreEqual(2, FHoverEventCount, 'Leaving must fire OnDataPointHover once more');
  Assert.IsFalse(FLastHoverInfo.HasHit, 'Leaving must report no hit');
  Assert.AreEqual(2, FRepaintRequestCount, 'Leaving must request one more repaint');
  Assert.IsFalse(FView.HasOverlay, 'Nothing is hovered after leaving');
end;

procedure TChartViewTests.MouseLeave_NothingHovered_FiresNothing;
begin
  RenderCallCount(ViewWidth, ViewHeight);

  FView.MouseLeave;

  Assert.AreEqual(0, FHoverEventCount, 'Leaving without a hovered point must not fire');
  Assert.AreEqual(0, FRepaintRequestCount, 'Leaving without a hovered point must not request a repaint');
end;

procedure TChartViewTests.DrawOverlay_NothingHovered_DrawsNothing;
begin
  RenderCallCount(ViewWidth, ViewHeight);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsFalse(FView.HasOverlay, 'Nothing is hovered');
  Assert.AreEqual(0, Canvas.Calls.Count, 'Without a hovered point no overlay may be drawn');
end;

procedure TChartViewTests.DrawOverlay_ShowTooltipsFalse_DrawsNothing;
begin
  HoverFirstBar;
  FView.ShowTooltips := False;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsFalse(FView.HasOverlay, 'Turning tooltips off hides the overlay');
  Assert.AreEqual(0, Canvas.Calls.Count, 'With tooltips off no overlay may be drawn');
end;

procedure TChartViewTests.DrawOverlay_DataPointHovered_DrawsTooltip;
begin
  HoverFirstBar;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(FView.HasOverlay, 'A hovered bar shows an overlay');
  Assert.AreEqual(1, Canvas.CountOfKind(TCanvasCallKind.FillCircle), 'The overlay must draw the highlight');
  Assert.IsTrue(Canvas.CountOfKind(TCanvasCallKind.FillRect) > 0, 'The overlay must draw the tooltip box');
  Assert.IsTrue(Canvas.HasTextEqualTo('2020'), 'The tooltip must name the hovered series');
  Assert.AreEqual(0, Canvas.CountOfKind(TCanvasCallKind.FillBackground),
    'The overlay must draw on top of the render, never the chart itself');
end;

procedure TChartViewTests.DrawOverlay_ValueAxisFormatting_TooltipReadsTheWayTheAxisDoes;
begin
  { A tooltip that formats its value differently from the axis right next to it reads as a
    different number, so the view must hand the tooltip the value axis' own settings. }
  FPlot.ClearSeries;
  FPlot.AddSeries('2020', [40000, 30000, 20000]);

  var AxisOptions := FPlot.YAxis;
  AxisOptions.UseThousandSeparator := True;
  AxisOptions.Decimals := 1;
  FPlot.YAxis := AxisOptions;

  HoverFirstBar;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('Netherlands: 40,000.0'),
    'The tooltip must group and round its value exactly as the value axis does');
end;

procedure TChartViewTests.DrawOverlay_DateXAxis_TooltipShowsThePointsDate;
begin
  const FirstDay = EncodeDate(2024, 3, 4);
  ShowLineOver([FirstDay, FirstDay + 1, FirstDay + 2], TAxisDateMode.Day);
  HoverPoint(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('5 Mar 2024: 150'),
    'On a date axis the tooltip must show the point''s date, not the number behind it');
end;

procedure TChartViewTests.DrawOverlay_DateXAxisCoarserThanTheData_TooltipKeepsTheDayOfThePoint;
begin
  { Eighteen months of data resolve Auto to a month axis; a tooltip at that granularity
    would read "Mar 2024" for every day in March. }
  ShowLineOver([EncodeDate(2024, 1, 1), EncodeDate(2024, 3, 15), EncodeDate(2025, 6, 30)], TAxisDateMode.Auto);
  HoverPoint(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('15 Mar 2024: 150'), 'The tooltip must name the day the point is on');
end;

procedure TChartViewTests.DrawOverlay_LocalizedDateXAxis_TooltipFollowsTheAxisLocale;
begin
  const PointDate = EncodeDate(2024, 3, 5);
  ShowLineOver([PointDate - 1, PointDate, PointDate + 1], TAxisDateMode.Day);
  var AxisOptions := FPlot.XAxis;
  AxisOptions.LocaleName := 'de-DE';
  FPlot.XAxis := AxisOptions;
  HoverPoint(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  const GermanDate = FormatDateTime('d MMM yyyy', PointDate, TFormatSettings.Create('de-DE'));
  Assert.IsTrue(Canvas.HasTextEqualTo(GermanDate + ': 150'),
    'The tooltip date must use the month names of the X axis'' locale');
end;

procedure TChartViewTests.DrawOverlay_NumericContinuousXAxis_TooltipShowsTheFormattedNumber;
begin
  ShowLineOver([1.5, 2.5, 3.5], TAxisDateMode.None);
  HoverPoint(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('2.5: 150'), 'A numeric X axis keeps the formatted X value');
end;

procedure TChartViewTests.DrawOverlay_DateModeOnCategoryAxis_TooltipShowsTheCategory;
begin
  var AxisOptions := FPlot.XAxis;
  AxisOptions.DateMode := TAxisDateMode.Auto;
  FPlot.XAxis := AxisOptions;
  HoverBar(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('Belgium: 80.7'), 'DateMode has no effect on a category axis');
end;

procedure TChartViewTests.DrawOverlay_TooltipFormatSet_DrawsTheFormattedText;
begin
  FView.TooltipFormat := '{Category} - {Value}';
  HoverBar(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual(1, Canvas.CountOfKind(TCanvasCallKind.DrawText), 'The format holds a single line');
  Assert.IsTrue(Canvas.HasTextEqualTo('Belgium - 80.7'), 'The tooltip must follow TooltipFormat');
end;

procedure TChartViewTests.DrawOverlay_TooltipFormatWithPercentageOnPie_DrawsTheShare;
begin
  FPlot.Kind := TChartKind.Pie;
  FPlot.ClearSeries;
  FPlot.AddSeries('Share', [1, 1, 2]);
  FView.TooltipFormat := '{Category}\n{Value} ({Percentage}%)';
  RenderCallCount(ViewWidth, ViewHeight);
  const Wedge = DataPointTarget(2);
  FView.MouseMove(Wedge.Info.AnchorX, Wedge.Info.AnchorY);
  const Canvas = TRecordingCanvas.Create;
  const OverlayReference: IChartCanvas = Canvas;

  FView.DrawOverlay(OverlayReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.HasTextEqualTo('France'), 'The first line holds the category');
  Assert.IsTrue(Canvas.HasTextEqualTo('2 (50%)'), 'The second line holds the value and its share of the pie');
end;

procedure TChartViewTests.OnTooltipText_DataPointHovered_ReceivesThePointAndTheDefaultText;
begin
  FView.OnTooltipText := HandleTooltipTextReplacingIt;
  FTooltipTextReplacement := 'Replaced';
  HoverBar(2);
  const CanvasReference: IChartCanvas = TRecordingCanvas.Create;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual(1, FTooltipTextCount, 'Drawing the tooltip fires the event once');
  Assert.AreSame(FView, FTooltipTextSender, 'The view is the sender');
  Assert.AreEqual(2, FTooltipTextInfo.PointIndex, 'The event must report the hovered bar');
  Assert.AreEqual(0, FTooltipTextInfo.SeriesIndex);
  Assert.AreEqual('2020', FTooltipTextInfo.SeriesName);
  Assert.AreEqual('France', FTooltipTextInfo.CategoryLabel);
  Assert.AreEqual(82.2, FTooltipTextInfo.Value, 0.0001);
  Assert.AreEqual('2020' + sLineBreak + 'France: 82.2', FTooltipTextReceived,
    'Without a TooltipFormat the event receives the default text');
end;

procedure TChartViewTests.OnTooltipText_TooltipFormatSet_ReceivesTheFormattedText;
begin
  FView.OnTooltipText := HandleTooltipTextReplacingIt;
  FView.TooltipFormat := '{Series}: {Value}';
  HoverFirstBar;
  const CanvasReference: IChartCanvas = TRecordingCanvas.Create;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual('2020: 81.4', FTooltipTextReceived);
end;

procedure TChartViewTests.OnTooltipText_TextAssigned_ReplacesTheTooltip;
begin
  FView.OnTooltipText := HandleTooltipTextReplacingIt;
  FTooltipTextReplacement := 'Netherlands' + sLineBreak + 'Highest in 2020';
  HoverFirstBar;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual(2, Canvas.CountOfKind(TCanvasCallKind.DrawText), 'Only the replacement is drawn');
  Assert.IsTrue(Canvas.HasTextEqualTo('Netherlands'));
  Assert.IsTrue(Canvas.HasTextEqualTo('Highest in 2020'));
end;

procedure TChartViewTests.OnTooltipText_TextEmptied_DrawsTheHighlightWithoutABox;
begin
  FView.OnTooltipText := HandleTooltipTextReplacingIt;
  FTooltipTextReplacement := '';
  HoverFirstBar;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual(1, Canvas.CountOfKind(TCanvasCallKind.FillCircle), 'The hovered bar keeps its highlight');
  Assert.AreEqual(0, Canvas.CountOfKind(TCanvasCallKind.FillRect), 'An empty text draws no box');
  Assert.AreEqual(0, Canvas.CountOfKind(TCanvasCallKind.DrawText));
end;

procedure TChartViewTests.OnTooltipText_DateXAxis_ReceivesTheDateAndReplacesIt;
begin
  const FirstDay = EncodeDate(2024, 3, 4);
  ShowLineOver([FirstDay, FirstDay + 1, FirstDay + 2], TAxisDateMode.Day);
  FView.OnTooltipText := HandleTooltipTextReplacingIt;
  FTooltipTextReplacement := 'Tuesday';
  HoverPoint(1);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.DrawOverlay(CanvasReference, ViewWidth, ViewHeight);

  const ExpectedDate = '5 Mar 2024';
  Assert.AreEqual(ExpectedDate, FTooltipTextInfo.CategoryLabel, 'The event must report the point''s date');
  Assert.AreEqual(LineSeriesName + sLineBreak + ExpectedDate + ': 150', FTooltipTextReceived);
  Assert.AreEqual(1, Canvas.CountOfKind(TCanvasCallKind.DrawText), 'Only the replacement is drawn');
  Assert.IsTrue(Canvas.HasTextEqualTo('Tuesday'));
end;

procedure TChartViewTests.Destroy_ReleasesPlotOnChanged;
begin
  FView.Free;
  FView := nil;

  Assert.IsFalse(Assigned(FPlot.OnChanged), 'A destroyed view must not stay subscribed to the plot');
end;

procedure TChartViewTests.Destroy_PlotOnChangedReassigned_LeavesItAlone;
begin
  FPlot.OnChanged := HandleRepaintRequest;

  FView.Free;
  FView := nil;

  Assert.IsTrue(Assigned(FPlot.OnChanged), 'A handler assigned after the view took over must survive the view');
end;

procedure TChartViewTests.OnAfterRender_Render_FiresOnceOnTopOfTheChart;
begin
  FView.OnAfterRender := HandleAfterRenderDrawingAMarker;
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.Render(CanvasReference, ViewWidth, ViewHeight);

  Assert.AreEqual(1, FAfterRenderCount, 'One render fires the event once');
  Assert.AreSame(FView, FAfterRenderSender, 'The view is the sender');
  Assert.IsTrue(Canvas.Calls.Count > 1, 'The chart itself must be drawn as well');
  const LastCall = Canvas.Calls[Canvas.Calls.Count - 1];
  Assert.AreEqual<TAlphaColor>(MarkerColor, LastCall.Color,
    'What the handler draws comes after the chart, so it lands on top of it');
end;

procedure TChartViewTests.OnAfterRender_RenderWhileStillValid_DoesNotFire;
begin
  FView.OnAfterRender := HandleAfterRenderDrawingAMarker;

  RenderCallCount(ViewWidth, ViewHeight);
  RenderCallCount(ViewWidth, ViewHeight);

  Assert.AreEqual(1, FAfterRenderCount,
    'A render that draws nothing must not fire: the surface still holds the earlier additions');
end;

procedure TChartViewTests.OnAfterRender_Layout_DescribesTheRender;
begin
  FView.OnAfterRender := HandleAfterRenderDrawingAMarker;

  RenderCallCount(ViewWidth, ViewHeight);

  Assert.AreEqual(Double(ViewWidth), Double(FAfterRenderLayout.Width));
  Assert.AreEqual(Double(ViewHeight), Double(FAfterRenderLayout.Height));
  Assert.AreEqual(3, Length(FAfterRenderLayout.DataPoints), 'One data point per bar');

  const ExpectedBounds = FirstBarTarget.Bounds;
  const ReportedBounds = FAfterRenderLayout.DataPoints[0].Bounds;
  Assert.IsTrue(ExpectedBounds.EqualsTo(ReportedBounds, 0.01), 'The layout places the first bar where it was drawn');
end;

procedure TChartViewTests.RenderSnapshot_WhileStillValid_DrawsAndFires;
begin
  FView.OnAfterRender := HandleAfterRenderDrawingAMarker;
  RenderCallCount(ViewWidth, ViewHeight);
  const Canvas = TRecordingCanvas.Create;
  const CanvasReference: IChartCanvas = Canvas;

  FView.RenderSnapshot(CanvasReference, ViewWidth, ViewHeight);

  Assert.IsTrue(Canvas.Calls.Count > 1, 'A snapshot always draws the chart');
  Assert.AreEqual(2, FAfterRenderCount, 'A snapshot fires the event, so an export holds the additions too');
  Assert.IsFalse(FView.NeedsRender(ViewWidth, ViewHeight), 'A snapshot leaves the render on screen valid');
end;

procedure TChartViewTests.RenderSnapshot_AtAnotherSize_LeavesTheScreenRenderAlone;
begin
  RenderCallCount(ViewWidth, ViewHeight);
  const CanvasReference: IChartCanvas = TRecordingCanvas.Create;

  FView.RenderSnapshot(CanvasReference, ViewWidth / 2, ViewHeight / 2);

  Assert.IsFalse(FView.NeedsRender(ViewWidth, ViewHeight), 'A smaller snapshot must not make the screen render stale');
  const Target = FirstBarTarget;
  FView.MouseMove(Target.Bounds.CenterPoint.X, Target.Bounds.CenterPoint.Y);
  Assert.IsTrue(FLastHoverInfo.HasHit, 'Hover still tracks the bars at their size on screen');
end;

end.
