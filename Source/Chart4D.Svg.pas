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
unit Chart4D.Svg;

/// <summary>
/// SVG export: a chart as a standalone SVG 1.1 document that stays sharp at any size, keeps
/// its text selectable, shows the tooltip text of every data point, and carries a title
/// and description for screen readers. RTL-only, so a web application on Windows or Linux
/// can render charts without VCL or FMX.
/// </summary>

interface

uses
  System.Classes,
  System.Types,
  Chart4D.Types,
  Chart4D.Consts,
  Chart4D.Plot,
  Chart4D.View,
  Chart4D.Svg.TextMeasurer.Interfaces;

type
  /// <summary>
  /// Renders a <c>TChartPlot</c> to SVG through the shared renderer, the same layout the
  /// PNG export draws. Every data point gets an invisible hit area with a
  /// <c>&lt;title&gt;</c> holding its tooltip text, grouped per series in a
  /// <c>&lt;g class="chart4d-series" data-series="n"&gt;</c> for host CSS or script; the
  /// <c>&lt;svg&gt;</c> carries <c>role="img"</c> and <c>aria-labelledby</c> pointing at a
  /// <c>&lt;title&gt;</c> and <c>&lt;desc&gt;</c> with ids unique to the export.
  /// </summary>
  TChartSvgExport = class
  private type
    TSvgShape = record
      Name: string;
      Attributes: string;
      class function Create(const Name, Attributes: string): TSvgShape; static;
    end;

  private
    FPlot: TChartPlot;
    FDescription: string;
    FIdPrefix: string;
    FShowTooltips: Boolean;
    FTooltipFormat: string;
    FOnTooltipText: TChartTooltipTextEvent;
    FOnAfterRender: TChartRenderEvent;
    FTextMeasurer: ISvgTextMeasurer;

    procedure SetIdPrefix(const Value: string);
    function IsValidIdPrefix(const Prefix: string): Boolean;
    function ResolveIdPrefix: string;
    function ResolveTextMeasurer: ISvgTextMeasurer;
    function RenderChart(const Width, Height: Integer): string;
    function RootOpenTag(const Width, Height: Integer; const Prefix: string): string;
    function AccessibleText(const Prefix: string): string;
    function DataPointLayer(const DataPoints: TArray<TChartHitTarget>): string;
    function SeriesIndexes(const DataPoints: TArray<TChartHitTarget>): TArray<Integer>;
    function SeriesGroup(const SeriesIndex: Integer; const DataPoints: TArray<TChartHitTarget>): string;
    function DataPointElement(const Target: TChartHitTarget; const Tooltip: string): string;
    function HitShape(const Target: TChartHitTarget): TSvgShape;
    function CircleShape(const Center: TPointF; const Radius: Single): TSvgShape;
    function SectorShape(const Target: TChartHitTarget): TSvgShape;
    function CirclePath(const Center: TPointF; const Radius: Single): string;
    function PieSectorPath(const Target: TChartHitTarget): string;
    function RingSectorPath(const Target: TChartHitTarget): string;
    function PointOnCircle(const Center: TPointF; const Radius, AngleDegrees: Single): TPointF;
    function Coordinate(const Point: TPointF): string;
    function LargeArcFlag(const SweepAngle: Single): Integer;
    function TooltipText(const Info: TChartHitInfo): string;

  public
    /// <summary>
    /// Creates an export of <c>Plot</c>, which is not owned and must outlive the export.
    /// Tooltips are on and the description is generated from the plot.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when <c>Plot</c> is nil.</exception>
    constructor Create(const Plot: TChartPlot);

    /// <summary>
    /// Returns the chart as an <c>&lt;svg&gt;</c> element of <c>Width</c> x <c>Height</c>
    /// pixels with a matching <c>viewBox</c>, ready to put in an HTML page or to scale with
    /// CSS. Fires <c>OnAfterRender</c>, so the SVG holds what the handler draws.
    /// </summary>
    /// <exception cref="EChart4DException">
    /// Raised when the plot has no series, or when a size is not positive.
    /// </exception>
    function ToSvg(const Width: Integer = DefaultExportWidth;
                   const Height: Integer = DefaultExportHeight): string;
    /// <summary>
    /// Writes the chart to <c>Stream</c> as a standalone SVG file: an XML declaration and
    /// the element of <c>ToSvg</c>, encoded as UTF-8 without a byte order mark.
    /// </summary>
    procedure SaveToStream(const Stream: TStream;
                           const Width: Integer = DefaultExportWidth;
                           const Height: Integer = DefaultExportHeight);
    /// <summary>Writes the chart to <c>FilePath</c> as a standalone SVG file, as <c>SaveToStream</c> does.</summary>
    procedure SaveToFile(const FilePath: string;
                         const Width: Integer = DefaultExportWidth;
                         const Height: Integer = DefaultExportHeight);

    /// <summary>
    /// The text of the <c>&lt;desc&gt;</c> element. Empty, the default, generates one from
    /// the plot: its subtitle, kind, series, categories, value ranges and source.
    /// </summary>
    property Description: string read FDescription write FDescription;
    /// <summary>
    /// The start of the ids of the <c>&lt;title&gt;</c> and <c>&lt;desc&gt;</c> elements,
    /// which become <c>IdPrefix-title</c> and <c>IdPrefix-desc</c>. Empty, the default,
    /// takes a new random prefix for every export, so two charts on one page never share
    /// an id. Set it for output that must be the same on every export.
    /// </summary>
    /// <exception cref="EChart4DException">
    /// Raised on assignment when the value does not start with a letter or underscore, or
    /// holds anything but letters, digits, hyphens, underscores and dots.
    /// </exception>
    property IdPrefix: string read FIdPrefix write SetIdPrefix;
    /// <summary>
    /// Whether every data point gets a hit area with its tooltip text as
    /// <c>&lt;title&gt;</c>, which a browser shows on hover. Default <c>True</c>.
    /// </summary>
    property ShowTooltips: Boolean read FShowTooltips write FShowTooltips;
    /// <summary>
    /// The tooltip text with <c>{Series}</c>, <c>{Category}</c>, <c>{Value}</c> and
    /// <c>{Percentage}</c>, as <c>TChartView.TooltipFormat</c>. Empty keeps the default text.
    /// </summary>
    property TooltipFormat: string read FTooltipFormat write FTooltipFormat;
    /// <summary>
    /// Fired for every data point with its tooltip text, as on screen; what the handler
    /// leaves in <c>Text</c> becomes its <c>&lt;title&gt;</c>, and an empty text leaves the
    /// point without a hit area.
    /// </summary>
    property OnTooltipText: TChartTooltipTextEvent read FOnTooltipText write FOnTooltipText;
    /// <summary>
    /// Fired right after the chart is drawn, with the SVG canvas, to draw your own additions
    /// on top. Do not change the plot here.
    /// </summary>
    property OnAfterRender: TChartRenderEvent read FOnAfterRender write FOnAfterRender;
    /// <summary>
    /// Measures every text the layout needs. Nil, the default, measures with the built-in
    /// Arial table (<c>TSvgArialFontMetrics</c>). Assign a <c>TSvgTableTextMeasurer</c> over a
    /// table that <c>Tools\SvgMetrics</c> generated for the font your pages use, or your own
    /// <c>ISvgTextMeasurer</c> on a real font engine, and set <c>Plot.Style.FontName</c> to
    /// that font.
    /// </summary>
    property TextMeasurer: ISvgTextMeasurer read FTextMeasurer write FTextMeasurer;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Chart4D.Canvas.Interfaces,
  Chart4D.Renderer,
  Chart4D.Tooltip,
  Chart4D.Svg.Canvas,
  Chart4D.Svg.Description,
  Chart4D.Svg.FontMetrics,
  Chart4D.Svg.Markup,
  Chart4D.Svg.TextMetrics;

const
  SvgNamespace = 'http://www.w3.org/2000/svg';
  XLinkNamespace = 'http://www.w3.org/1999/xlink';
  XmlDeclaration = '<?xml version="1.0" encoding="UTF-8"?>';
  GeneratedIdPrefix = 'chart4d-%s';
  GeneratedIdLength = 8;
  ElementSeparator = #10;
  FullCircle = 360;
  HalfCircle = 180;

class function TChartSvgExport.TSvgShape.Create(const Name, Attributes: string): TSvgShape;
begin
  Result.Name := Name;
  Result.Attributes := Attributes;
end;

constructor TChartSvgExport.Create(const Plot: TChartPlot);
begin
  inherited Create;
  if not Assigned(Plot) then
    raise EChart4DException.Create(SSvgExportPlotRequired);

  FPlot := Plot;
  FShowTooltips := True;
end;

function TChartSvgExport.ToSvg(const Width: Integer = DefaultExportWidth;
                               const Height: Integer = DefaultExportHeight): string;
begin
  const HasNoSeries = (FPlot.Series.Count = 0);
  if HasNoSeries then
    raise EChart4DException.Create(SNoSeriesToRender);

  const HasPositiveSize = (Width > 0) and (Height > 0);
  if not HasPositiveSize then
    raise EChart4DException.CreateFmt(SSvgSizeMustBePositive, [Width, Height]);

  const Chart = RenderChart(Width, Height);
  const Prefix = ResolveIdPrefix;

  const Parts: TArray<string> = [RootOpenTag(Width, Height, Prefix),
                                 AccessibleText(Prefix),
                                 Chart,
                                 ElementSeparator,
                                 '</svg>'];
  Result := string.Join('', Parts);
end;

procedure TChartSvgExport.SaveToStream(const Stream: TStream;
                                       const Width: Integer = DefaultExportWidth;
                                       const Height: Integer = DefaultExportHeight);
begin
  const Document = Format('%s%s%s%s', [XmlDeclaration, ElementSeparator, ToSvg(Width, Height), ElementSeparator]);
  const Bytes = TEncoding.UTF8.GetBytes(Document);
  Stream.WriteBuffer(Bytes, Length(Bytes));
end;

procedure TChartSvgExport.SaveToFile(const FilePath: string;
                                     const Width: Integer = DefaultExportWidth;
                                     const Height: Integer = DefaultExportHeight);
begin
  const Document = TMemoryStream.Create;
  try
    SaveToStream(Document, Width, Height);
    Document.SaveToFile(FilePath);
  finally
    Document.Free;
  end;
end;

procedure TChartSvgExport.SetIdPrefix(const Value: string);
begin
  const IsAccepted = Value.IsEmpty or IsValidIdPrefix(Value);
  if not IsAccepted then
    raise EChart4DException.CreateFmt(SSvgIdPrefixInvalid, [Value]);

  FIdPrefix := Value;
end;

function TChartSvgExport.IsValidIdPrefix(const Prefix: string): Boolean;
begin
  const First = Prefix.Chars[0];
  const StartsLikeName = CharInSet(First, ['A'..'Z', 'a'..'z', '_']);
  if not StartsLikeName then
    Exit(False);

  for var Character in Prefix do
  begin
    const IsNameCharacter = CharInSet(Character, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.']);
    if not IsNameCharacter then
      Exit(False);
  end;

  Result := True;
end;

function TChartSvgExport.ResolveIdPrefix: string;
begin
  if not FIdPrefix.IsEmpty then
    Exit(FIdPrefix);

  const Guid = TGUID.NewGuid.ToString;
  const UniquePart = Guid.Substring(1, GeneratedIdLength).ToLower;
  Result := Format(GeneratedIdPrefix, [UniquePart]);
end;

function TChartSvgExport.ResolveTextMeasurer: ISvgTextMeasurer;
begin
  if Assigned(FTextMeasurer) then
    Exit(FTextMeasurer);

  Result := TSvgTableTextMeasurer.Create(TSvgArialFontMetrics.Metrics);
end;

function TChartSvgExport.RenderChart(const Width, Height: Integer): string;
begin
  const SvgCanvas = TSvgChartCanvas.Create(FPlot.Style.FontName, ResolveTextMeasurer);
  const Canvas: IChartCanvas = SvgCanvas;

  var Layout: TChartRenderLayout;
  TChartRenderer.Render(FPlot, Canvas, Width, Height, Layout);
  if Assigned(FOnAfterRender) then
    FOnAfterRender(Self, Canvas, Layout);

  const Layer = DataPointLayer(Layout.DataPoints);
  if not Layer.IsEmpty then
    SvgCanvas.AppendMarkup(TChartPart.Plot, Layer);

  Result := SvgCanvas.Markup;
end;

function TChartSvgExport.RootOpenTag(const Width, Height: Integer; const Prefix: string): string;
begin
  Result := Format('<svg xmlns="%s" xmlns:xlink="%s" version="1.1" width="%d" height="%d" viewBox="0 0 %d %d" ' +
                   'role="img" aria-labelledby="%s-title %s-desc">%s',
                   [SvgNamespace, XLinkNamespace, Width, Height, Width, Height, Prefix, Prefix, ElementSeparator]);
end;

function TChartSvgExport.AccessibleText(const Prefix: string): string;
begin
  var Description := FDescription.Trim;
  if Description.IsEmpty then
    Description := TChartSvgDescription.Describe(FPlot);

  const Title = TChartSvgDescription.Title(FPlot);
  Result := Format('<title id="%s-title">%s</title>%s<desc id="%s-desc">%s</desc>%s',
                   [Prefix, TSvgMarkup.EscapeText(Title), ElementSeparator,
                    Prefix, TSvgMarkup.EscapeText(Description), ElementSeparator]);
end;

function TChartSvgExport.DataPointLayer(const DataPoints: TArray<TChartHitTarget>): string;
begin
  const HasDataPoints = (Length(DataPoints) > 0);
  if not (FShowTooltips and HasDataPoints) then
    Exit('');

  var Groups: TArray<string> := [];
  for var SeriesIndex in SeriesIndexes(DataPoints) do
  begin
    Groups := Groups + [SeriesGroup(SeriesIndex, DataPoints)];
  end;

  { The hit areas are invisible but still painted, so a browser hit-tests them and shows
    their title on hover. They close the plot group, above the series, and set every
    presentation attribute they depend on, since they inherit what that group took over. }
  Result := Format('<g class="chart4d-data-points" fill="#000000" fill-opacity="0" stroke="none" ' +
                   'fill-rule="evenodd">%s%s</g>',
                   [ElementSeparator, string.Join('', Groups)]);
end;

function TChartSvgExport.SeriesIndexes(const DataPoints: TArray<TChartHitTarget>): TArray<Integer>;
begin
  Result := [];
  for var Target in DataPoints do
  begin
    const SeriesIndex = Target.Info.SeriesIndex;
    var IsListed := False;
    for var Listed in Result do
    begin
      IsListed := IsListed or (Listed = SeriesIndex);
    end;

    if not IsListed then
      Result := Result + [SeriesIndex];
  end;
end;

function TChartSvgExport.SeriesGroup(const SeriesIndex: Integer; const DataPoints: TArray<TChartHitTarget>): string;
begin
  var Elements: TArray<string> := [];
  var SeriesName := '';
  for var Target in DataPoints do
  begin
    const BelongsToSeries = (Target.Info.SeriesIndex = SeriesIndex);
    if not BelongsToSeries then
      Continue;

    SeriesName := Target.Info.SeriesName;
    const Tooltip = TooltipText(Target.Info);
    if not Tooltip.IsEmpty then
      Elements := Elements + [DataPointElement(Target, Tooltip)];
  end;

  var NameAttribute := '';
  if not SeriesName.IsEmpty then
    NameAttribute := Format(' data-series-name="%s"', [TSvgMarkup.EscapeAttribute(SeriesName)]);

  Result := Format('<g class="chart4d-series" data-series="%d"%s>%s%s</g>%s',
                   [SeriesIndex, NameAttribute, ElementSeparator, string.Join('', Elements), ElementSeparator]);
end;

function TChartSvgExport.DataPointElement(const Target: TChartHitTarget; const Tooltip: string): string;
begin
  const Shape = HitShape(Target);
  Result := Format('<%0:s class="chart4d-data-point" data-point="%1:d" %2:s><title>%3:s</title></%0:s>%4:s',
                   [Shape.Name, Target.Info.PointIndex, Shape.Attributes, TSvgMarkup.EscapeText(Tooltip),
                    ElementSeparator]);
end;

function TChartSvgExport.HitShape(const Target: TChartHitTarget): TSvgShape;
begin
  if Target.IsSector then
    Exit(SectorShape(Target));

  const IsCircle = (Target.Radius > 0);
  if IsCircle then
    Exit(CircleShape(Target.Center, Target.Radius));

  var Bounds := Target.Bounds;
  Bounds.NormalizeRect;
  Result := TSvgShape.Create('rect', Format('x="%s" y="%s" width="%s" height="%s"',
                                            [TSvgMarkup.Number(Bounds.Left), TSvgMarkup.Number(Bounds.Top),
                                             TSvgMarkup.Number(Bounds.Width), TSvgMarkup.Number(Bounds.Height)]));
end;

function TChartSvgExport.CircleShape(const Center: TPointF; const Radius: Single): TSvgShape;
begin
  Result := TSvgShape.Create('circle', Format('cx="%s" cy="%s" r="%s"', [TSvgMarkup.Number(Center.X),
                                                                         TSvgMarkup.Number(Center.Y),
                                                                         TSvgMarkup.Number(Radius)]));
end;

function TChartSvgExport.SectorShape(const Target: TChartHitTarget): TSvgShape;
begin
  const IsRing = (Target.InnerRadius > 0);
  const IsFullCircle = (Target.SweepAngle >= FullCircle);
  const IsWholePie = (IsFullCircle and not IsRing);
  if IsWholePie then
    Exit(CircleShape(Target.Center, Target.OuterRadius));

  var PathData: string;
  if IsFullCircle then
    PathData := Format('%s %s', [CirclePath(Target.Center, Target.OuterRadius),
                                 CirclePath(Target.Center, Target.InnerRadius)])
  else if IsRing then
    PathData := RingSectorPath(Target)
  else
    PathData := PieSectorPath(Target);

  Result := TSvgShape.Create('path', Format('d="%s"', [PathData]));
end;

function TChartSvgExport.CirclePath(const Center: TPointF; const Radius: Single): string;
begin
  const Right = TPointF.Create(Center.X + Radius, Center.Y);
  const Left = TPointF.Create(Center.X - Radius, Center.Y);
  const RadiusText = TSvgMarkup.Number(Radius);
  Result := Format('M%0:s A%1:s,%1:s 0 1 1 %2:s A%1:s,%1:s 0 1 1 %0:s Z',
                   [Coordinate(Right), RadiusText, Coordinate(Left)]);
end;

function TChartSvgExport.PieSectorPath(const Target: TChartHitTarget): string;
begin
  const EndAngle = Target.StartAngle + Target.SweepAngle;
  const ArcStart = PointOnCircle(Target.Center, Target.OuterRadius, Target.StartAngle);
  const ArcEnd = PointOnCircle(Target.Center, Target.OuterRadius, EndAngle);
  const RadiusText = TSvgMarkup.Number(Target.OuterRadius);
  Result := Format('M%0:s L%1:s A%2:s,%2:s 0 %3:d 1 %4:s Z',
                   [Coordinate(Target.Center), Coordinate(ArcStart), RadiusText,
                    LargeArcFlag(Target.SweepAngle), Coordinate(ArcEnd)]);
end;

function TChartSvgExport.RingSectorPath(const Target: TChartHitTarget): string;
begin
  const EndAngle = Target.StartAngle + Target.SweepAngle;
  const OuterStart = PointOnCircle(Target.Center, Target.OuterRadius, Target.StartAngle);
  const OuterEnd = PointOnCircle(Target.Center, Target.OuterRadius, EndAngle);
  const InnerStart = PointOnCircle(Target.Center, Target.InnerRadius, Target.StartAngle);
  const InnerEnd = PointOnCircle(Target.Center, Target.InnerRadius, EndAngle);
  const OuterText = TSvgMarkup.Number(Target.OuterRadius);
  const InnerText = TSvgMarkup.Number(Target.InnerRadius);
  const LargeArc = LargeArcFlag(Target.SweepAngle);
  Result := Format('M%0:s A%1:s,%1:s 0 %2:d 1 %3:s L%4:s A%5:s,%5:s 0 %2:d 0 %6:s Z',
                   [Coordinate(OuterStart), OuterText, LargeArc, Coordinate(OuterEnd),
                    Coordinate(InnerEnd), InnerText, Coordinate(InnerStart)]);
end;

function TChartSvgExport.PointOnCircle(const Center: TPointF; const Radius, AngleDegrees: Single): TPointF;
begin
  const Angle = DegToRad(AngleDegrees);
  Result := TPointF.Create(Center.X + Radius * Cos(Angle), Center.Y + Radius * Sin(Angle));
end;

function TChartSvgExport.Coordinate(const Point: TPointF): string;
begin
  Result := Format('%s,%s', [TSvgMarkup.Number(Point.X), TSvgMarkup.Number(Point.Y)]);
end;

function TChartSvgExport.LargeArcFlag(const SweepAngle: Single): Integer;
begin
  const IsLargeArc = (SweepAngle > HalfCircle);
  Result := IfThen(IsLargeArc, 1, 0);
end;

function TChartSvgExport.TooltipText(const Info: TChartHitInfo): string;
begin
  Result := TChartTooltip.BuildText(Info, FTooltipFormat, FPlot.YAxis, FPlot.SegmentLabelDecimals);

  if Assigned(FOnTooltipText) then
    FOnTooltipText(Self, Info, Result);
end;

end.
