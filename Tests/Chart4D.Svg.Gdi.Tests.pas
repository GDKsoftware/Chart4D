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
unit Chart4D.Svg.Gdi.Tests;

/// <summary>
/// Checks the built-in SVG text metrics against the GDI+ canvas the PNG export measures
/// with, on Windows: the same text has the same width, and every chart kind laid out
/// through the SVG canvas puts its plot area and data points where the PNG path puts them.
/// Only this fixture uses the VCL adapter, and only for its GDI+ canvas; it draws on an
/// offscreen bitmap and needs no window.
/// </summary>

interface

{$IFDEF MSWINDOWS}
uses
  DUnitX.TestFramework,
  Winapi.GDIPOBJ,
  Chart4D.Types,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Tests.Asserts;

type
  [TestFixture]
  TSvgGdiComparisonTests = class
  private const
    MeasuredFont = 'Arial';
    ExportWidth = 640;
    ExportHeight = 450;
    WidthTolerance = 0.05;
    LayoutTolerance = 0.5;

  private
    FBitmap: TGPBitmap;
    FGraphics: TGPGraphics;
    FGdiCanvas: IChartCanvas;
    FSvgCanvas: IChartCanvas;

    procedure AssertSameRect(const Expected, Actual: TChartHitTarget; const Description: string);
    function InkHeight(const Canvas: IChartCanvas; const Text: string; const Style: TChartTextStyle): Single;
    function DrawnTexts(const Plot: TChartPlot; const Canvas: IChartCanvas; const Width, Height: Single): TArray<string>;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Axis', '1960,18,False')]
    [TestCase('Title', 'Life expectancy at birth,28,True')]
    [TestCase('Subtitle', 'Selected countries; years since 1960,22,False')]
    [TestCase('Source', 'Source: World Bank (WDI) - 2024,16,False')]
    [TestCase('Accents', 'Cura'#$00E7'ao Z'#$00FC'rich '#$0141#$00F3'd'#$017A' '#$00C6'r'#$00F8'sk'#$00F8'bing,18,False')]
    [TestCase('Punctuation', #$20AC' 1.234;56 '#$2013' '#$201C'quoted'#$201D' '#$2026',18,True')]
    procedure MeasureText_KnownText_MatchesGdiPlus(const Text: string; const Size: Single; const Bold: Boolean);

    [Test]
    [TestCase('Digits', '0,18,False')]
    [TestCase('Thousands', '1,250,000|18|False', '|')]
    [TestCase('Negative', '-40,18,False')]
    [TestCase('Descender', '90 years,18,False')]
    [TestCase('Percentage', '100%,16,True')]
    procedure MeasureTextInkHeight_KnownText_MatchesGdiPlus(const Text: string; const Size: Single;
                                                           const Bold: Boolean);

    [Test]
    [TestCase('LowLine', 'True,640,130')]
    [TestCase('LowLineSpacedByInk', 'True,640,95')]
    [TestCase('LowLineSpacedByInkTaller', 'True,640,145')]
    [TestCase('NarrowHorizontalBar', 'False,260,300')]
    procedure Render_SmallChart_LabelsTheSameTextsAsThePngPath(const IsLowLine: Boolean;
                                                              const Width, Height: Single);

    [Test]
    [TestCase('Line', 'Line')]
    [TestCase('Bar', 'Bar')]
    [TestCase('GroupedBar', 'GroupedBar')]
    [TestCase('StackedBar', 'StackedBar')]
    [TestCase('Dumbbell', 'Dumbbell')]
    [TestCase('Histogram', 'Histogram')]
    [TestCase('Area', 'Area')]
    [TestCase('Scatter', 'Scatter')]
    [TestCase('DotPlot', 'DotPlot')]
    [TestCase('Range', 'Range')]
    [TestCase('Arrow', 'Arrow')]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure Render_ChartKind_LaysOutWhereThePngPathDoes(const Kind: TChartKind);
  end;
{$ENDIF}

implementation

{$IFDEF MSWINDOWS}
uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Winapi.GDIPAPI,
  Chart4D.Renderer,
  Chart4D.Svg.Canvas,
  Chart4D.Svg.FontMetrics,
  Chart4D.Svg.TextMetrics,
  Chart4D.VCL,
  Chart4D.Tests.SvgSupport;

type
  /// <summary>
  /// Passes every call on to another canvas, ink measuring included, and keeps the texts
  /// drawn, so two canvases can be compared on what a render labels.
  /// </summary>
  TTextRecordingCanvas = class(TInterfacedObject, IChartCanvas, IChartTextInkMeasurer)
  private
    FInner: IChartCanvas;
    FTexts: TArray<string>;

  public
    constructor Create(const Inner: IChartCanvas);

    procedure FillBackground(const Width, Height: Single; const Color: TAlphaColor);
    procedure DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                       const StrokeWidth: Single; const Dashed: Boolean);
    procedure DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor; const StrokeWidth: Single);
    procedure FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
    procedure DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor; const StrokeWidth: Single);
    procedure FillRect(const Bounds: TRectF; const Color: TAlphaColor);
    procedure FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
    procedure DrawText(const X, Y: Single; const Text: string; const TextStyle: TChartTextStyle;
                       const AlignH: TTextAlignH; const AlignV: TTextAlignV);
    function MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    procedure DrawImage(const FilePath: string; const Bounds: TRectF);
    function MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;

    property Texts: TArray<string> read FTexts;
  end;

constructor TTextRecordingCanvas.Create(const Inner: IChartCanvas);
begin
  inherited Create;
  FInner := Inner;
end;

procedure TTextRecordingCanvas.FillBackground(const Width, Height: Single; const Color: TAlphaColor);
begin
  FInner.FillBackground(Width, Height, Color);
end;

procedure TTextRecordingCanvas.DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                                        const StrokeWidth: Single; const Dashed: Boolean);
begin
  FInner.DrawLine(X1, Y1, X2, Y2, Color, StrokeWidth, Dashed);
end;

procedure TTextRecordingCanvas.DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                            const StrokeWidth: Single);
begin
  FInner.DrawPolyline(Points, Color, StrokeWidth);
end;

procedure TTextRecordingCanvas.FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
begin
  FInner.FillPolygon(Points, Color);
end;

procedure TTextRecordingCanvas.DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                           const StrokeWidth: Single);
begin
  FInner.DrawPolygon(Points, Color, StrokeWidth);
end;

procedure TTextRecordingCanvas.FillRect(const Bounds: TRectF; const Color: TAlphaColor);
begin
  FInner.FillRect(Bounds, Color);
end;

procedure TTextRecordingCanvas.FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
begin
  FInner.FillCircle(CenterX, CenterY, Radius, Color);
end;

procedure TTextRecordingCanvas.DrawText(const X, Y: Single; const Text: string; const TextStyle: TChartTextStyle;
                                        const AlignH: TTextAlignH; const AlignV: TTextAlignV);
begin
  FTexts := FTexts + [Text];
  FInner.DrawText(X, Y, Text, TextStyle, AlignH, AlignV);
end;

function TTextRecordingCanvas.MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
begin
  Result := FInner.MeasureText(Text, TextStyle);
end;

procedure TTextRecordingCanvas.DrawImage(const FilePath: string; const Bounds: TRectF);
begin
  FInner.DrawImage(FilePath, Bounds);
end;

function TTextRecordingCanvas.MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
begin
  var InkMeasurer: IChartTextInkMeasurer;
  if not Supports(FInner, IChartTextInkMeasurer, InkMeasurer) then
    Exit(0);

  Result := InkMeasurer.MeasureTextInkHeight(Text, TextStyle);
end;

procedure TSvgGdiComparisonTests.Setup;
begin
  FBitmap := TGPBitmap.Create(ExportWidth, ExportHeight, PixelFormat32bppARGB);
  FGraphics := TGPGraphics.Create(FBitmap);
  FGdiCanvas := TGdiPlusChartCanvas.Create(FGraphics);
  FSvgCanvas := TSvgChartCanvas.Create(MeasuredFont, TSvgTableTextMeasurer.Create(TSvgArialFontMetrics.Metrics));
end;

procedure TSvgGdiComparisonTests.TearDown;
begin
  FSvgCanvas := nil;
  FGdiCanvas := nil;
  FreeAndNil(FGraphics);
  FreeAndNil(FBitmap);
end;

procedure TSvgGdiComparisonTests.MeasureText_KnownText_MatchesGdiPlus(const Text: string; const Size: Single;
                                                                       const Bold: Boolean);
begin
  const Style = TChartTextStyle.Create(MeasuredFont, Size, Bold, TAlphaColors.Black);

  const Expected = FGdiCanvas.MeasureText(Text, Style);
  const Actual = FSvgCanvas.MeasureText(Text, Style);

  Assert.AreEqual(Double(Expected.Width), Double(Actual.Width), WidthTolerance, 'width');
  Assert.AreEqual(Double(Expected.Height), Double(Actual.Height), WidthTolerance, 'height');
end;

procedure TSvgGdiComparisonTests.Render_ChartKind_LaysOutWhereThePngPathDoes(const Kind: TChartKind);
begin
  const Plot = TSvgTestPlots.SampleOfKind(Kind);
  try
    Plot.Subtitle := 'Sample data, measured on both canvases';

    var PngLayout: TChartRenderLayout;
    TChartRenderer.Render(Plot, FGdiCanvas, ExportWidth, ExportHeight, PngLayout);
    var SvgLayout: TChartRenderLayout;
    TChartRenderer.Render(Plot, FSvgCanvas, ExportWidth, ExportHeight, SvgLayout);

    Assert.AreEqual(Double(PngLayout.PlotBounds.Left), Double(SvgLayout.PlotBounds.Left), LayoutTolerance, 'plot left');
    Assert.AreEqual(Double(PngLayout.PlotBounds.Top), Double(SvgLayout.PlotBounds.Top), LayoutTolerance, 'plot top');
    Assert.AreEqual(Double(PngLayout.PlotBounds.Right), Double(SvgLayout.PlotBounds.Right), LayoutTolerance, 'plot right');
    Assert.AreEqual(Double(PngLayout.PlotBounds.Bottom), Double(SvgLayout.PlotBounds.Bottom), LayoutTolerance,
                    'plot bottom');

    Assert.AreEqual(Length(PngLayout.DataPoints), Length(SvgLayout.DataPoints), 'data point count');
    for var Index := 0 to High(PngLayout.DataPoints) do
    begin
      AssertSameRect(PngLayout.DataPoints[Index], SvgLayout.DataPoints[Index], Format('data point %d', [Index]));
    end;
  finally
    Plot.Free;
  end;
end;

procedure TSvgGdiComparisonTests.MeasureTextInkHeight_KnownText_MatchesGdiPlus(const Text: string;
                                                                               const Size: Single;
                                                                               const Bold: Boolean);
begin
  const Style = TChartTextStyle.Create(MeasuredFont, Size, Bold, TAlphaColors.Black);

  const Expected = InkHeight(FGdiCanvas, Text, Style);
  const Actual = InkHeight(FSvgCanvas, Text, Style);

  Assert.IsTrue(Expected > 0, 'GDI+ measures ink');
  Assert.AreEqual(Double(Expected), Double(Actual), WidthTolerance);
end;

procedure TSvgGdiComparisonTests.Render_SmallChart_LabelsTheSameTextsAsThePngPath(const IsLowLine: Boolean;
                                                                                 const Width, Height: Single);
begin
  var Plot: TChartPlot;
  if IsLowLine then
    Plot := TSvgTestPlots.LowLine
  else
    Plot := TSvgTestPlots.NarrowHorizontalBar;

  try
    const PngTexts = DrawnTexts(Plot, FGdiCanvas, Width, Height);
    const SvgTexts = DrawnTexts(Plot, FSvgCanvas, Width, Height);

    Assert.AreEqual(string.Join('|', PngTexts), string.Join('|', SvgTexts));
  finally
    Plot.Free;
  end;
end;

function TSvgGdiComparisonTests.InkHeight(const Canvas: IChartCanvas; const Text: string;
                                          const Style: TChartTextStyle): Single;
begin
  var InkMeasurer: IChartTextInkMeasurer;
  Assert.IsTrue(Supports(Canvas, IChartTextInkMeasurer, InkMeasurer), 'the canvas measures ink');
  Result := InkMeasurer.MeasureTextInkHeight(Text, Style);
end;

function TSvgGdiComparisonTests.DrawnTexts(const Plot: TChartPlot; const Canvas: IChartCanvas;
                                           const Width, Height: Single): TArray<string>;
begin
  const Recorder = TTextRecordingCanvas.Create(Canvas);
  const RecordingCanvas: IChartCanvas = Recorder;
  TChartRenderer.Render(Plot, RecordingCanvas, Width, Height);
  Result := Recorder.Texts;
end;

procedure TSvgGdiComparisonTests.AssertSameRect(const Expected, Actual: TChartHitTarget; const Description: string);
begin
  Assert.AreEqual(Double(Expected.Center.X), Double(Actual.Center.X), LayoutTolerance, Format('%s center x', [Description]));
  Assert.AreEqual(Double(Expected.Center.Y), Double(Actual.Center.Y), LayoutTolerance, Format('%s center y', [Description]));
  Assert.AreEqual(Double(Expected.Bounds.Left), Double(Actual.Bounds.Left), LayoutTolerance, Format('%s left', [Description]));
  Assert.AreEqual(Double(Expected.Bounds.Top), Double(Actual.Bounds.Top), LayoutTolerance, Format('%s top', [Description]));
  Assert.AreEqual(Double(Expected.Bounds.Right), Double(Actual.Bounds.Right), LayoutTolerance, Format('%s right', [Description]));
  Assert.AreEqual(Double(Expected.Bounds.Bottom), Double(Actual.Bounds.Bottom), LayoutTolerance,
                  Format('%s bottom', [Description]));
  Assert.AreEqual(Double(Expected.OuterRadius), Double(Actual.OuterRadius), LayoutTolerance, Format('%s radius', [Description]));
end;
{$ENDIF}

end.
