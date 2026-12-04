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
unit Chart4D.Borders.Tests;

/// <summary>
/// Tests for the borders the style can draw around value label boxes
/// (<c>ValueLabelBorderColor</c>, <c>ValueLabelBorderWidth</c>) and around bars and pie or
/// donut wedges (<c>MarkBorderColor</c>, <c>MarkBorderWidth</c>), against a
/// <c>TRecordingCanvas</c>.
/// </summary>

interface

uses
  System.Types,
  System.UITypes,
  DUnitX.TestFramework,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Types,
  Chart4D.Tests.RecordingCanvas,
  Chart4D.Tests.Asserts;

type
  [TestFixture]
  TChartBorderTests = class
  private
    FCanvas: IChartCanvas;
    FRecordingCanvas: TRecordingCanvas;
    FPlot: TChartPlot;

    procedure FillPlot(const Kind: TChartKind);
    procedure SetBorders(const LabelBorderWidth, MarkBorderWidth, ScaleFactor: Single);
    procedure Render;
    function BorderStrips: TArray<TCanvasCall>;
    function LargestRectOfColor(const Color: TAlphaColor): TRectF;
    function HasStrip(const Expected: TRectF): Boolean;
    function IsInsideASeriesBar(const Strip: TRectF): Boolean;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Line', 'Line')]
    [TestCase('Bar', 'Bar')]
    [TestCase('GroupedBar', 'GroupedBar')]
    [TestCase('StackedBar', 'StackedBar')]
    [TestCase('Histogram', 'Histogram')]
    [TestCase('Range', 'Range')]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure Render_ZeroBorderWidths_DrawsNoBorder(const Kind: TChartKind);

    [Test]
    procedure ValueLabels_LabelBorderWidth_DrawsAScaledBorderInsideEveryBox;

    [Test]
    procedure ValueLabels_TransparentBox_StillDrawsTheBorder;

    [Test]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure SegmentLabels_LabelBorderWidth_DrawsABorderInsideEveryBox(const Kind: TChartKind);

    [Test]
    [TestCase('Bar', 'Bar,3')]
    [TestCase('GroupedBar', 'GroupedBar,6')]
    [TestCase('Histogram', 'Histogram,5')]
    [TestCase('Range', 'Range,3')]
    procedure Render_MarkBorderWidth_DrawsFourStripsInsideEveryBar(const Kind: TChartKind;
                                                                     const BarCount: Integer);

    [Test]
    procedure Render_MarkBorderWiderThanABar_PaintsThatBarInTheBorderColor;

    [Test]
    procedure StackedBar_MarkBorderWidth_KeepsTheSeamAsWideAsTheBorder;

    [Test]
    procedure HorizontalStackedBar_MarkBorderWidth_KeepsTheSeamAsWideAsTheBorder;

    [Test]
    procedure StackedBar_SegmentsOnBothSidesOfZero_DrawsOneSeamAtZero;

    [Test]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure Render_MarkBorderWidth_StrokesTheOutlineOfEveryWedge(const Kind: TChartKind);

    [Test]
    procedure Pie_SingleFullWedge_StrokesOnlyTheCircle;

    [Test]
    procedure Donut_SingleFullWedge_StrokesBothRings;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Chart4D.Renderer,
  Chart4D.Style;

const
  LabelBorderColor = TAlphaColor($FF0A1B2C);
  MarkBorderColor = TAlphaColor($FF3C2B1A);
  ChartWidth = 640;
  ChartHeight = 450;
  PixelTolerance = 0.01;

procedure TChartBorderTests.Setup;
begin
  FRecordingCanvas := TRecordingCanvas.Create;
  FCanvas := FRecordingCanvas;
  FPlot := TChartPlot.Create;
end;

procedure TChartBorderTests.TearDown;
begin
  FPlot.Free;
  FCanvas := nil;
  FRecordingCanvas := nil;
end;

procedure TChartBorderTests.FillPlot(const Kind: TChartKind);
begin
  case Kind of
    TChartKind.Line:
      begin
        FPlot.Kind := Kind;
        FPlot.AddLineSeries('Only', [1, 2, 3], [10, 20, 30]);
        FPlot.ValueLabels := TValueLabelMode.All;
      end;
    TChartKind.Bar:
      begin
        FPlot.Kind := Kind;
        FPlot.Categories := ['A', 'B', 'C'];
        FPlot.AddSeries('Only', [10, 20, 30]);
        FPlot.ValueLabels := TValueLabelMode.All;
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
    raise ENotSupportedException.CreateFmt('No border test plot for chart kind %d', [Ord(Kind)]);
  end;
end;

procedure TChartBorderTests.SetBorders(const LabelBorderWidth, MarkBorderWidth, ScaleFactor: Single);
begin
  var Style := FPlot.Style;
  Style.ValueLabelBorderColor := LabelBorderColor;
  Style.ValueLabelBorderWidth := LabelBorderWidth;
  Style.MarkBorderColor := MarkBorderColor;
  Style.MarkBorderWidth := MarkBorderWidth;
  Style.ScaleFactor := ScaleFactor;
  FPlot.Style := Style;
end;

procedure TChartBorderTests.Render;
begin
  TChartRenderer.Render(FPlot, FCanvas, ChartWidth, ChartHeight);
end;

function TChartBorderTests.BorderStrips: TArray<TCanvasCall>;
begin
  Result := [];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const IsBorderStrip = (Call.Color = MarkBorderColor);
    if IsBorderStrip then
      Result := Result + [Call];
  end;
end;

function TChartBorderTests.LargestRectOfColor(const Color: TAlphaColor): TRectF;
begin
  Result := TRectF.Empty;
  var LargestArea: Single := -1;
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const Area = Call.Bounds.Width * Call.Bounds.Height;
    const IsLarger = (Call.Color = Color) and (Area > LargestArea);
    if IsLarger then
    begin
      Result := Call.Bounds;
      LargestArea := Area;
    end;
  end;
end;

function TChartBorderTests.HasStrip(const Expected: TRectF): Boolean;
begin
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const Bounds = Call.Bounds;
    const IsMatch = (Call.Color = LabelBorderColor) and
                    SameValue(Bounds.Left, Expected.Left, PixelTolerance) and
                    SameValue(Bounds.Top, Expected.Top, PixelTolerance) and
                    SameValue(Bounds.Right, Expected.Right, PixelTolerance) and
                    SameValue(Bounds.Bottom, Expected.Bottom, PixelTolerance);
    if IsMatch then
      Exit(True);
  end;
  Result := False;
end;

function TChartBorderTests.IsInsideASeriesBar(const Strip: TRectF): Boolean;
begin
  const FirstColor = DefaultPalette[0];
  const SecondColor = DefaultPalette[1];
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const IsSeriesFill = (Call.Color = FirstColor) or (Call.Color = SecondColor);
    const Bar = Call.Bounds;
    const Contains = (Strip.Left >= Bar.Left - PixelTolerance) and
                     (Strip.Top >= Bar.Top - PixelTolerance) and
                     (Strip.Right <= Bar.Right + PixelTolerance) and
                     (Strip.Bottom <= Bar.Bottom + PixelTolerance);
    if IsSeriesFill and Contains then
      Exit(True);
  end;
  Result := False;
end;

procedure TChartBorderTests.Render_ZeroBorderWidths_DrawsNoBorder(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(0, 0, 1);

  Render;

  Assert.AreEqual(0, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawPolygon), 'no wedge outline may be stroked');
  Assert.AreEqual(0, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, MarkBorderColor),
                  'no bar border may be drawn');
  Assert.AreEqual(0, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, LabelBorderColor),
                  'no value label border may be drawn');
end;

procedure TChartBorderTests.ValueLabels_LabelBorderWidth_DrawsAScaledBorderInsideEveryBox;
begin
  FillPlot(TChartKind.Bar);
  SetBorders(1.5, 0, 2);

  Render;

  const Thickness = 3;
  var BoxCount := 0;
  for var Call in FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillRect) do
  begin
    const IsLabelBox = (Call.Color = ChartLabelBackground);
    if not IsLabelBox then
      Continue;

    Inc(BoxCount);
    const Box = Call.Bounds;
    Assert.IsTrue(HasStrip(TRectF.Create(Box.Left, Box.Top, Box.Right, Box.Top + Thickness)), 'top edge');
    Assert.IsTrue(HasStrip(TRectF.Create(Box.Left, Box.Bottom - Thickness, Box.Right, Box.Bottom)), 'bottom edge');
    Assert.IsTrue(HasStrip(TRectF.Create(Box.Left, Box.Top + Thickness, Box.Left + Thickness,
                                         Box.Bottom - Thickness)), 'left edge');
    Assert.IsTrue(HasStrip(TRectF.Create(Box.Right - Thickness, Box.Top + Thickness, Box.Right,
                                         Box.Bottom - Thickness)), 'right edge');
  end;

  Assert.AreEqual(3, BoxCount, 'every bar must carry a value label box');
  Assert.AreEqual(4 * BoxCount, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, LabelBorderColor),
                  'every box takes exactly four border strips');
end;

procedure TChartBorderTests.SegmentLabels_LabelBorderWidth_DrawsABorderInsideEveryBox(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(1, 0, 1);

  Render;

  const BoxCount = FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, ChartLabelBackground);
  Assert.IsTrue(BoxCount > 0, 'the segments must carry label boxes for this test to mean anything');
  Assert.AreEqual(4 * BoxCount, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, LabelBorderColor),
                  'every segment label box takes exactly four border strips');
end;

procedure TChartBorderTests.ValueLabels_TransparentBox_StillDrawsTheBorder;
begin
  FillPlot(TChartKind.Bar);
  SetBorders(1, 0, 1);
  var Style := FPlot.Style;
  Style.LabelBackgroundColor := TAlphaColors.Null;
  FPlot.Style := Style;

  Render;

  Assert.AreEqual(12, FRecordingCanvas.CountOfColor(TCanvasCallKind.FillRect, LabelBorderColor),
                  'the outline of each of the three label boxes must still be drawn');
end;

procedure TChartBorderTests.Render_MarkBorderWidth_DrawsFourStripsInsideEveryBar(const Kind: TChartKind;
                                                                                  const BarCount: Integer);
begin
  FillPlot(Kind);
  SetBorders(0, 1, 1);

  Render;

  const Strips = BorderStrips;
  Assert.AreEqual(4 * BarCount, Length(Strips), 'every bar takes exactly four border strips');
  for var Strip in Strips do
  begin
    Assert.IsTrue(IsInsideASeriesBar(Strip.Bounds),
                  Format('the strip at (%.2f, %.2f) lies outside every bar', [Strip.Bounds.Left, Strip.Bounds.Top]));
  end;
  Assert.AreEqual(0, FRecordingCanvas.CountOfKind(TCanvasCallKind.DrawPolygon), 'a bar is never stroked');
end;

procedure TChartBorderTests.Render_MarkBorderWiderThanABar_PaintsThatBarInTheBorderColor;
begin
  FPlot.Kind := TChartKind.Bar;
  FPlot.Categories := ['Tall', 'Flat'];
  FPlot.AddSeries('Only', [100, 1]);
  SetBorders(0, 10, 1);

  Render;

  const Strips = BorderStrips;
  Assert.AreEqual(5, Length(Strips), 'four strips around the tall bar, one fill over the flat one');

  const FlatBar = Strips[High(Strips)].Bounds;
  Assert.IsTrue(FlatBar.Height < 20, 'the last border fill must cover the flat bar');
  Assert.IsTrue(IsInsideASeriesBar(FlatBar), 'the border fill must not reach past the flat bar');
end;

procedure TChartBorderTests.StackedBar_MarkBorderWidth_KeepsTheSeamAsWideAsTheBorder;
begin
  FPlot.Kind := TChartKind.StackedBar;
  FPlot.Categories := ['Only'];
  FPlot.AddSeries('Lower', [10]);
  FPlot.AddSeries('Upper', [10]);
  SetBorders(0, 2, 1);

  Render;

  const Lower = LargestRectOfColor(FPlot.SeriesColor(0));
  const Upper = LargestRectOfColor(FPlot.SeriesColor(1));
  Assert.AreEqual(Lower.Top, Upper.Bottom, PixelTolerance, 'the two segments must meet');

  { The seam is one strip centred on the line where the segments meet: two half strips,
    one inside each segment, would each blend with their own segment off the pixel grid. }
  const Seam = Lower.Top;
  var SeamStripCount := 0;
  var SeamThickness: Single := 0;
  var BottomThickness: Single := 0;
  var TopThickness: Single := 0;
  for var Strip in BorderStrips do
  begin
    const Bounds = Strip.Bounds;
    const IsCentredOnTheSeam = SameValue((Bounds.Top + Bounds.Bottom) / 2, Seam, PixelTolerance);
    if IsCentredOnTheSeam then
    begin
      Inc(SeamStripCount);
      SeamThickness := Bounds.Height;
    end;

    const SpansTheBar = SameValue(Bounds.Width, Lower.Width, PixelTolerance);
    const IsFootStrip = SpansTheBar and SameValue(Bounds.Bottom, Lower.Bottom, PixelTolerance);
    if IsFootStrip then
      BottomThickness := Bounds.Height;
    const IsTopStrip = SpansTheBar and SameValue(Bounds.Top, Upper.Top, PixelTolerance);
    if IsTopStrip then
      TopThickness := Bounds.Height;
  end;

  const BorderWidth: Single = 2;
  Assert.AreEqual(1, SeamStripCount, 'one strip covers the seam');
  Assert.AreEqual(BorderWidth, SeamThickness, PixelTolerance, 'the seam between the segments takes one border width');
  Assert.AreEqual(BorderWidth, BottomThickness, PixelTolerance, 'the foot of the column takes a whole border width');
  Assert.AreEqual(BorderWidth, TopThickness, PixelTolerance, 'the top of the column takes a whole border width');
end;

procedure TChartBorderTests.HorizontalStackedBar_MarkBorderWidth_KeepsTheSeamAsWideAsTheBorder;
begin
  FPlot.Kind := TChartKind.StackedBar;
  FPlot.Orientation := TChartOrientation.Horizontal;
  FPlot.Categories := ['Only'];
  FPlot.AddSeries('Left', [10]);
  FPlot.AddSeries('Right', [10]);
  SetBorders(0, 2, 1);

  Render;

  const LeftSegment = LargestRectOfColor(FPlot.SeriesColor(0));
  const RightSegment = LargestRectOfColor(FPlot.SeriesColor(1));
  Assert.AreEqual(LeftSegment.Right, RightSegment.Left, PixelTolerance, 'the two segments must meet');

  { The strips along the left and right edges run between the strips along the top and
    bottom edges, so they are two border widths shorter than the bar is tall. }
  const BorderWidth: Single = 2;
  const SideStripHeight = LeftSegment.Height - 2 * BorderWidth;
  const Seam = LeftSegment.Right;
  var SeamStripCount := 0;
  var SeamThickness: Single := 0;
  var StartThickness: Single := 0;
  var EndThickness: Single := 0;
  for var Strip in BorderStrips do
  begin
    const Bounds = Strip.Bounds;
    const IsSideStrip = SameValue(Bounds.Height, SideStripHeight, PixelTolerance);
    if not IsSideStrip then
      Continue;

    const IsCentredOnTheSeam = SameValue((Bounds.Left + Bounds.Right) / 2, Seam, PixelTolerance);
    if IsCentredOnTheSeam then
    begin
      Inc(SeamStripCount);
      SeamThickness := Bounds.Width;
    end;
    const IsStartStrip = SameValue(Bounds.Left, LeftSegment.Left, PixelTolerance);
    if IsStartStrip then
      StartThickness := Bounds.Width;
    const IsEndStrip = SameValue(Bounds.Right, RightSegment.Right, PixelTolerance);
    if IsEndStrip then
      EndThickness := Bounds.Width;
  end;

  Assert.AreEqual(1, SeamStripCount, 'one strip covers the seam');
  Assert.AreEqual(BorderWidth, SeamThickness, PixelTolerance, 'the seam between the segments takes one border width');
  Assert.AreEqual(BorderWidth, StartThickness, PixelTolerance, 'the start of the bar takes a whole border width');
  Assert.AreEqual(BorderWidth, EndThickness, PixelTolerance, 'the end of the bar takes a whole border width');
end;

procedure TChartBorderTests.StackedBar_SegmentsOnBothSidesOfZero_DrawsOneSeamAtZero;
begin
  FPlot.Kind := TChartKind.StackedBar;
  FPlot.Categories := ['Only'];
  FPlot.AddSeries('Gain', [10]);
  FPlot.AddSeries('Loss', [-10]);
  SetBorders(0, 2, 1);

  Render;

  const Gain = LargestRectOfColor(FPlot.SeriesColor(0));
  const Loss = LargestRectOfColor(FPlot.SeriesColor(1));
  Assert.AreEqual(Gain.Bottom, Loss.Top, PixelTolerance, 'the two segments must meet at zero');

  const Zero = Gain.Bottom;
  var SeamStripCount := 0;
  for var Strip in BorderStrips do
  begin
    const Bounds = Strip.Bounds;
    const IsCentredOnZero = SameValue((Bounds.Top + Bounds.Bottom) / 2, Zero, PixelTolerance);
    if IsCentredOnZero then
      Inc(SeamStripCount);
  end;

  Assert.AreEqual(1, SeamStripCount, 'one strip covers the seam at zero');
end;

procedure TChartBorderTests.Render_MarkBorderWidth_StrokesTheOutlineOfEveryWedge(const Kind: TChartKind);
begin
  FillPlot(Kind);
  SetBorders(0, 1.5, 2);

  Render;

  const Wedges = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillPolygon);
  const Outlines = FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawPolygon);
  Assert.AreEqual(3, Length(Wedges), 'three wedges must be filled');
  Assert.AreEqual(3, Length(Outlines), 'every wedge must be outlined');

  const ScaledWidth: Single = 3;
  for var Index := 0 to High(Outlines) do
  begin
    Assert.AreEqual<TAlphaColor>(MarkBorderColor, Outlines[Index].Color);
    Assert.AreEqual(ScaledWidth, Outlines[Index].StrokeWidth, PixelTolerance, 'the width must be scaled');
    Assert.AreEqual(Length(Wedges[Index].Points), Length(Outlines[Index].Points),
                    'the outline must follow the wedge');
    for var PointIndex := 0 to High(Outlines[Index].Points) do
    begin
      const Expected = Wedges[Index].Points[PointIndex];
      const Actual = Outlines[Index].Points[PointIndex];
      Assert.IsTrue(SameValue(Expected.X, Actual.X, PixelTolerance) and SameValue(Expected.Y, Actual.Y, PixelTolerance),
                    'the outline must run through the wedge''s own vertices');
    end;
  end;

  var IsWedgeFilledAfterAnOutline := False;
  var HasOutlineBefore := False;
  for var Call in FRecordingCanvas.Calls do
  begin
    const IsOutline = (Call.Kind = TCanvasCallKind.DrawPolygon);
    if IsOutline then
      HasOutlineBefore := True;
    const IsWedgeAfterAnOutline = (Call.Kind = TCanvasCallKind.FillPolygon) and HasOutlineBefore;
    if IsWedgeAfterAnOutline then
      IsWedgeFilledAfterAnOutline := True;
  end;
  Assert.IsFalse(IsWedgeFilledAfterAnOutline, 'outlines are drawn over every wedge, not under the next one');
end;

procedure TChartBorderTests.Pie_SingleFullWedge_StrokesOnlyTheCircle;
begin
  FPlot.Kind := TChartKind.Pie;
  FPlot.Categories := ['All'];
  FPlot.AddSeries('Share', [1]);
  SetBorders(0, 1, 1);

  Render;

  const Outlines = FRecordingCanvas.CallsOfKind(TCanvasCallKind.DrawPolygon);
  Assert.AreEqual(1, Length(Outlines), 'one circle');

  const Wedges = FRecordingCanvas.CallsOfKind(TCanvasCallKind.FillPolygon);
  const Center = Wedges[0].Points[0];
  for var Point in Outlines[0].Points do
  begin
    const IsCenter = SameValue(Point.X, Center.X, PixelTolerance) and SameValue(Point.Y, Center.Y, PixelTolerance);
    Assert.IsFalse(IsCenter, 'a full circle has no radial edge to stroke');
  end;
end;

procedure TChartBorderTests.Donut_SingleFullWedge_StrokesBothRings;
begin
  FPlot.Kind := TChartKind.Donut;
  FPlot.Categories := ['All'];
  FPlot.AddSeries('Share', [1]);
  SetBorders(0, 1, 1);

  Render;

  Assert.AreEqual(2, FRecordingCanvas.CountOfColor(TCanvasCallKind.DrawPolygon, MarkBorderColor),
                  'the outer and the inner ring');
end;

end.
