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
unit Chart4D.VCL;

/// <summary>
/// The VCL adapter: a GDI+ backed <c>IChartCanvas</c> implementation, the
/// <c>TChartPainter</c> that paints a plot through a back buffer onto any VCL canvas, and
/// the <c>TChart4D</c> graphic control that owns a <c>TChartPlot</c>, repaints on
/// <c>OnChanged</c>, and exports PNG snapshots.
/// </summary>

// C++Builder: inside Chart4d::Vcl the generated header would look up Vcl::
// in this namespace, so it gets an alias for each VCL namespace it names.
(*$HPPEMIT 'namespace Chart4d { namespace Vcl { namespace Controls = ::Vcl::Controls; } }'*)
(*$HPPEMIT 'namespace Chart4d { namespace Vcl { namespace Graphics = ::Vcl::Graphics; } }'*)

// C++Builder: the generated header names the libraries of the packages that
// hold this control, so a C++ project links them without project settings.
{$HPPEMIT '#ifdef USEPACKAGES'}
{$HPPEMIT '  #pragma link "Chart4D_R.bpi"'}
{$HPPEMIT '  #pragma link "Chart4D_VCL_R.bpi"'}
{$HPPEMIT '#elif defined(_WIN64) && (__clang_major__ < 15)'}
{$HPPEMIT '  #pragma link "Chart4D_R.a"'}
{$HPPEMIT '  #pragma link "Chart4D_VCL_R.a"'}
{$HPPEMIT '#else'}
{$HPPEMIT '  #pragma link "Chart4D_R.lib"'}
{$HPPEMIT '  #pragma link "Chart4D_VCL_R.lib"'}
{$HPPEMIT '#endif'}

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.GDIPAPI,
  Winapi.GDIPOBJ,
  Vcl.Controls,
  Vcl.Graphics,
  System.Classes,
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Math,
  Chart4D.Types,
  Chart4D.Consts,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Preview,
  Chart4D.View;

type
  /// <summary>
  /// An <c>IChartCanvas</c> implementation backed by GDI+ (<c>Winapi.GDIPOBJ</c>),
  /// with antialiasing and pixel-unit fonts enabled on the wrapped
  /// <c>TGPGraphics</c>.
  /// </summary>
  TGdiPlusChartCanvas = class(TInterfacedObject, IChartCanvas, IChartTextInkMeasurer)
  private const
    MaxTextLayoutExtent: Single = 10000;

  private
    FGraphics: TGPGraphics;

    function ToGpPoints(const Points: TArray<TPointF>): TArray<TGPPointF>;
    function ToGpRect(const Bounds: TRectF): TGPRectF;
    function CreateFont(const TextStyle: TChartTextStyle): TGPFont;
    function CreateMeasureFormat: TGPStringFormat;
    function MeasureTextSize(const Text: string; const Font: TGPFont;
                             const Format: TGPStringFormat): TSizeF;

  public
    /// <summary>
    /// Wraps <c>Graphics</c> and enables antialiasing (<c>SmoothingModeAntiAlias</c>)
    /// and grid-fit antialiased text rendering. <c>Graphics</c> stays owned by the
    /// caller.
    /// </summary>
    constructor Create(const Graphics: TGPGraphics);

    /// <summary>See <see cref="IChartCanvas.FillBackground"/>.</summary>
    procedure FillBackground(const Width, Height: Single; const Color: TAlphaColor);
    /// <summary>See <see cref="IChartCanvas.DrawLine"/>.</summary>
    procedure DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                       const StrokeWidth: Single; const Dashed: Boolean);
    /// <summary>See <see cref="IChartCanvas.DrawPolyline"/>.</summary>
    procedure DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor;
                           const StrokeWidth: Single);
    /// <summary>See <see cref="IChartCanvas.FillPolygon"/>.</summary>
    procedure FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
    /// <summary>See <see cref="IChartCanvas.DrawPolygon"/>.</summary>
    procedure DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor;
                          const StrokeWidth: Single);
    /// <summary>See <see cref="IChartCanvas.FillRect"/>.</summary>
    procedure FillRect(const Bounds: TRectF; const Color: TAlphaColor);
    /// <summary>See <see cref="IChartCanvas.FillCircle"/>.</summary>
    procedure FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
    /// <summary>See <see cref="IChartCanvas.DrawText"/>.</summary>
    procedure DrawText(const X, Y: Single; const Text: string;
                       const TextStyle: TChartTextStyle;
                       const AlignH: TTextAlignH; const AlignV: TTextAlignV);
    /// <summary>See <see cref="IChartCanvas.MeasureText"/>.</summary>
    function MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    /// <summary>See <see cref="IChartCanvas.DrawImage"/>.</summary>
    procedure DrawImage(const FilePath: string; const Bounds: TRectF);
    /// <summary>
    /// See <see cref="IChartTextInkMeasurer.MeasureTextInkHeight"/>. Measures the bounds
    /// of the glyph outlines GDI+ adds to a path for the text in its drawing font.
    /// </summary>
    function MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
  end;

  /// <summary>
  /// Saves a GDI+ bitmap as a PNG file. Split out of <c>TChart4D</c> so that anything
  /// holding a <c>TGPBitmap</c>, including the repository's own render-check tools, can
  /// write a chart PNG through the same encoder lookup instead of repeating it.
  /// </summary>
  TChart4DPng = class
  public
    /// <summary>
    /// Returns the CLSID of the system's PNG encoder.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when no PNG encoder is registered.</exception>
    class function EncoderClsid: TGUID; static;

    /// <summary>
    /// Writes <c>Bitmap</c> to <c>FilePath</c> as a PNG file.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when the encoder is missing or the write fails.</exception>
    class procedure Save(const Bitmap: TGPBitmap; const FilePath: string); static;
  end;

  /// <summary>
  /// Paints a <c>TChartPlot</c> onto a VCL canvas the caller owns, such as the canvas of a
  /// <c>TPaintBox</c> or of a custom control. Keeps the rendered chart in a 32-bit back
  /// buffer so a repaint only re-renders when the plot or the size changed, and draws the
  /// hover tooltip on top. The framework-neutral decisions live in the owned
  /// <c>TChartView</c>.
  /// </summary>
  TChartPainter = class
  private
    FView: TChartView;
    FBackBuffer: TBitmap;
    FPaintedBounds: TRect;

    procedure ResizeBackBuffer(const Width, Height: Integer);
    procedure DrawOverlay(const TargetCanvas: TCanvas; const Bounds: TRect);

  public
    /// <summary>
    /// Creates a painter for <c>Plot</c>. The painter does not own <c>Plot</c>, which must
    /// outlive it, and takes over <c>Plot.OnChanged</c> (see <c>TChartView.Create</c>).
    /// </summary>
    constructor Create(const Plot: TChartPlot);
    /// <summary>Destroys the painter, its view and its back buffer, but not the plot.</summary>
    destructor Destroy; override;

    /// <summary>
    /// Paints the plot at <c>Width</c> x <c>Height</c> pixels with its top-left corner at
    /// the origin of <c>TargetCanvas</c>. Same as <c>Paint</c> with bounds
    /// <c>(0, 0, Width, Height)</c>.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when <c>Width</c> or <c>Height</c> is negative.</exception>
    procedure Paint(const TargetCanvas: TCanvas; const Width, Height: Integer); overload;
    /// <summary>
    /// Paints the plot into <c>Bounds</c> on <c>TargetCanvas</c>, laid out for the size of
    /// <c>Bounds</c>: resizes the back buffer, re-renders it when the view says so, copies it
    /// to the top-left corner of <c>Bounds</c>, then draws the hover tooltip there. Remembers
    /// <c>Bounds</c>, so <c>MouseMove</c> takes <c>TargetCanvas</c> coordinates.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when <c>Bounds</c> has a negative width or height.</exception>
    procedure Paint(const TargetCanvas: TCanvas; const Bounds: TRect); overload;
    /// <summary>
    /// Renders the plot into the back buffer at <c>Width</c> x <c>Height</c> pixels now,
    /// even when the last render is still valid, and refreshes the hit map.
    /// </summary>
    procedure RenderToBackBuffer(const Width, Height: Integer);
    /// <summary>
    /// Passes a pointer move on to the view. <c>X</c> and <c>Y</c> are in the coordinates of
    /// the canvas last painted on; a position outside the last painted bounds counts as
    /// leaving the chart.
    /// </summary>
    procedure MouseMove(const X, Y: Integer);
    /// <summary>Passes the pointer leaving the painted area on to the view.</summary>
    procedure MouseLeave;

    /// <summary>
    /// The owned view: <c>ShowTooltips</c>, <c>OnDataPointHover</c>, and the
    /// <c>OnRepaintRequest</c> the caller maps to <c>Invalidate</c>.
    /// </summary>
    property View: TChartView read FView;
  end;

  /// <summary>
  /// A VCL graphic control that owns a <c>TChartPlot</c>, renders it with
  /// <c>TChartRenderer</c> on top of GDI+, repaints on every plot change, and can
  /// export the current plot to a PNG file at an arbitrary size. Also tracks the mouse
  /// to highlight the nearest data point and show an in-chart tooltip.
  /// </summary>
  TChart4D = class(TGraphicControl)
  private
    FPlot: TChartPlot;
    FPainter: TChartPainter;
    FDesignPlot: TChartPlot;
    FDesignPainter: TChartPainter;
    FOnDataPointHover: TChartHoverEvent;
    FOnAfterRender: TChartRenderEvent;
    FOnTooltipText: TChartTooltipTextEvent;

    procedure RenderForExport(const Graphics: TGPGraphics; const Width, Height: Single);
    procedure ViewDataPointHover(Sender: TObject; const Info: TChartHitInfo);
    procedure ViewRepaintRequest(Sender: TObject);
    procedure ViewAfterRender(Sender: TObject; const Canvas: IChartCanvas; const Layout: TChartRenderLayout);
    procedure ViewTooltipText(Sender: TObject; const Info: TChartHitInfo; var Text: string);
    function GetShowTooltips: Boolean;
    procedure SetShowTooltips(const Value: Boolean);
    function GetTooltipFormat: string;
    procedure SetTooltipFormat(const Value: string);
    function GetTitle: string;
    procedure SetTitle(const Value: string);
    function GetSubtitle: string;
    procedure SetSubtitle(const Value: string);
    function GetTitleAlignment: TTextAlignH;
    procedure SetTitleAlignment(const Value: TTextAlignH);
    function GetSubtitleAlignment: TTextAlignH;
    procedure SetSubtitleAlignment(const Value: TTextAlignH);
    function GetSource: string;
    procedure SetSource(const Value: string);
    function GetKind: TChartKind;
    procedure SetKind(const Value: TChartKind);
    function GetOrientation: TChartOrientation;
    procedure SetOrientation(const Value: TChartOrientation);
    function GetStackMode: TStackMode;
    procedure SetStackMode(const Value: TStackMode);
    function GetLegendPosition: TLegendPosition;
    procedure SetLegendPosition(const Value: TLegendPosition);
    function GetLegendReversed: Boolean;
    procedure SetLegendReversed(const Value: Boolean);
    function GetLegendForSingleItem: Boolean;
    procedure SetLegendForSingleItem(const Value: Boolean);
    function GetLegendLabels: TLegendLabelMode;
    procedure SetLegendLabels(const Value: TLegendLabelMode);
    function GetLegendLabelDecimals: Integer;
    procedure SetLegendLabelDecimals(const Value: Integer);
    function GetValueLabels: TValueLabelMode;
    procedure SetValueLabels(const Value: TValueLabelMode);
    function GetValueLabelOverlap: TValueLabelOverlap;
    procedure SetValueLabelOverlap(const Value: TValueLabelOverlap);
    function GetValueLabelSpacing: Integer;
    procedure SetValueLabelSpacing(const Value: Integer);
    function GetValueLabelColor: TValueLabelColor;
    procedure SetValueLabelColor(const Value: TValueLabelColor);
    function GetValueLabelDistance: Integer;
    procedure SetValueLabelDistance(const Value: Integer);
    function GetBarValueLabelPosition: TBarValueLabelPosition;
    procedure SetBarValueLabelPosition(const Value: TBarValueLabelPosition);
    function GetHighlightedSeriesIndex: Integer;
    procedure SetHighlightedSeriesIndex(const Value: Integer);
    function GetDonutCenterText: string;
    procedure SetDonutCenterText(const Value: string);
    /// <summary>
    /// The painter for the design-time sample chart, created on first use and kept for
    /// the lifetime of the control. Its plot is refilled from the developer's own plot on
    /// every call, so the preview follows what they change in the Object Inspector.
    /// </summary>
    function DesignPreviewPainter: TChartPainter;

  protected
    /// <summary>Renders the current plot into the back buffer.</summary>
    procedure RenderChartToBackBuffer;
    /// <summary>Blits the cached back buffer, re-rendering it first only when the plot
    /// or the control size has changed, then draws the hover tooltip on top.</summary>
    procedure Paint; override;
    /// <summary>Invalidates the buffered chart render when the control size changes.</summary>
    procedure Resize; override;
    /// <summary>Hit-tests the stored hit map and updates the hover state.</summary>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <summary>Clears the hover state when the pointer leaves the control.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;

  public
    /// <summary>
    /// Creates the control with an owned, empty <c>TChartPlot</c> and the default
    /// 640x450 export size. Tooltips are shown by default.
    /// </summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Destroys the control and its owned plot.</summary>
    destructor Destroy; override;

    /// <summary>
    /// Renders the current plot into a <c>TGPBitmap</c> of <c>Width</c> x
    /// <c>Height</c> pixels and saves it as a PNG file at <c>FilePath</c>. Fires
    /// <c>OnAfterRender</c>, so the file holds what the handler draws, but never draws the
    /// hover tooltip.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when the plot has no series to export.</exception>
    procedure SaveToPng(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);

    /// <summary>
    /// Renders the current plot as an SVG document of <c>Width</c> x <c>Height</c> pixels and
    /// saves it at <c>FilePath</c>, through <c>TChartSvgExport</c>: sharp at any size, with
    /// selectable text, a title and description for screen readers, and the tooltip text of
    /// every data point. Follows <c>ShowTooltips</c> and <c>TooltipFormat</c>, and fires
    /// <c>OnTooltipText</c> per data point and <c>OnAfterRender</c> once.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when the plot has no series to export.</exception>
    procedure SaveToSvg(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);

    /// <summary>The owned chart data and configuration.</summary>
    property Plot: TChartPlot read FPlot;
  published
    /// <summary>The chart kind. Mirrors <c>Plot.Kind</c>.</summary>
    property Kind: TChartKind read GetKind write SetKind default TChartKind.Line;
    /// <summary>The bold headline above the chart. Mirrors <c>Plot.Title</c>.</summary>
    property Title: string read GetTitle write SetTitle;
    /// <summary>The line under the title that says what is measured. Mirrors <c>Plot.Subtitle</c>.</summary>
    property Subtitle: string read GetSubtitle write SetSubtitle;
    /// <summary>Where the title sits between the margins. Mirrors <c>Plot.TitleAlignment</c>.</summary>
    property TitleAlignment: TTextAlignH read GetTitleAlignment write SetTitleAlignment default TTextAlignH.Left;
    /// <summary>Where the subtitle sits between the margins. Mirrors <c>Plot.SubtitleAlignment</c>.</summary>
    property SubtitleAlignment: TTextAlignH read GetSubtitleAlignment write SetSubtitleAlignment
      default TTextAlignH.Left;
    /// <summary>The source credit in the footer. Mirrors <c>Plot.Source</c>.</summary>
    property Source: string read GetSource write SetSource;
    /// <summary>The direction categories run in. Mirrors <c>Plot.Orientation</c>.</summary>
    property Orientation: TChartOrientation read GetOrientation write SetOrientation
      default TChartOrientation.Vertical;
    /// <summary>How a stacked bar chart combines its series. Mirrors <c>Plot.StackMode</c>.</summary>
    property StackMode: TStackMode read GetStackMode write SetStackMode default TStackMode.Values;
    /// <summary>Where the legend is drawn. Mirrors <c>Plot.LegendPosition</c>.</summary>
    property LegendPosition: TLegendPosition read GetLegendPosition write SetLegendPosition
      default TLegendPosition.Top;
    /// <summary>Whether the legend lists its entries in reverse. Mirrors <c>Plot.LegendReversed</c>.</summary>
    property LegendReversed: Boolean read GetLegendReversed write SetLegendReversed default False;
    /// <summary>Whether a legend with a single entry is drawn. Mirrors <c>Plot.LegendForSingleItem</c>.</summary>
    property LegendForSingleItem: Boolean read GetLegendForSingleItem write SetLegendForSingleItem default False;
    /// <summary>What each legend entry shows. Mirrors <c>Plot.LegendLabels</c>.</summary>
    property LegendLabels: TLegendLabelMode read GetLegendLabels write SetLegendLabels
      default TLegendLabelMode.Name;
    /// <summary>The decimals of the percentage in a legend entry. Mirrors <c>Plot.LegendLabelDecimals</c>.</summary>
    property LegendLabelDecimals: Integer read GetLegendLabelDecimals write SetLegendLabelDecimals
      default AutomaticDecimals;
    /// <summary>Which data points carry a value label. Mirrors <c>Plot.ValueLabels</c>.</summary>
    property ValueLabels: TValueLabelMode read GetValueLabels write SetValueLabels
      default TValueLabelMode.None;
    /// <summary>What happens to value labels that would overlap. Mirrors <c>Plot.ValueLabelOverlap</c>.</summary>
    property ValueLabelOverlap: TValueLabelOverlap read GetValueLabelOverlap write SetValueLabelOverlap
      default TValueLabelOverlap.Hide;
    /// <summary>The smallest gap between two value labels. Mirrors <c>Plot.ValueLabelSpacing</c>.</summary>
    property ValueLabelSpacing: Integer read GetValueLabelSpacing write SetValueLabelSpacing default 0;
    /// <summary>The colour of the text of a value label. Mirrors <c>Plot.ValueLabelColor</c>.</summary>
    property ValueLabelColor: TValueLabelColor read GetValueLabelColor write SetValueLabelColor
      default TValueLabelColor.Text;
    /// <summary>The gap between a value label and its point or bar end. Mirrors <c>Plot.ValueLabelDistance</c>.</summary>
    property ValueLabelDistance: Integer read GetValueLabelDistance write SetValueLabelDistance
      default DefaultValueLabelDistance;
    /// <summary>Where the value label of a bar sits. Mirrors <c>Plot.BarValueLabelPosition</c>.</summary>
    property BarValueLabelPosition: TBarValueLabelPosition read GetBarValueLabelPosition
      write SetBarValueLabelPosition default TBarValueLabelPosition.Auto;
    /// <summary>The series drawn in full colour while the rest is muted, or -1 for none. Mirrors <c>Plot.HighlightedSeriesIndex</c>.</summary>
    property HighlightedSeriesIndex: Integer read GetHighlightedSeriesIndex
      write SetHighlightedSeriesIndex default NoHighlightedSeries;
    /// <summary>The text in the hole of a donut chart. Mirrors <c>Plot.DonutCenterText</c>.</summary>
    property DonutCenterText: string read GetDonutCenterText write SetDonutCenterText;
    /// <summary>Whether hovering a data point highlights it and shows a tooltip. Default <c>True</c>.</summary>
    property ShowTooltips: Boolean read GetShowTooltips write SetShowTooltips default True;
    /// <summary>
    /// The tooltip text with <c>{Series}</c>, <c>{Category}</c>, <c>{Value}</c> and
    /// <c>{Percentage}</c>, and <c>\n</c> for a line break. Empty keeps the default text.
    /// Mirrors <c>View.TooltipFormat</c>.
    /// </summary>
    property TooltipFormat: string read GetTooltipFormat write SetTooltipFormat;

    property Align;
    property Anchors;
    property Constraints;
    property Enabled;
    property Hint;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property Visible;

    /// <summary>Fired when the hovered data point changes, including when the pointer leaves every target.</summary>
    property OnDataPointHover: TChartHoverEvent read FOnDataPointHover write FOnDataPointHover;
    /// <summary>
    /// Fired right after the chart is drawn, on screen and in <c>SaveToPng</c>, to draw your
    /// own additions on top. Draw on <c>Canvas</c>; <c>Layout</c> says where the plot area
    /// and every data point are. Do not change the plot here: that draws the chart again.
    /// </summary>
    property OnAfterRender: TChartRenderEvent read FOnAfterRender write FOnAfterRender;
    /// <summary>
    /// Fired each time the tooltip is drawn, with the hovered data point and the text it is
    /// about to show. Assign <c>Text</c> to show something else, or empty it to show no box.
    /// </summary>
    property OnTooltipText: TChartTooltipTextEvent read FOnTooltipText write FOnTooltipText;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
  end;

implementation

uses
  Chart4D.Svg;

{ TGdiPlusChartCanvas }

constructor TGdiPlusChartCanvas.Create(const Graphics: TGPGraphics);
begin
  inherited Create;
  FGraphics := Graphics;
  FGraphics.SetSmoothingMode(SmoothingModeAntiAlias);
  FGraphics.SetTextRenderingHint(TextRenderingHintAntiAliasGridFit);
end;

procedure TGdiPlusChartCanvas.FillBackground(const Width, Height: Single; const Color: TAlphaColor);
begin
  FillRect(TRectF.Create(0, 0, Width, Height), Color);
end;

procedure TGdiPlusChartCanvas.DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                                       const StrokeWidth: Single; const Dashed: Boolean);
begin
  const Pen = TGPPen.Create(TGPColor(Color), StrokeWidth);
  try
    if Dashed then
      Pen.SetDashStyle(DashStyleDash);

    FGraphics.DrawLine(Pen, X1, Y1, X2, Y2);
  finally
    Pen.Free;
  end;
end;

procedure TGdiPlusChartCanvas.DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                           const StrokeWidth: Single);
begin
  const HasEnoughPoints = (Length(Points) >= 2);
  if not HasEnoughPoints then
    Exit;

  const GpPoints = ToGpPoints(Points);
  const Pen = TGPPen.Create(TGPColor(Color), StrokeWidth);
  try
    FGraphics.DrawLines(Pen, PGPPointF(@GpPoints[0]), Length(GpPoints));
  finally
    Pen.Free;
  end;
end;

procedure TGdiPlusChartCanvas.FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
begin
  const HasEnoughPoints = (Length(Points) >= 3);
  if not HasEnoughPoints then
    Exit;

  const GpPoints = ToGpPoints(Points);
  const Brush = TGPSolidBrush.Create(TGPColor(Color));
  try
    FGraphics.FillPolygon(Brush, PGPPointF(@GpPoints[0]), Length(GpPoints));
  finally
    Brush.Free;
  end;
end;

procedure TGdiPlusChartCanvas.DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                          const StrokeWidth: Single);
begin
  const HasEnoughPoints = (Length(Points) >= 3);
  if not HasEnoughPoints then
    Exit;

  const GpPoints = ToGpPoints(Points);
  const Pen = TGPPen.Create(TGPColor(Color), StrokeWidth);
  try
    Pen.SetLineJoin(LineJoinBevel);
    FGraphics.DrawPolygon(Pen, PGPPointF(@GpPoints[0]), Length(GpPoints));
  finally
    Pen.Free;
  end;
end;

procedure TGdiPlusChartCanvas.FillRect(const Bounds: TRectF; const Color: TAlphaColor);
begin
  const Brush = TGPSolidBrush.Create(TGPColor(Color));
  try
    FGraphics.FillRectangle(Brush, ToGpRect(Bounds));
  finally
    Brush.Free;
  end;
end;

procedure TGdiPlusChartCanvas.FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
begin
  const Brush = TGPSolidBrush.Create(TGPColor(Color));
  try
    FGraphics.FillEllipse(Brush, CenterX - Radius, CenterY - Radius, Radius * 2, Radius * 2);
  finally
    Brush.Free;
  end;
end;

procedure TGdiPlusChartCanvas.DrawText(const X, Y: Single; const Text: string;
                                       const TextStyle: TChartTextStyle;
                                       const AlignH: TTextAlignH; const AlignV: TTextAlignV);
begin
  const HasText = not Text.IsEmpty;
  if not HasText then
    Exit;

  const Font = CreateFont(TextStyle);
  try
    const Format = CreateMeasureFormat;
    try
      const Size = MeasureTextSize(Text, Font, Format);
      const Origin = TChartTextAlign.ResolveOrigin(X, Y, Size, AlignH, AlignV);
      const Brush = TGPSolidBrush.Create(TGPColor(TextStyle.Color));
      try
        FGraphics.DrawString(Text, Length(Text), Font, MakePoint(Origin.X, Origin.Y), Format, Brush);
      finally
        Brush.Free;
      end;
    finally
      Format.Free;
    end;
  finally
    Font.Free;
  end;
end;

function TGdiPlusChartCanvas.MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
begin
  const Font = CreateFont(TextStyle);
  try
    const Format = CreateMeasureFormat;
    try
      Result := MeasureTextSize(Text, Font, Format);
    finally
      Format.Free;
    end;
  finally
    Font.Free;
  end;
end;

procedure TGdiPlusChartCanvas.DrawImage(const FilePath: string; const Bounds: TRectF);
begin
  const HasFilePath = not FilePath.IsEmpty;
  if not HasFilePath then
    Exit;

  const Bitmap = TGPBitmap.Create(FilePath);
  try
    const LoadSucceeded = (Bitmap.GetLastStatus = Ok);
    const HasValidSize = (Bitmap.GetWidth > 0) and (Bitmap.GetHeight > 0);
    const CanDraw = (LoadSucceeded and HasValidSize);
    if not CanDraw then
      Exit;

    const FittedBounds = TChartImageFit.Fit(Bitmap.GetWidth, Bitmap.GetHeight, Bounds);
    FGraphics.DrawImage(Bitmap, ToGpRect(FittedBounds));
  finally
    Bitmap.Free;
  end;
end;

function TGdiPlusChartCanvas.ToGpPoints(const Points: TArray<TPointF>): TArray<TGPPointF>;
begin
  SetLength(Result, Length(Points));
  for var Index := 0 to High(Points) do
  begin
    Result[Index] := MakePoint(Points[Index].X, Points[Index].Y);
  end;
end;

function TGdiPlusChartCanvas.ToGpRect(const Bounds: TRectF): TGPRectF;
begin
  Result := MakeRect(Bounds.Left, Bounds.Top, Bounds.Width, Bounds.Height);
end;

function TGdiPlusChartCanvas.MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
begin
  const Font = CreateFont(TextStyle);
  try
    const Family = TGPFontFamily.Create;
    try
      Font.GetFamily(Family);
      const FontStyle = Font.GetStyle;
      const EmSize = Font.GetSize;
      const Origin = MakePoint(0.0, 0.0);

      const Path = TGPGraphicsPath.Create;
      try
        Path.AddString(Text, Length(Text), Family, FontStyle, EmSize, Origin, nil);
        var InkBounds: TGPRectF;
        Path.GetBounds(InkBounds);
        Result := InkBounds.Height;
      finally
        Path.Free;
      end;
    finally
      Family.Free;
    end;
  finally
    Font.Free;
  end;
end;

function TGdiPlusChartCanvas.CreateFont(const TextStyle: TChartTextStyle): TGPFont;
begin
  var Style: Winapi.GDIPAPI.TFontStyle := FontStyleRegular;
  if TextStyle.Bold then
    Style := FontStyleBold;

  Result := TGPFont.Create(TextStyle.FontName, TextStyle.Size, Style, UnitPixel);
end;

function TGdiPlusChartCanvas.CreateMeasureFormat: TGPStringFormat;
begin
  Result := TGPStringFormat.Create(TGPStringFormat.GenericTypographic);
end;

function TGdiPlusChartCanvas.MeasureTextSize(const Text: string; const Font: TGPFont;
                                             const Format: TGPStringFormat): TSizeF;
begin
  var Size: TGPSizeF;
  FGraphics.MeasureString(Text, Length(Text), Font, MakeSize(MaxTextLayoutExtent, MaxTextLayoutExtent),
                          Format, Size);
  Result := TSizeF.Create(Size.Width, Size.Height);
end;

{ TChart4DPng }

class function TChart4DPng.EncoderClsid: TGUID;
begin
  var EncoderCount: UINT := 0;
  var BufferSize: UINT := 0;
  GdipGetImageEncodersSize(EncoderCount, BufferSize);

  const HasEncoders = (BufferSize > 0);
  if not HasEncoders then
    raise EChart4DException.Create(SPngEncoderNotFound);

  var Buffer: TBytes;
  SetLength(Buffer, BufferSize);
  const Encoders = PImageCodecInfo(@Buffer[0]);

  var CurrentEncoder := Encoders;
  GdipGetImageEncoders(EncoderCount, BufferSize, Encoders);
  for var Index := 0 to Integer(EncoderCount) - 1 do
  begin
    const IsPngEncoder = SameText(CurrentEncoder.MimeType, 'image/png');
    if IsPngEncoder then
      Exit(CurrentEncoder.Clsid);

    Inc(CurrentEncoder);
  end;

  raise EChart4DException.Create(SPngEncoderNotFound);
end;

class procedure TChart4DPng.Save(const Bitmap: TGPBitmap; const FilePath: string);
begin
  const SaveStatus = Bitmap.Save(FilePath, EncoderClsid);
  const SaveSucceeded = (SaveStatus = Ok);
  if not SaveSucceeded then
    raise EChart4DException.CreateFmt(SFailedToSavePng, [FilePath, Ord(SaveStatus)]);
end;

{ TChartPainter }

constructor TChartPainter.Create(const Plot: TChartPlot);
begin
  inherited Create;
  FView := TChartView.Create(Plot);
  FBackBuffer := TBitmap.Create;
  FBackBuffer.PixelFormat := pf32bit;
end;

destructor TChartPainter.Destroy;
begin
  FBackBuffer.Free;
  FView.Free;
  inherited Destroy;
end;

procedure TChartPainter.Paint(const TargetCanvas: TCanvas; const Width, Height: Integer);
begin
  Paint(TargetCanvas, TRect.Create(0, 0, Width, Height));
end;

procedure TChartPainter.Paint(const TargetCanvas: TCanvas; const Bounds: TRect);
begin
  const HasNegativeSize = (Bounds.Width < 0) or (Bounds.Height < 0);
  if HasNegativeSize then
  begin
    const BoundsWidth: Double = Bounds.Width;
    const BoundsHeight: Double = Bounds.Height;
    raise EChart4DException.CreateFmt(SPaintBoundsNegativeSize, [BoundsWidth, BoundsHeight]);
  end;

  FPaintedBounds := Bounds;
  ResizeBackBuffer(Bounds.Width, Bounds.Height);

  if FView.NeedsRender(Bounds.Width, Bounds.Height) then
    RenderToBackBuffer(Bounds.Width, Bounds.Height);

  TargetCanvas.Draw(Bounds.Left, Bounds.Top, FBackBuffer);
  DrawOverlay(TargetCanvas, Bounds);
end;

procedure TChartPainter.RenderToBackBuffer(const Width, Height: Integer);
begin
  ResizeBackBuffer(Width, Height);
  FView.Invalidate;

  const Graphics = TGPGraphics.Create(FBackBuffer.Canvas.Handle);
  try
    const ChartCanvas: IChartCanvas = TGdiPlusChartCanvas.Create(Graphics);
    FView.Render(ChartCanvas, Width, Height);
  finally
    Graphics.Free;
  end;
end;

procedure TChartPainter.MouseMove(const X, Y: Integer);
begin
  { Hit targets such as line points have a radius, so a pointer just outside the chart
    could still hit one; outside the bounds is outside the chart, whatever it is near. }
  const IsInsideChart = FPaintedBounds.Contains(TPoint.Create(X, Y));
  if not IsInsideChart then
  begin
    FView.MouseLeave;
    Exit;
  end;

  FView.MouseMove(X - FPaintedBounds.Left, Y - FPaintedBounds.Top);
end;

procedure TChartPainter.MouseLeave;
begin
  FView.MouseLeave;
end;

procedure TChartPainter.ResizeBackBuffer(const Width, Height: Integer);
begin
  const SizeChanged = (FBackBuffer.Width <> Width) or (FBackBuffer.Height <> Height);
  if not SizeChanged then
    Exit;

  FBackBuffer.SetSize(Width, Height);
  FView.Invalidate;
end;

procedure TChartPainter.DrawOverlay(const TargetCanvas: TCanvas; const Bounds: TRect);
begin
  if not FView.HasOverlay then
    Exit;

  const Graphics = TGPGraphics.Create(TargetCanvas.Handle);
  try
    { A tooltip pushed against the chart edge strokes its border across that edge; on a
      canvas shared with other content that half pixel must not land outside Bounds. }
    Graphics.SetClip(MakeRect(Bounds.Left, Bounds.Top, Bounds.Width, Bounds.Height));
    Graphics.TranslateTransform(Bounds.Left, Bounds.Top);
    const ChartCanvas: IChartCanvas = TGdiPlusChartCanvas.Create(Graphics);
    FView.DrawOverlay(ChartCanvas, Bounds.Width, Bounds.Height);
  finally
    Graphics.Free;
  end;
end;

{ TChart4D }

constructor TChart4D.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];

  FPlot := TChartPlot.Create;
  FPainter := TChartPainter.Create(FPlot);
  FPainter.View.OnDataPointHover := ViewDataPointHover;
  FPainter.View.OnRepaintRequest := ViewRepaintRequest;
  FPainter.View.OnAfterRender := ViewAfterRender;
  FPainter.View.OnTooltipText := ViewTooltipText;
  Width := DefaultExportWidth;
  Height := DefaultExportHeight;
end;

destructor TChart4D.Destroy;
begin
  FDesignPainter.Free;
  FDesignPlot.Free;
  FPainter.Free;
  FPlot.Free;
  inherited Destroy;
end;

function TChart4D.GetShowTooltips: Boolean;
begin
  Result := FPainter.View.ShowTooltips;
end;

procedure TChart4D.SetShowTooltips(const Value: Boolean);
begin
  FPainter.View.ShowTooltips := Value;
end;

function TChart4D.GetTooltipFormat: string;
begin
  Result := FPainter.View.TooltipFormat;
end;

procedure TChart4D.SetTooltipFormat(const Value: string);
begin
  FPainter.View.TooltipFormat := Value;
end;

function TChart4D.GetTitle: string;
begin
  Result := FPlot.Title;
end;

procedure TChart4D.SetTitle(const Value: string);
begin
  FPlot.Title := Value;
end;

function TChart4D.GetSubtitle: string;
begin
  Result := FPlot.Subtitle;
end;

procedure TChart4D.SetSubtitle(const Value: string);
begin
  FPlot.Subtitle := Value;
end;

function TChart4D.GetTitleAlignment: TTextAlignH;
begin
  Result := FPlot.TitleAlignment;
end;

procedure TChart4D.SetTitleAlignment(const Value: TTextAlignH);
begin
  FPlot.TitleAlignment := Value;
end;

function TChart4D.GetSubtitleAlignment: TTextAlignH;
begin
  Result := FPlot.SubtitleAlignment;
end;

procedure TChart4D.SetSubtitleAlignment(const Value: TTextAlignH);
begin
  FPlot.SubtitleAlignment := Value;
end;

function TChart4D.GetSource: string;
begin
  Result := FPlot.Source;
end;

procedure TChart4D.SetSource(const Value: string);
begin
  FPlot.Source := Value;
end;

function TChart4D.GetKind: TChartKind;
begin
  Result := FPlot.Kind;
end;

procedure TChart4D.SetKind(const Value: TChartKind);
begin
  FPlot.Kind := Value;
end;

function TChart4D.GetOrientation: TChartOrientation;
begin
  Result := FPlot.Orientation;
end;

procedure TChart4D.SetOrientation(const Value: TChartOrientation);
begin
  FPlot.Orientation := Value;
end;

function TChart4D.GetStackMode: TStackMode;
begin
  Result := FPlot.StackMode;
end;

procedure TChart4D.SetStackMode(const Value: TStackMode);
begin
  FPlot.StackMode := Value;
end;

function TChart4D.GetLegendPosition: TLegendPosition;
begin
  Result := FPlot.LegendPosition;
end;

procedure TChart4D.SetLegendPosition(const Value: TLegendPosition);
begin
  FPlot.LegendPosition := Value;
end;

function TChart4D.GetLegendReversed: Boolean;
begin
  Result := FPlot.LegendReversed;
end;

procedure TChart4D.SetLegendReversed(const Value: Boolean);
begin
  FPlot.LegendReversed := Value;
end;

function TChart4D.GetLegendForSingleItem: Boolean;
begin
  Result := FPlot.LegendForSingleItem;
end;

procedure TChart4D.SetLegendForSingleItem(const Value: Boolean);
begin
  FPlot.LegendForSingleItem := Value;
end;

function TChart4D.GetLegendLabels: TLegendLabelMode;
begin
  Result := FPlot.LegendLabels;
end;

procedure TChart4D.SetLegendLabels(const Value: TLegendLabelMode);
begin
  FPlot.LegendLabels := Value;
end;

function TChart4D.GetLegendLabelDecimals: Integer;
begin
  Result := FPlot.LegendLabelDecimals;
end;

procedure TChart4D.SetLegendLabelDecimals(const Value: Integer);
begin
  FPlot.LegendLabelDecimals := Value;
end;

function TChart4D.GetValueLabels: TValueLabelMode;
begin
  Result := FPlot.ValueLabels;
end;

procedure TChart4D.SetValueLabels(const Value: TValueLabelMode);
begin
  FPlot.ValueLabels := Value;
end;

function TChart4D.GetValueLabelOverlap: TValueLabelOverlap;
begin
  Result := FPlot.ValueLabelOverlap;
end;

procedure TChart4D.SetValueLabelOverlap(const Value: TValueLabelOverlap);
begin
  FPlot.ValueLabelOverlap := Value;
end;

function TChart4D.GetValueLabelSpacing: Integer;
begin
  Result := FPlot.ValueLabelSpacing;
end;

procedure TChart4D.SetValueLabelSpacing(const Value: Integer);
begin
  FPlot.ValueLabelSpacing := Value;
end;

function TChart4D.GetValueLabelColor: TValueLabelColor;
begin
  Result := FPlot.ValueLabelColor;
end;

procedure TChart4D.SetValueLabelColor(const Value: TValueLabelColor);
begin
  FPlot.ValueLabelColor := Value;
end;

function TChart4D.GetValueLabelDistance: Integer;
begin
  Result := FPlot.ValueLabelDistance;
end;

procedure TChart4D.SetValueLabelDistance(const Value: Integer);
begin
  FPlot.ValueLabelDistance := Value;
end;

function TChart4D.GetBarValueLabelPosition: TBarValueLabelPosition;
begin
  Result := FPlot.BarValueLabelPosition;
end;

procedure TChart4D.SetBarValueLabelPosition(const Value: TBarValueLabelPosition);
begin
  FPlot.BarValueLabelPosition := Value;
end;

function TChart4D.GetHighlightedSeriesIndex: Integer;
begin
  Result := FPlot.HighlightedSeriesIndex;
end;

procedure TChart4D.SetHighlightedSeriesIndex(const Value: Integer);
begin
  FPlot.HighlightedSeriesIndex := Value;
end;

function TChart4D.GetDonutCenterText: string;
begin
  Result := FPlot.DonutCenterText;
end;

procedure TChart4D.SetDonutCenterText(const Value: string);
begin
  FPlot.DonutCenterText := Value;
end;

function TChart4D.DesignPreviewPainter: TChartPainter;
begin
  const NeedsCreating = (FDesignPlot = nil);
  if NeedsCreating then
  begin
    FDesignPlot := TChartPlot.Create;
    FDesignPainter := TChartPainter.Create(FDesignPlot);
  end;

  TChartPreview.FillFrom(FPlot, FDesignPlot);
  Result := FDesignPainter;
end;

procedure TChart4D.SaveToPng(const FilePath: string;
                             const Width: Integer = DefaultExportWidth;
                             const Height: Integer = DefaultExportHeight);
begin
  const HasNoSeries = (FPlot.Series.Count = 0);
  if HasNoSeries then
    raise EChart4DException.Create(SNoSeriesToRender);

  const Bitmap = TGPBitmap.Create(Width, Height, PixelFormat32bppARGB);
  try
    const Graphics = TGPGraphics.Create(Bitmap);
    try
      RenderForExport(Graphics, Width, Height);
    finally
      Graphics.Free;
    end;

    TChart4DPng.Save(Bitmap, FilePath);
  finally
    Bitmap.Free;
  end;
end;

procedure TChart4D.SaveToSvg(const FilePath: string;
                             const Width: Integer = DefaultExportWidth;
                             const Height: Integer = DefaultExportHeight);
begin
  const SvgExport = TChartSvgExport.Create(FPlot);
  try
    SvgExport.ShowTooltips := ShowTooltips;
    SvgExport.TooltipFormat := TooltipFormat;
    SvgExport.OnTooltipText := ViewTooltipText;
    SvgExport.OnAfterRender := ViewAfterRender;
    SvgExport.SaveToFile(FilePath, Width, Height);
  finally
    SvgExport.Free;
  end;
end;

procedure TChart4D.Paint;
begin
  const ShowsSamplePreview = ((csDesigning in ComponentState) and (FPlot.Series.Count = 0));
  if ShowsSamplePreview then
  begin
    DesignPreviewPainter.Paint(Canvas, Width, Height);
    Exit;
  end;

  FPainter.Paint(Canvas, Width, Height);
end;

procedure TChart4D.Resize;
begin
  FPainter.View.Invalidate;
  inherited Resize;
end;

procedure TChart4D.RenderChartToBackBuffer;
begin
  FPainter.RenderToBackBuffer(Width, Height);
end;

procedure TChart4D.RenderForExport(const Graphics: TGPGraphics; const Width, Height: Single);
begin
  const ChartCanvas: IChartCanvas = TGdiPlusChartCanvas.Create(Graphics);
  FPainter.View.RenderSnapshot(ChartCanvas, Width, Height);
end;

procedure TChart4D.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  FPainter.MouseMove(X, Y);
end;

procedure TChart4D.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FPainter.MouseLeave;
end;

procedure TChart4D.ViewDataPointHover(Sender: TObject; const Info: TChartHitInfo);
begin
  if Assigned(FOnDataPointHover) then
    FOnDataPointHover(Self, Info);
end;

procedure TChart4D.ViewRepaintRequest(Sender: TObject);
begin
  Invalidate;
end;

procedure TChart4D.ViewAfterRender(Sender: TObject; const Canvas: IChartCanvas; const Layout: TChartRenderLayout);
begin
  if Assigned(FOnAfterRender) then
    FOnAfterRender(Self, Canvas, Layout);
end;

procedure TChart4D.ViewTooltipText(Sender: TObject; const Info: TChartHitInfo; var Text: string);
begin
  if Assigned(FOnTooltipText) then
    FOnTooltipText(Self, Info, Text);
end;

end.
