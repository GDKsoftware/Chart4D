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
unit Chart4D.Types;

/// <summary>
/// Core enumerations, the annotation record, and the base exception type shared by
/// every Chart4D unit. RTL-only: no VCL or FMX dependencies.
/// </summary>

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes;

{$SCOPEDENUMS ON}
type
  /// <summary>
  /// The kind of chart a <c>TChartPlot</c> renders. <c>Scatter</c>, <c>DotPlot</c>,
  /// <c>Range</c>, <c>Arrow</c>, <c>Pie</c> and <c>Donut</c> follow <c>Area</c>: a kind is
  /// only ever appended, so the ordinal of an existing one never shifts. A <c>Scatter</c> series
  /// with a non-empty <c>Sizes</c> array (<c>TChartSeries</c>) is a bubble series; bubble
  /// charts are not a separate kind. <c>Pie</c> and <c>Donut</c> have no axes at all: they
  /// draw exactly one series as wedges of a circle, colored and labelled by category.
  /// </summary>
  TChartKind = (Line, Bar, GroupedBar, StackedBar, Dumbbell, Histogram, Area, Scatter, DotPlot, Range, Arrow, Pie, Donut);

  /// <summary>
  /// The direction in which categories run across the plot area.
  /// </summary>
  TChartOrientation = (Vertical, Horizontal);

  /// <summary>
  /// How a stacked bar chart combines its series values per category.
  /// </summary>
  TStackMode = (Values, Proportions);

  /// <summary>
  /// Where the legend is drawn relative to the plot area, or <c>None</c> to hide it.
  /// </summary>
  TLegendPosition = (None, Top, Right, Bottom, Left);

  /// <summary>
  /// What a legend entry shows: the name of its series (or, for <c>Pie</c> and
  /// <c>Donut</c>, its category), its value, its share of the total, or a combination,
  /// such as "Fossil (70)", "70 Fossil", "Fossil (35%)", "35% Fossil" or
  /// "Fossil (70, 35%)". A series entry takes the sum of the series' values. Default
  /// <c>Name</c>, listed first so a zeroed field already means the default.
  /// </summary>
  TLegendLabelMode = (Name, Value, Percentage, NameAndValue, ValueAndName, NameAndPercentage,
                      PercentageAndName, NameValueAndPercentage);

  /// <summary>
  /// The kind of annotation drawn relative to a chart's series. Most kinds draw on top
  /// of the series; <c>HorizontalRangeOverlay</c> and <c>VerticalRangeOverlay</c> draw
  /// behind the grid and every series instead, as a shaded background zone.
  /// </summary>
  TAnnotationKind = (TextLabel, Segment, Arrow, HorizontalLine, VerticalLine,
                     HorizontalRangeOverlay, VerticalRangeOverlay);

  /// <summary>
  /// Horizontal text alignment relative to an anchor point.
  /// </summary>
  TTextAlignH = (Left, Center, Right);

  /// <summary>
  /// Vertical text alignment relative to an anchor point.
  /// </summary>
  TTextAlignV = (Top, Middle, Bottom);

  /// <summary>
  /// Which data points a chart draws a built-in value label for. Default <c>None</c>.
  /// </summary>
  TValueLabelMode = (None, All, FirstAndLast, Extremes);

  /// <summary>
  /// What happens to a value label whose box would overlap one drawn before it. <c>None</c>
  /// draws every label, overlaps and all; <c>Hide</c> leaves the later label out; <c>Move</c>
  /// pushes the overlapping labels apart along the value axis just far enough, and leaves a
  /// label out only when the plot has no room left for it. Default <c>Hide</c>.
  /// </summary>
  TValueLabelOverlap = (None, Hide, Move);

  /// <summary>
  /// The colour of the text of a value label. <c>Text</c> uses the style's
  /// <c>TextColor</c>, like every other label; <c>Series</c> uses the colour of the mark the
  /// label belongs to, so a label at the end of a line reads as part of that line, darkened
  /// when it is too light to read as text. The label box stays in the style's
  /// <c>LabelBackgroundColor</c> either way. Default <c>Text</c>.
  /// </summary>
  TValueLabelColor = (Text, Series);

  /// <summary>
  /// Where the value label of a bar sits. <c>Auto</c> puts it just past the end of the bar,
  /// or just inside that end when there is no room past it; <c>Inside</c> puts it just
  /// inside the end, or past it when the bar is too short to hold it; <c>Outside</c> always
  /// puts it past the end. Default <c>Auto</c>, listed first so a zeroed field already means
  /// the default.
  /// </summary>
  TBarValueLabelPosition = (Auto, Inside, Outside);

  /// <summary>
  /// The kind of scale a value axis maps data through. Default <c>Linear</c>.
  /// </summary>
  TAxisScaleKind = (Linear, Logarithmic);

  /// <summary>
  /// The calendar granularity a continuous X axis picks breaks and labels at.
  /// <c>Auto</c> resolves to a concrete mode from the data span; <c>None</c> keeps the
  /// axis plain-numeric. Default <c>None</c>.
  /// </summary>
  TAxisDateMode = (None, Auto, Day, Month, Quarter, Year);

  /// <summary>
  /// How a discrete category axis along the bottom of a vertical chart lays out labels that
  /// will not all fit beside one another. <c>SingleRow</c> keeps every label on one row and
  /// drops the ones that do not fit; <c>Staggered</c> offers a crowded label a second row
  /// before dropping it. Default <c>SingleRow</c>.
  /// </summary>
  TCategoryLabelLayout = (SingleRow, Staggered);

  /// <summary>
  /// What a <c>Pie</c> or <c>Donut</c> segment label shows: the category and its share
  /// ("Fossil (70%)"), the share alone, the category alone, or no label at all. The share
  /// alone suits a chart whose legend already names the categories. Default
  /// <c>CategoryAndPercentage</c>, listed first so a zeroed field already means the default.
  /// </summary>
  TSegmentLabelMode = (CategoryAndPercentage, Percentage, Category, None);

  /// <summary>
  /// Where a <c>Pie</c> or <c>Donut</c> segment label is drawn: on its own segment, or
  /// outside the circle, joined to its segment by a connector line. <c>Outside</c> shrinks
  /// the circle to leave room for the labels. Default <c>Inside</c>, listed first so a
  /// zeroed field already means the default.
  /// </summary>
  TSegmentLabelPosition = (Inside, Outside);

  /// <summary>
  /// A single annotation drawn on top of a chart's series: a text label, a segment,
  /// an arrow, or a full-width horizontal/vertical reference line.
  /// </summary>
  /// <remarks>
  /// Coordinates are in data space. For category charts the category axis coordinate
  /// is the 0-based category index expressed as <c>Double</c>. A <c>FontSize</c> or
  /// <c>LineWidth</c> value of 0 means "use the style default". <c>TextLabel</c>
  /// annotations are drawn with a white background rectangle behind the text so they
  /// stay readable on top of series. <c>HorizontalRangeOverlay</c>/<c>VerticalRangeOverlay</c>
  /// reuse <c>Y</c>/<c>Y2</c> or <c>X</c>/<c>X2</c> as the low/high bound of a filled band
  /// spanning the full plot area.
  /// </remarks>
  TChartAnnotation = record
    /// <summary>The annotation kind, which determines how the other fields are used.</summary>
    Kind: TAnnotationKind;
    /// <summary>Primary X coordinate in data space.</summary>
    X: Double;
    /// <summary>Primary Y coordinate in data space.</summary>
    Y: Double;
    /// <summary>Secondary X coordinate in data space, used by <c>Segment</c> and <c>Arrow</c>.</summary>
    X2: Double;
    /// <summary>Secondary Y coordinate in data space, used by <c>Segment</c> and <c>Arrow</c>.</summary>
    Y2: Double;
    /// <summary>The label text, used by <c>TextLabel</c>.</summary>
    Text: string;
    /// <summary>The annotation color.</summary>
    Color: TAlphaColor;
    /// <summary>The label font size, or 0 to use the style default.</summary>
    FontSize: Single;
    /// <summary>The line width, or 0 to use the style default.</summary>
    LineWidth: Single;
    /// <summary>Whether the line is drawn dashed.</summary>
    Dashed: Boolean;
    /// <summary>Horizontal alignment of the label text.</summary>
    AlignH: TTextAlignH;
  end;

  /// <summary>
  /// The shape of the mark a hit target stands for, which decides how the hover overlay
  /// highlights it: <c>Bar</c> for a bar-shaped mark (a <c>Bar</c>, <c>GroupedBar</c> or
  /// <c>Range</c> bar, a <c>StackedBar</c> segment or a <c>Histogram</c> bin), <c>Wedge</c>
  /// for a <c>Pie</c> or <c>Donut</c> wedge, and <c>Point</c> for every other data point.
  /// </summary>
  TChartMarkShape = (Point, Bar, Wedge);

  /// <summary>
  /// A part of a rendered chart, which the renderer reports to a canvas that groups what it
  /// draws (<c>IChartPartCanvas</c>). <c>AxisX</c> and <c>AxisY</c> are the labels along the
  /// bottom and down the side, so the value axis is <c>AxisX</c> on a horizontal chart.
  /// <c>Plot</c> holds the series; <c>SegmentLabels</c> and <c>DonutCenter</c> lie inside it.
  /// <c>Source</c> is the footer: separator, source text and logo.
  /// </summary>
  TChartPart = (Background, Title, Subtitle, Legend, AxisX, AxisY, RangeOverlays, Grid, Baseline, Plot,
                SegmentLabels, DonutCenter, ValueLabels, Annotations, Source);

  /// <summary>
  /// Base exception raised by Chart4D for invalid input and rendering errors.
  /// </summary>
  EChart4DException = class(Exception);
{$SCOPEDENUMS OFF}

  /// <summary>
  /// The facts about a <c>TChartKind</c> that more than one part of the library has to
  /// agree on: whether it is drawn as a circle, whether its category axis is continuous,
  /// whether it reads <c>TChartSeries.EndValues</c>, and how its value axis treats zero.
  /// </summary>
  /// <remarks>
  /// Every one of these used to be an inline <c>Kind in [...]</c> set repeated at each
  /// site that needed it, which meant a new chart kind had to be remembered in each of
  /// them separately. Adding a kind now means revisiting this one type, and nothing
  /// silently keeps the default answer somewhere else.
  /// </remarks>
  TChartKindTraits = record
    /// <summary>
    /// Whether the kind draws as wedges of a circle and therefore has no axes, no
    /// gridlines and no baseline at all.
    /// </summary>
    class function IsCircular(const Kind: TChartKind): Boolean; static;

    /// <summary>
    /// Whether the kind plots against a continuous X axis built from
    /// <c>TChartSeries.XValues</c>, rather than against discrete categories.
    /// </summary>
    class function UsesContinuousX(const Kind: TChartKind): Boolean; static;

    /// <summary>
    /// Whether the kind reads <c>TChartSeries.EndValues</c> as the second end of every
    /// data point, so those values count towards the value range as well.
    /// </summary>
    class function HasEndValues(const Kind: TChartKind): Boolean; static;

    /// <summary>
    /// Whether the kind draws marks that grow from a zero baseline, which forces zero
    /// into the value range even when no data point is near it.
    /// </summary>
    class function IncludesZeroBaseline(const Kind: TChartKind): Boolean; static;

    /// <summary>
    /// Whether the kind's marks encode a position rather than a length from a baseline.
    /// Such a scale gets headroom below the data as well as above it, because its lowest
    /// mark would otherwise sit on the plot edge.
    /// </summary>
    class function MarksPositionNotBaseline(const Kind: TChartKind): Boolean; static;

    /// <summary>
    /// Whether the kind draws its data as bars. A value label moved along the value axis
    /// would cover the end of its bar and make the bar look shorter, so value labels on
    /// these kinds are never moved.
    /// </summary>
    class function DrawsBars(const Kind: TChartKind): Boolean; static;
  end;

  /// <summary>
  /// A wedge of a circle, or of a ring when <c>InnerRadius</c> is above 0: the shape of a
  /// <c>Pie</c> or <c>Donut</c> segment, in pixels and degrees.
  /// </summary>
  TChartSector = record
    /// <summary>The center of the circle.</summary>
    Center: TPointF;
    /// <summary>The inner radius; 0 for a <c>Pie</c> wedge.</summary>
    InnerRadius: Single;
    /// <summary>The outer radius.</summary>
    OuterRadius: Single;
    /// <summary>
    /// The start angle in degrees, 0&deg; at 3 o'clock, increasing clockwise (screen-angle
    /// convention).
    /// </summary>
    StartAngle: Single;
    /// <summary>The sweep angle in degrees, measured clockwise from <c>StartAngle</c>.</summary>
    SweepAngle: Single;

    /// <summary>Returns the sector with the given center, radii and angles.</summary>
    class function Create(const Center: TPointF; const InnerRadius, OuterRadius, StartAngle,
                          SweepAngle: Single): TChartSector; static;
    /// <summary>Whether the sector has a hole: its inner radius is above 0.</summary>
    function IsRing: Boolean;
    /// <summary>Whether the sector sweeps the whole circle, so it has no radial edges.</summary>
    function IsFullCircle: Boolean;
  end;

  /// <summary>
  /// The result of a hover hit-test against a chart's hit map: which data point, if
  /// any, is under the pointer, and the information needed to draw a tooltip for it.
  /// </summary>
  TChartHitInfo = record
    /// <summary>Whether the hit-test found a target under the pointer.</summary>
    HasHit: Boolean;
    /// <summary>The index of the series the hit target belongs to.</summary>
    SeriesIndex: Integer;
    /// <summary>The index of the data point within the series.</summary>
    PointIndex: Integer;
    /// <summary>The series name, or empty when the series has no name.</summary>
    SeriesName: string;
    /// <summary>The category label, or the formatted X value for <c>Line</c>/<c>Area</c>.</summary>
    CategoryLabel: string;
    /// <summary>The data value of the hit point.</summary>
    Value: Double;
    /// <summary>
    /// Whether the point is a share of a total, and <c>Percentage</c> says how much: a
    /// <c>Pie</c> or <c>Donut</c> wedge, or a <c>StackedBar</c> segment.
    /// </summary>
    HasPercentage: Boolean;
    /// <summary>
    /// The point's share of its total in percent, such as 45.5: of the whole circle for a
    /// wedge, of its own stack for a segment. 0 when <c>HasPercentage</c> is <c>False</c>.
    /// </summary>
    Percentage: Double;
    /// <summary>The pixel X coordinate of the data point's anchor.</summary>
    AnchorX: Single;
    /// <summary>The pixel Y coordinate of the data point's anchor.</summary>
    AnchorY: Single;
    /// <summary>The resolved series color.</summary>
    Color: TAlphaColor;
    /// <summary>
    /// The shape of the mark the data point is drawn as, which <c>Bounds</c> or
    /// <c>Sector</c> describes in pixels. <c>Point</c> when the hit-test found nothing.
    /// </summary>
    Shape: TChartMarkShape;
    /// <summary>The rectangle of the mark when <c>Shape</c> is <c>Bar</c>; empty otherwise.</summary>
    Bounds: TRectF;
    /// <summary>The wedge of the mark when <c>Shape</c> is <c>Wedge</c>; empty otherwise.</summary>
    Sector: TChartSector;
  end;

  /// <summary>
  /// A single hoverable region of a rendered chart: a data point drawn either as a
  /// circular target (line points, dumbbell dots), a rectangular one (bars, stack
  /// segments, histogram bins), or, when <c>IsSector</c> is <c>True</c>, an annular
  /// sector (a <c>Pie</c>/<c>Donut</c> wedge).
  /// </summary>
  TChartHitTarget = record
    /// <summary>The hit rectangle, used when <c>Radius</c> is 0 and <c>IsSector</c> is <c>False</c>.</summary>
    Bounds: TRectF;
    /// <summary>The hit center, used when <c>Radius</c> is greater than 0, or when <c>IsSector</c> is <c>True</c>.</summary>
    Center: TPointF;
    /// <summary>When greater than 0, the target is circular and <c>Bounds</c> is ignored.</summary>
    Radius: Single;
    /// <summary>The data point information reported for a hit on this target.</summary>
    Info: TChartHitInfo;
    /// <summary>
    /// When <c>True</c>, the target is an annular sector (a <c>Pie</c>/<c>Donut</c> wedge)
    /// and hit-testing uses <c>Center</c>, <c>InnerRadius</c>, <c>OuterRadius</c>,
    /// <c>StartAngle</c> and <c>SweepAngle</c> instead of <c>Bounds</c>/<c>Radius</c>.
    /// </summary>
    IsSector: Boolean;
    /// <summary>The sector's inner radius, in pixels; 0 for a <c>Pie</c> wedge.</summary>
    InnerRadius: Single;
    /// <summary>The sector's outer radius, in pixels.</summary>
    OuterRadius: Single;
    /// <summary>
    /// The sector's start angle in degrees, 0&deg; at 3 o'clock, increasing clockwise
    /// (screen-angle convention).
    /// </summary>
    StartAngle: Single;
    /// <summary>The sector's sweep angle in degrees, measured clockwise from <c>StartAngle</c>.</summary>
    SweepAngle: Single;
  end;

  /// <summary>
  /// Turns a data coordinate into the pixel a render drew it at, in the coordinate space
  /// annotations use: <c>X</c> is the 0-based category index on a category axis, or the X
  /// value on a continuous one (<c>Line</c>, <c>Area</c>, <c>Scatter</c>); <c>Y</c> is a
  /// value on the value axis, logarithmic when that axis is. On a <c>Pie</c> or
  /// <c>Donut</c>, which has no axes, <c>X</c> is the category index too and <c>Y</c> a
  /// fraction of the plot height, 0 at the bottom and 1 at the top. A horizontal chart runs
  /// its X axis down the screen, so <c>XToPixel</c> then returns a vertical pixel and
  /// <c>YToPixel</c> a horizontal one; <c>PointAt</c> always returns the screen point.
  /// </summary>
  IChartCoordinates = interface
    ['{25E719DE-7CCF-4A69-8418-581CCA06BE80}']

    /// <summary>The pixel along the X axis of <c>X</c>.</summary>
    /// <exception cref="EChart4DException">Raised when the chart has no series, so nothing was laid out.</exception>
    function XToPixel(const X: Double): Single;
    /// <summary>The pixel along the value axis of <c>Y</c>.</summary>
    /// <exception cref="EChart4DException">Raised when the chart has no series, so nothing was laid out.</exception>
    function YToPixel(const Y: Double): Single;
    /// <summary>The screen point of the data coordinate <c>(X, Y)</c>.</summary>
    /// <exception cref="EChart4DException">Raised when the chart has no series, so nothing was laid out.</exception>
    function PointAt(const X, Y: Double): TPointF;
  end;

  /// <summary>
  /// Where a render put the chart, for an application that draws its own additions on top
  /// of it: the size the chart was rendered at, the plot area inside the title, legend,
  /// axes and footer, every data point in the order it was drawn, and the coordinates to
  /// place anything else in the chart's own data space. A data point carries its anchor in
  /// <c>Info.AnchorX</c>/<c>Info.AnchorY</c>, its shape, and for a <c>Pie</c>/<c>Donut</c>
  /// the center and radii of the circle. A plot with no series has an empty plot area, no
  /// data points, and coordinates that raise when used.
  /// </summary>
  TChartRenderLayout = record
    /// <summary>The width, in pixels, the chart was rendered at.</summary>
    Width: Single;
    /// <summary>The height, in pixels, the chart was rendered at.</summary>
    Height: Single;
    /// <summary>The plot area: where the series are drawn, inside the axes.</summary>
    PlotBounds: TRectF;
    /// <summary>One hit target per data point, the same ones hover tracking uses.</summary>
    DataPoints: TArray<TChartHitTarget>;
    /// <summary>
    /// Maps a data coordinate to a pixel exactly as this render did, for anything that is
    /// not one of the data points.
    /// </summary>
    Coordinates: IChartCoordinates;
  end;

  /// <summary>
  /// Fired when the hovered data point of a chart control changes, including when the
  /// pointer leaves every target (<c>Info.HasHit = False</c>).
  /// </summary>
  TChartHoverEvent = procedure(Sender: TObject; const Info: TChartHitInfo) of object;

  /// <summary>
  /// Fired each time the hover tooltip is drawn, with the hovered data point in
  /// <c>Info</c> and the text the tooltip is about to show in <c>Text</c>: the default
  /// text, or the one <c>TooltipFormat</c> made. Assign <c>Text</c> to show something else;
  /// separate lines with <c>sLineBreak</c>. An empty <c>Text</c> leaves the highlight
  /// on the point and draws no box.
  /// </summary>
  TChartTooltipTextEvent = procedure(Sender: TObject; const Info: TChartHitInfo; var Text: string) of object;

implementation

uses
  System.Math;

class function TChartSector.Create(const Center: TPointF; const InnerRadius, OuterRadius, StartAngle,
                                   SweepAngle: Single): TChartSector;
begin
  Result.Center      := Center;
  Result.InnerRadius := InnerRadius;
  Result.OuterRadius := OuterRadius;
  Result.StartAngle  := StartAngle;
  Result.SweepAngle  := SweepAngle;
end;

function TChartSector.IsRing: Boolean;
begin
  Result := (InnerRadius > 0);
end;

function TChartSector.IsFullCircle: Boolean;
begin
  Result := SameValue(SweepAngle, 360);
end;

class function TChartKindTraits.IsCircular(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Pie, TChartKind.Donut]);
end;

class function TChartKindTraits.UsesContinuousX(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Line, TChartKind.Area, TChartKind.Scatter]);
end;

class function TChartKindTraits.HasEndValues(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Dumbbell, TChartKind.Range, TChartKind.Arrow]);
end;

class function TChartKindTraits.IncludesZeroBaseline(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Bar, TChartKind.GroupedBar, TChartKind.StackedBar, TChartKind.Histogram,
                      TChartKind.Area]);
end;

class function TChartKindTraits.MarksPositionNotBaseline(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Line, TChartKind.Dumbbell, TChartKind.Range, TChartKind.Arrow,
                      TChartKind.Scatter, TChartKind.DotPlot]);
end;

class function TChartKindTraits.DrawsBars(const Kind: TChartKind): Boolean;
begin
  Result := (Kind in [TChartKind.Bar, TChartKind.GroupedBar, TChartKind.StackedBar, TChartKind.Histogram]);
end;

end.
