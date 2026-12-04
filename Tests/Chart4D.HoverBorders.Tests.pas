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
unit Chart4D.HoverBorders.Tests;

/// <summary>
/// Tests for the border the hover overlay draws around a hovered bar or pie or donut
/// wedge (<c>HoverBorderColor</c>, <c>HoverBorderWidth</c>) in place of the highlight dot,
/// through a <c>TChartView</c> and a <c>TRecordingCanvas</c>.
/// </summary>

interface

uses
  System.Types,
  System.UITypes,
  DUnitX.TestFramework,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Types,
  Chart4D.View,
  Chart4D.Tests.RecordingCanvas,
  Chart4D.Tests.Asserts;

type
  [TestFixture]
  THoverBorderTests = class
  private
    FPlot: TChartPlot;
    FView: TChartView;
    FRenderCanvas: TRecordingCanvas;
    FRenderCanvasReference: IChartCanvas;
    FOverlayCanvas: TRecordingCanvas;
    FOverlayCanvasReference: IChartCanvas;

    procedure FillPlot(const Kind: TChartKind);
    procedure SetBorders(const MarkBorderWidth, HoverBorderWidth, ScaleFactor: Single);
    function RenderAndHover(const TargetIndex: Integer): TChartHitTarget;
    procedure DrawOverlay;
    function HoverStrips: TArray<TCanvasCall>;
    function IsInside(const Inner, Outer: TRectF): Boolean;
    function HasEdgeStrip(const Strips: TArray<TCanvasCall>; const Expected: TRectF): Boolean;
    procedure AssertFourStripsInside(const Bounds: TRectF; const Thickness: Single);
    function TooltipBoxCallIndex: Integer;
    function LastHoverCallIndex: Integer;
    function FilledWedgePoints(const Target: TChartHitTarget): TArray<TPointF>;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Bar', 'Bar')]
    [TestCase('Pie', 'Pie')]
    procedure Overlay_ZeroHoverBorderWidth_DrawsTheDotAndNoBorder(const Kind: TChartKind);

    [Test]
    [TestCase('Bar', 'Bar')]
    [TestCase('GroupedBar', 'GroupedBar')]
    [TestCase('Histogram', 'Histogram')]
    [TestCase('Range', 'Range')]
    procedure Overlay_HoveredBar_DrawsTheBorderInsideItAndNoDot(const Kind: TChartKind);

    [Test]
    procedure Overlay_HoveredBar_DrawsTheTooltipBoxOverTheBorder;

    [Test]
    procedure Overlay_HoveredStackedSegment_OutlinesThatSegmentOnly;

    [Test]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure Overlay_HoveredWedge_StrokesItsOutlineAndNoDot(const Kind: TChartKind);

    [Test]
    procedure Overlay_HoveredFullDonutWedge_StrokesBothRings;

    [Test]
    procedure Overlay_HoverBorderThinnerThanMarkBorder_PaintsTheMarkBorderOfThatBarAway;

    [Test]
    procedure Overlay_HoverBorderAtLeastMarkBorder_DrawsOnlyTheHoverBorder;

    [Test]
    procedure Overlay_HoveredLinePoint_KeepsTheDot;

    [Test]
    procedure Render_HoverBorderWidth_LeavesTheRenderUnchanged;

    [Test]
    procedure HitMap_BarAndWedgeTargets_CarryTheirShape;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Chart4D.Renderer,
  Chart4D.Style;

const
  HoverColor = TAlphaColor($FF5A4B3C);
  MarkColor = TAlphaColor($FF3C2B1A);
  ChartWidth = 640;
  ChartHeight = 450;
  PixelTolerance = 0.01;
  UpperSeriesName = 'Upper';
  NoOutlineMessage = 'no outline may be stroked';
  NoBorderMessage = 'no border may be drawn';

procedure THoverBorderTests.Setup;
begin
  FPlot := TChartPlot.Create;
  FView := TChartView.Create(FPlot);
  FRenderCanvas := TRecordingCanvas.Create;
  FRenderCanvasReference := FRenderCanvas;
  FOverlayCanvas := TRecordingCanvas.Create;
  FOverlayCanvasReference := FOverlayCanvas;
end;

procedure THoverBorderTests.TearDown;
begin
  FView.Free;
  FPlot.Free;
  FRenderCanvasReference := nil;
  FRenderCanvas := nil;
  FOverlayCanvasReference := nil;
  FOverlayCanvas := nil;
end;

procedure THoverBorderTests.FillPlot(const Kind: TChartKind);
begin
  case Kind of
    TChartKind.Line:
      begin
        FPlot.Kind := Kind;
        FPlot.AddLineSeries('Only', [1, 2, 3], [10, 20, 30]);
      end;
    TChartKind.Bar:
      begin
        FPlot.Kind := Kind;
        FPlot.Categories := ['A', 'B', 'C'];
        FPlot.AddSeries('Only', [10, 20, 30]);
      end;
    TChartKind.GroupedBar, TChartKind.StackedBar:
      begin
        FPlot.Kind := Kind;
        FPlot.Categories := ['A', 'B', 'C'];
        FPlot.AddSeries('First', [10, 20, 30]);
        FPlot.AddSeries('Second', [15, 25, 35]);
      end;
    TChartKind.Histogram:
      FPlot.SetHistogramData([1, 3, 5, 7, 9], 2);
    TChartKind.Range:
      begin
        FPlot.Kind := Kind;
        FPlot.Categories := ['A', 'B', 'C'];
        FPlot.AddRangeSeries('Span', [1, 2, 3], [5, 6, 7]);
      end;
    TChartKind.Pie, TChartKind.Donut:
      begin
        FPlot.Kind := Kind;
        FPlot.Categories := ['A', 'B', 'C'];
        FPlot.AddSeries('Share', [50, 30, 20]);
      end;
  else
    raise ENotSupportedException.CreateFmt('No hover border test plot for chart kind %d', [Ord(Kind)]);
  end;
end;

procedure THoverBorderTests.SetBorders(const MarkBorderWidth, HoverBorderWidth, ScaleFactor: Single);
begin
  var Style := FPlot.Style;
  Style.MarkBorderColor := MarkColor;
  Style.MarkBorderWidth := MarkBorderWidth;
  Style.HoverBorderColor := HoverColor;
  Style.HoverBorderWidth := HoverBorderWidth;
  Style.ScaleFactor := ScaleFactor;
  FPlot.Style := Style;
end;

function THoverBorderTests.RenderAndHover(const TargetIndex: Integer): TChartHitTarget;
begin
  var Layout: TChartRenderLayout;
  TChartRenderer.Render(FPlot, FRenderCanvasReference, ChartWidth, ChartHeight, Layout);
  Assert.IsTrue(Length(Layout.DataPoints) > TargetIndex, 'the plot must produce the hovered target');
  Result := Layout.DataPoints[TargetIndex];

  const ViewCanvas: IChartCanvas = TRecordingCanvas.Create;
  FView.Render(ViewCanvas, ChartWidth, ChartHeight);

  var HoverPoint := Result.Center;
  if Result.IsSector then
  begin
    const MidAngle = DegToRad(Result.StartAngle + Result.SweepAngle / 2);
    const MidRadius = (Result.InnerRadius + Result.OuterRadius) / 2;
    HoverPoint := TPointF.Create(Result.Center.X + MidRadius * Cos(MidAngle),
                                 Result.Center.Y + MidRadius * Sin(MidAngle));
  end
  else
  begin
    const IsRectangle = (Result.Radius <= 0);
    if IsRectangle then
      HoverPoint := Result.Bounds.CenterPoint;
  end;

  FView.MouseMove(HoverPoint.X, HoverPoint.Y);
  Assert.IsTrue(FView.HasOverlay, 'the pointer must hover the target');
end;

procedure THoverBorderTests.DrawOverlay;
begin
  FView.DrawOverlay(FOverlayCanvasReference, ChartWidth, ChartHeight);
end;

function THoverBorderTests.HoverStrips: TArray<TCanvasCall>;
begin
  Result := [];
  for var Call in FOverlayCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const IsHoverStrip = (Call.Color = HoverColor);
    if IsHoverStrip then
      Result := Result + [Call];
  end;
end;

function THoverBorderTests.IsInside(const Inner, Outer: TRectF): Boolean;
begin
  Result := (Inner.Left >= Outer.Left - PixelTolerance) and
            (Inner.Top >= Outer.Top - PixelTolerance) and
            (Inner.Right <= Outer.Right + PixelTolerance) and
            (Inner.Bottom <= Outer.Bottom + PixelTolerance);
end;

function THoverBorderTests.HasEdgeStrip(const Strips: TArray<TCanvasCall>; const Expected: TRectF): Boolean;
begin
  for var Strip in Strips do
  begin
    const Bounds = Strip.Bounds;
    const IsMatch = SameValue(Bounds.Left, Expected.Left, PixelTolerance) and
                    SameValue(Bounds.Top, Expected.Top, PixelTolerance) and
                    SameValue(Bounds.Right, Expected.Right, PixelTolerance) and
                    SameValue(Bounds.Bottom, Expected.Bottom, PixelTolerance);
    if IsMatch then
      Exit(True);
  end;
  Result := False;
end;

procedure THoverBorderTests.AssertFourStripsInside(const Bounds: TRectF; const Thickness: Single);
begin
  const Strips = HoverStrips;
  Assert.AreEqual(4, Length(Strips), 'the hovered bar takes exactly four border strips');

  const InnerTop = Bounds.Top + Thickness;
  const InnerBottom = Bounds.Bottom - Thickness;
  Assert.IsTrue(HasEdgeStrip(Strips, TRectF.Create(Bounds.Left, Bounds.Top, Bounds.Right, InnerTop)), 'top edge');
  Assert.IsTrue(HasEdgeStrip(Strips, TRectF.Create(Bounds.Left, InnerBottom, Bounds.Right, Bounds.Bottom)),
                'bottom edge');
  Assert.IsTrue(HasEdgeStrip(Strips, TRectF.Create(Bounds.Left, InnerTop, Bounds.Left + Thickness, InnerBottom)),
                'left edge');
  Assert.IsTrue(HasEdgeStrip(Strips, TRectF.Create(Bounds.Right - Thickness, InnerTop, Bounds.Right, InnerBottom)),
                'right edge');
end;

function THoverBorderTests.TooltipBoxCallIndex: Integer;
begin
  const Calls = FOverlayCanvas.Calls;
  for var Index := 0 to Calls.Count - 1 do
  begin
    const IsTooltipBox = (Calls[Index].Kind = TCanvasCallKind.FillRect) and
                         (Calls[Index].Color = ChartLabelBackground);
    if IsTooltipBox then
      Exit(Index);
  end;
  Result := -1;
end;

function THoverBorderTests.LastHoverCallIndex: Integer;
begin
  Result := -1;
  const Calls = FOverlayCanvas.Calls;
  for var Index := 0 to Calls.Count - 1 do
  begin
    const IsHoverCall = (Calls[Index].Color = HoverColor);
    if IsHoverCall then
      Result := Index;
  end;
end;

function THoverBorderTests.FilledWedgePoints(const Target: TChartHitTarget): TArray<TPointF>;
begin
  for var Call in FRenderCanvas.CallsOfKind(TCanvasCallKind.FillPolygon) do
  begin
    const IsHoveredWedge = (Call.Color = Target.Info.Color);
    if IsHoveredWedge then
      Exit(Call.Points);
  end;
  Result := [];
end;

procedure THoverBorderTests.Overlay_ZeroHoverBorderWidth_DrawsTheDotAndNoBorder(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(1, 0, 1);
  RenderAndHover(0);

  DrawOverlay;

  Assert.AreEqual(1, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillCircle), 'the highlight dot stays');
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.DrawPolygon), NoOutlineMessage);
  Assert.AreEqual(0, FOverlayCanvas.CountOfColor(TCanvasCallKind.FillRect, HoverColor), NoBorderMessage);
  Assert.AreEqual(0, FOverlayCanvas.CountOfColor(TCanvasCallKind.FillRect, MarkColor),
                  'the overlay leaves the mark border alone');
end;

procedure THoverBorderTests.Overlay_HoveredBar_DrawsTheBorderInsideItAndNoDot(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(0, 1.5, 2);
  const Target = RenderAndHover(0);

  DrawOverlay;

  const ScaledWidth: Single = 3;
  AssertFourStripsInside(Target.Bounds, ScaledWidth);
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillCircle), 'a bordered bar takes no dot');
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillBackground),
                  'the overlay draws on top of the render, never the chart itself');
end;

procedure THoverBorderTests.Overlay_HoveredBar_DrawsTheTooltipBoxOverTheBorder;
begin
  FillPlot(TChartKind.Bar);
  SetBorders(0, 2, 1);
  RenderAndHover(1);

  DrawOverlay;

  const BoxIndex = TooltipBoxCallIndex;
  Assert.IsTrue(BoxIndex >= 0, 'the tooltip box must be drawn');
  Assert.IsTrue(LastHoverCallIndex < BoxIndex, 'the tooltip box lies on top of the border');
end;

procedure THoverBorderTests.Overlay_HoveredStackedSegment_OutlinesThatSegmentOnly;
begin
  FPlot.Kind := TChartKind.StackedBar;
  FPlot.Categories := ['Only'];
  FPlot.AddSeries('Lower', [10]);
  FPlot.AddSeries(UpperSeriesName, [10]);
  SetBorders(2, 2, 1);
  const Upper = RenderAndHover(1);
  Assert.AreEqual(UpperSeriesName, Upper.Info.SeriesName, 'the second target is the upper segment');

  DrawOverlay;

  { The seam is a full border inside the hovered segment, not the half the shared seam
    strip puts there: the hover border follows the segment, not the column. }
  AssertFourStripsInside(Upper.Bounds, 2);
  for var Strip in HoverStrips do
  begin
    Assert.IsTrue(IsInside(Strip.Bounds, Upper.Bounds), 'no strip may reach into the other segment');
  end;
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillCircle), 'a bordered segment takes no dot');
end;

procedure THoverBorderTests.Overlay_HoveredWedge_StrokesItsOutlineAndNoDot(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(1, 1.5, 2);
  const Target = RenderAndHover(1);

  DrawOverlay;

  const Outlines = FOverlayCanvas.CallsOfKind(TCanvasCallKind.DrawPolygon);
  Assert.AreEqual(1, Length(Outlines), 'only the hovered wedge is outlined');
  Assert.AreEqual<TAlphaColor>(HoverColor, Outlines[0].Color);
  const ScaledWidth: Single = 3;
  Assert.AreEqual(ScaledWidth, Outlines[0].StrokeWidth, PixelTolerance, 'the width must be scaled');

  const Expected = FilledWedgePoints(Target);
  Assert.AreEqual(Length(Expected), Length(Outlines[0].Points), 'the outline must follow the hovered wedge');
  for var Index := 0 to High(Expected) do
  begin
    const Actual = Outlines[0].Points[Index];
    Assert.IsTrue(SameValue(Expected[Index].X, Actual.X, PixelTolerance) and
                  SameValue(Expected[Index].Y, Actual.Y, PixelTolerance),
                  'the outline must run through the wedge''s own vertices');
  end;
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillCircle), 'a bordered wedge takes no dot');
end;

procedure THoverBorderTests.Overlay_HoveredFullDonutWedge_StrokesBothRings;
begin
  FPlot.Kind := TChartKind.Donut;
  FPlot.Categories := ['All'];
  FPlot.AddSeries('Share', [1]);
  SetBorders(0, 2, 1);
  RenderAndHover(0);

  DrawOverlay;

  Assert.AreEqual(2, FOverlayCanvas.CountOfColor(TCanvasCallKind.DrawPolygon, HoverColor),
                  'the outer and the inner ring');
end;

procedure THoverBorderTests.Overlay_HoverBorderThinnerThanMarkBorder_PaintsTheMarkBorderOfThatBarAway;
begin
  FillPlot(TChartKind.Bar);
  SetBorders(4, 1, 1);
  const Target = RenderAndHover(1);

  DrawOverlay;

  const Strips = FOverlayCanvas.CallsOfKind(TCanvasCallKind.FillRect);
  var FillStripCount := 0;
  for var Strip in Strips do
  begin
    const IsFillStrip = (Strip.Color = Target.Info.Color);
    if not IsFillStrip then
      Continue;

    Inc(FillStripCount);
    Assert.IsTrue(IsInside(Strip.Bounds, Target.Bounds), 'only the hovered bar loses its mark border');
  end;
  Assert.AreEqual(4, FillStripCount, 'the mark border of the hovered bar is painted in the bar''s own color');
  AssertFourStripsInside(Target.Bounds, 1);
  Assert.AreEqual(0, FOverlayCanvas.CountOfColor(TCanvasCallKind.FillRect, MarkColor),
                  'the overlay never draws a mark border');
end;

procedure THoverBorderTests.Overlay_HoverBorderAtLeastMarkBorder_DrawsOnlyTheHoverBorder;
begin
  FillPlot(TChartKind.Bar);
  SetBorders(2, 2, 1);
  const Target = RenderAndHover(1);

  DrawOverlay;

  Assert.AreEqual(0, FOverlayCanvas.CountOfColor(TCanvasCallKind.FillRect, Target.Info.Color),
                  'a hover border as wide as the mark border covers it already');
  AssertFourStripsInside(Target.Bounds, 2);
end;

procedure THoverBorderTests.Overlay_HoveredLinePoint_KeepsTheDot;
begin
  FillPlot(TChartKind.Line);
  SetBorders(1, 2, 1);
  RenderAndHover(1);

  DrawOverlay;

  Assert.AreEqual(1, FOverlayCanvas.CountOfKind(TCanvasCallKind.FillCircle), 'a line point keeps its dot');
  Assert.AreEqual(0, FOverlayCanvas.CountOfKind(TCanvasCallKind.DrawPolygon), NoOutlineMessage);
  Assert.AreEqual(0, FOverlayCanvas.CountOfColor(TCanvasCallKind.FillRect, HoverColor), NoBorderMessage);
end;

procedure THoverBorderTests.Render_HoverBorderWidth_LeavesTheRenderUnchanged;
begin
  FillPlot(TChartKind.StackedBar);
  SetBorders(1, 0, 1);
  const WithoutHoverBorder = TRecordingCanvas.Create;
  const WithoutHoverBorderReference: IChartCanvas = WithoutHoverBorder;
  TChartRenderer.Render(FPlot, WithoutHoverBorderReference, ChartWidth, ChartHeight);

  SetBorders(1, 3, 1);
  const WithHoverBorder = TRecordingCanvas.Create;
  const WithHoverBorderReference: IChartCanvas = WithHoverBorder;
  TChartRenderer.Render(FPlot, WithHoverBorderReference, ChartWidth, ChartHeight);

  Assert.AreEqual(WithoutHoverBorder.Calls.Count, WithHoverBorder.Calls.Count, 'the render draws the same calls');
  for var Index := 0 to WithHoverBorder.Calls.Count - 1 do
  begin
    Assert.AreEqual<TCanvasCallKind>(WithoutHoverBorder.Calls[Index].Kind, WithHoverBorder.Calls[Index].Kind);
    Assert.AreEqual<TAlphaColor>(WithoutHoverBorder.Calls[Index].Color, WithHoverBorder.Calls[Index].Color);
  end;
end;

procedure THoverBorderTests.HitMap_BarAndWedgeTargets_CarryTheirShape;
begin
  FillPlot(TChartKind.Donut);
  SetBorders(0, 0, 1);
  const Wedge = RenderAndHover(0);

  Assert.AreEqual<TChartMarkShape>(TChartMarkShape.Wedge, Wedge.Info.Shape);
  Assert.AreEqual(Wedge.Center.X, Wedge.Info.Sector.Center.X, PixelTolerance);
  Assert.AreEqual(Wedge.Center.Y, Wedge.Info.Sector.Center.Y, PixelTolerance);
  Assert.AreEqual(Wedge.InnerRadius, Wedge.Info.Sector.InnerRadius, PixelTolerance);
  Assert.AreEqual(Wedge.OuterRadius, Wedge.Info.Sector.OuterRadius, PixelTolerance);
  Assert.AreEqual(Wedge.StartAngle, Wedge.Info.Sector.StartAngle, PixelTolerance);
  Assert.AreEqual(Wedge.SweepAngle, Wedge.Info.Sector.SweepAngle, PixelTolerance);

  FPlot.ClearSeries;
  FillPlot(TChartKind.Bar);
  const Bar = RenderAndHover(0);

  Assert.AreEqual<TChartMarkShape>(TChartMarkShape.Bar, Bar.Info.Shape);
  const IsSameRectangle = (IsInside(Bar.Bounds, Bar.Info.Bounds) and IsInside(Bar.Info.Bounds, Bar.Bounds));
  Assert.IsTrue(IsSameRectangle, 'a bar carries its own rectangle');

  FPlot.ClearSeries;
  FillPlot(TChartKind.Line);
  const LinePoint = RenderAndHover(0);

  Assert.AreEqual<TChartMarkShape>(TChartMarkShape.Point, LinePoint.Info.Shape);
end;

end.
