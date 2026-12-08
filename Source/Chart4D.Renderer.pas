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
unit Chart4D.Renderer;

/// <summary>
/// Renders a <c>TChartPlot</c> onto an <c>IChartCanvas</c>: layout, axes, gridlines,
/// series drawing for every chart kind, annotations, and the publication footer. This
/// is the only unit a framework adapter needs to draw a chart.
/// </summary>

interface

uses
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Types;

type
  /// <summary>
  /// Renders a chart plot onto a drawing surface following the Chart4D editorial
  /// layout: title, subtitle, legend, plot area with value and category axes, series,
  /// annotations, and an optional footer.
  /// </summary>
  TChartRenderer = class
  public
    /// <summary>
    /// Renders <c>Plot</c> onto <c>Canvas</c> at the given pixel size. Does not mutate
    /// <c>Plot</c>. A plot with no series draws just the background, so an empty
    /// control still paints. Equivalent to the <c>HitMap</c> overload with the hit map
    /// discarded.
    /// </summary>
    /// <exception cref="EChart4DException">
    /// Raised when series value counts do not match the chart's categories or each
    /// other, or when a series has no values or a NaN value.
    /// </exception>
    class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                           const Width, Height: Single); overload;

    /// <summary>
    /// Renders <c>Plot</c> onto <c>Canvas</c> at the given pixel size and returns the
    /// hit map: one target per data point, used for hover/tooltip hit-testing. Does not
    /// mutate <c>Plot</c>. A plot with no series draws just the background and returns
    /// an empty hit map.
    /// </summary>
    /// <exception cref="EChart4DException">
    /// Raised when series value counts do not match the chart's categories or each
    /// other, or when a series has no values or a NaN value.
    /// </exception>
    class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                           const Width, Height: Single;
                           out HitMap: TArray<TChartHitTarget>); overload;

    /// <summary>
    /// Renders <c>Plot</c> onto <c>Canvas</c> at the given pixel size and returns where it
    /// put the chart: the plot area and every data point, so a caller can draw its own
    /// additions on top in the chart's own pixels. Does not mutate <c>Plot</c>. A plot with
    /// no series draws just the background and returns an empty plot area.
    /// </summary>
    /// <exception cref="EChart4DException">
    /// Raised when series value counts do not match the chart's categories or each
    /// other, or when a series has no values or a NaN value.
    /// </exception>
    class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                           const Width, Height: Single;
                           out Layout: TChartRenderLayout); overload;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.SysUtils,
  System.TypInfo,
  System.Types,
  System.UITypes,
  Chart4D.Axis,
  Chart4D.Borders,
  Chart4D.Consts,
  Chart4D.Series,
  Chart4D.Style;

const
  /// <summary>
  /// The radius, in pixels at the reference scale, of a circular hit target whose drawn
  /// mark does not already give it a big enough one. Named separately from
  /// <c>TLegendEngine.LegendGap</c>, which happens to share the same value at that scale
  /// but is an unrelated concept (a layout gap, not a hit-test size), so a change to one
  /// can never silently move the other.
  /// </summary>
  DefaultHitTargetRadius = 12;

  /// <summary>
  /// The room of a value label candidate that may take its first direction whatever the
  /// size of its box.
  /// </summary>
  UnlimitedLabelRoom = MaxSingle;

  /// <summary>
  /// The clear space, in pixels at the reference scale, between the two rows of a
  /// staggered category axis, so the second row reads as its own line rather than as a
  /// descender of the first.
  /// </summary>
  StaggeredCategoryLabelGapAtReferenceScale = 2;

  /// <summary>
  /// The clear space, in pixels at the reference scale, that two neighbouring axis labels
  /// keep between them: two category labels on one row, so neighbouring names never run
  /// together into one word, and two value axis labels. The same padding Highcharts keeps
  /// between its axis labels.
  /// </summary>
  AxisLabelGapAtReferenceScale = 5;

  /// <summary>
  /// The axis length and label pitch the value axis is first computed with, before the
  /// layout knows how long the axis is. A pitch of 0 asks
  /// <c>TAxisScale.FittingTargetCount</c> for no spacing, so the axis aims for its default
  /// number of breaks whatever the length.
  /// </summary>
  UnknownAxisLength = 0;
  NoLabelPitch = 0;

  /// <summary>
  /// How many rows a staggered category axis lays its labels out on. Two is the whole
  /// point of the layout: a label that fits neither row is dropped, exactly as
  /// <c>SingleRow</c> drops one that does not fit its only row.
  /// </summary>
  StaggeredCategoryLabelRowCount = 2;

  /// <summary>
  /// A legend entry with a detail after its name, "Wind (30%)", and with the detail in
  /// front, "30% Wind" (see SPEC.md 4.32).
  /// </summary>
  LegendNameThenDetail = '%s (%s)';
  LegendDetailThenName = '%s %s';

  /// <summary>
  /// The clear space, in pixels at the reference scale, between a label's text and the
  /// edge of the box behind it (see SPEC.md 4.12).
  /// </summary>
  LabelBoxPaddingAtReferenceScale = 3;

  /// <summary>
  /// How far, in pixels at the reference scale, an outside segment label sits beyond the
  /// edge of the circle, measured along the segment's mid-angle: the circle the labels lie
  /// on is this much wider than the pie (see SPEC.md 4.23).
  /// </summary>
  SegmentLabelDistanceAtReferenceScale = 30;

  /// <summary>
  /// The stroke width, in pixels at the reference scale, of the line that joins an outside
  /// segment label to its segment.
  /// </summary>
  SegmentConnectorWidthAtReferenceScale = 1.5;

  /// <summary>
  /// The sine of a mid-angle below which a segment's radial line counts as level: it never
  /// reaches another height, so its connector cannot bend towards a label that was moved.
  /// </summary>
  RadialLineLevelTolerance = 1E-3;

  /// <summary>
  /// The shortest level part, in pixels, that makes a bend in a connector worth drawing. A
  /// label that kept its natural place would bend exactly at its own anchor; this leaves
  /// that bend out, so its connector is one straight line.
  /// </summary>
  CrookMinimumLevelLength = 0.5;

  /// <summary>
  /// The contrast a connector in its segment's color must reach against the chart
  /// background; a paler segment gets a connector in the style's text color instead, since
  /// below this a thin line all but disappears, as a light grey does on white.
  /// </summary>
  MinimumConnectorContrast = 1.5;

  /// <summary>
  /// The fraction of its full radius a circle always keeps when outside segment labels
  /// claim room around it. Labels too wide for that are clamped into the chart instead, so
  /// a long category name never shrinks the circle to nothing.
  /// </summary>
  MinimumOutsideLabelRadiusFactor = 0.5;

type
  /// <summary>
  /// Array shapes the renderer needs that the RTL does not provide.
  /// </summary>
  TChartArray = class
  public
    /// <summary>Returns <c>Values</c> in reverse order.</summary>
    class function Reversed<T>(const Values: TArray<T>): TArray<T>; static;
    /// <summary>Returns the sum of <c>Values</c>, 0 for an empty array.</summary>
    class function Sum(const Values: TArray<Double>): Double; static;
  end;

  TLegendItem = record
    Name: string;
    Color: TAlphaColor;
    class function Create(const Name: string; const Color: TAlphaColor): TLegendItem; static;
  end;

  TLegendRow = record
    StartIndex: Integer;
    EndIndex: Integer;
    Height: Single;
    class function Create(const StartIndex, EndIndex: Integer; const Height: Single): TLegendRow; static;
  end;

  /// <summary>
  /// A candidate value label: the pixel point on the mark it labels, the directions its
  /// box may sit in from that point, in order of preference, as unit vectors along the
  /// axes, the raw data value it labels, used both for its formatted text and for
  /// <c>Extremes</c> selection, and the colour of that mark, which its text takes when
  /// <c>ValueLabelColor</c> is <c>Series</c>.
  /// <c>Room</c> is how far from the point the box may reach in its first direction, the
  /// length of a bar it sits inside, and <c>RoomAcross</c> how wide the box may be across
  /// that direction, the thickness of that bar; a box that does not fit either takes the
  /// next direction.
  /// </summary>
  TValueLabelCandidate = record
    MarkPoint: TPointF;
    Directions: TArray<TPointF>;
    Value: Double;
    Room: Single;
    RoomAcross: Single;
    Color: TAlphaColor;
  end;

  /// <summary>
  /// A category axis label that survived the fit walk: which category it labels, and
  /// which row of the axis it landed on. <c>Row</c> is always 0 for a
  /// <c>SingleRow</c> layout, and 0 or 1 for a <c>Staggered</c> one, counting away from
  /// the plot area.
  /// </summary>
  TCategoryLabelPlacement = record
    Index: Integer;
    Row: Integer;
    class function Create(const Index, Row: Integer): TCategoryLabelPlacement; static;
  end;

  /// <summary>
  /// The circle a <c>Pie</c> or <c>Donut</c> is drawn in, and the total its segments share
  /// out: everything a wedge or its label needs besides the wedge's own angles.
  /// </summary>
  TPieFrame = record
    Center: TPointF;
    InnerRadius: Single;
    OuterRadius: Single;
    IsDonut: Boolean;
    Total: Double;
  end;

  /// <summary>
  /// One segment of a <c>Pie</c> or <c>Donut</c> with a non-zero sweep: the category it
  /// stands for, where it starts and how far it sweeps, clockwise from 12 o'clock at -90
  /// degrees, and its value. Built once per render, so the wedges and their labels can be
  /// drawn in separate passes.
  /// </summary>
  TPieWedge = record
    CategoryIndex: Integer;
    StartAngle: Single;
    SweepAngle: Single;
    Value: Double;
    class function Create(const CategoryIndex: Integer; const StartAngle, SweepAngle: Single;
                          const Value: Double): TPieWedge; static;
    /// <summary>The angle halfway through the sweep, which a segment label is centred on.</summary>
    function MidAngle: Single;
  end;

  /// <summary>
  /// A segment label drawn outside the circle: the wedge it belongs to, its text and the
  /// height of its box, the point on the edge of the circle its connector starts from, the
  /// point the label is anchored on when nothing is in its way (on the label circle, along
  /// the mid-angle), which side of the circle it is on, and <c>LabelY</c>, the height its
  /// box is centred on. <c>LabelY</c> starts at the height of the natural point and moves
  /// only when a neighbouring label is in the way.
  /// </summary>
  TOutsideLabel = record
    Wedge: TPieWedge;
    Text: string;
    BoxHeight: Single;
    EdgePoint: TPointF;
    NaturalPoint: TPointF;
    IsOnRightHalf: Boolean;
    LabelY: Single;
  end;

  /// <summary>
  /// A label in a <c>TLabelColumn</c>, along the one axis the column runs on: the position
  /// of what it labels, which sets the order of the labels in the column, where the centre
  /// of its box wants to be, and the size of its box. <c>Rank</c> says which labels stay
  /// when not all of them fit, lowest first; <c>Key</c> is the caller's own index of the
  /// label, and settles the order of two labels with the same <c>Anchor</c>.
  /// </summary>
  TColumnLabel = record
    Key: Integer;
    Rank: Integer;
    Anchor: Single;
    Center: Single;
    Size: Single;
    class function Create(const Key, Rank: Integer; const Anchor, Center, Size: Single): TColumnLabel; static;
  end;

  /// <summary>
  /// Stacks labels into a column between two positions on one axis, in the order of their
  /// anchors, the way chart libraries spread pie labels: each label stays where it wants to
  /// be unless that would overlap a neighbour, or come closer to it than the gap, in which
  /// case the neighbours are pushed apart just far enough. When the labels together are
  /// longer than the column, the labels with the highest ranks are left out first.
  /// </summary>
  TLabelColumn = class
  private
    class function KeepWhatFits(const Labels: TArray<TColumnLabel>; const ColumnLength, Gap: Single): TArray<TColumnLabel>; static;
    class function SortedByAnchor(const Labels: TArray<TColumnLabel>): TArray<TColumnLabel>; static;
    class function PushedForward(const Labels: TArray<TColumnLabel>; const Start, Gap: Single): TArray<TColumnLabel>; static;
    class function PushedBack(const Labels: TArray<TColumnLabel>; const Finish, Gap: Single): TArray<TColumnLabel>; static;

  public
    /// <summary>
    /// Returns the labels that fit between <c>Start</c> and <c>Finish</c>, ordered by their
    /// anchors from <c>Start</c> to <c>Finish</c>, each with a <c>Center</c> at which no two
    /// boxes come closer than <c>Gap</c>.
    /// </summary>
    class function Spread(const Labels: TArray<TColumnLabel>; const Start, Finish, Gap: Single): TArray<TColumnLabel>; static;
  end;

  /// <summary>
  /// Stacks the outside labels of one side of a <c>Pie</c> or <c>Donut</c> into a
  /// <c>TLabelColumn</c> between two heights. When the labels together are taller than the
  /// column, the smallest segments' labels are left out first, so the larger segments keep
  /// theirs, the same rule the labels on the segments follow.
  /// </summary>
  TOutsideLabelColumn = class
  private
    class function RanksBySize(const Labels: TArray<TOutsideLabel>): TArray<Integer>; static;

  public
    /// <summary>
    /// Returns the labels that fit between <c>Top</c> and <c>Bottom</c>, ordered from top to
    /// bottom, each with a <c>LabelY</c> at which no two boxes overlap.
    /// </summary>
    class function Spread(const Labels: TArray<TOutsideLabel>; const Top, Bottom: Single): TArray<TOutsideLabel>; static;
  end;

  /// <summary>
  /// Draws labels that sit on top of chart ink, each on its own box in the style's
  /// <c>LabelBackgroundColor</c>: it sizes the box around the measured text, shifts it back
  /// inside the clamp bounds when it would stick out, and remembers where every box landed
  /// so a later label can be dropped rather than drawn over an earlier one. A fully
  /// transparent background draws no box, but the box still counts as taken.
  /// </summary>
  /// <remarks>
  /// The single implementation of the label-box convention (see SPEC.md 4.12), shared by
  /// value labels, <c>TextLabel</c> annotations and pie/donut segment labels. One instance
  /// covers one group of labels that compete for space; two groups drawn in separate
  /// passes each get their own instance and so never crowd each other out.
  /// </remarks>
  TChartLabelPlacer = class
  private
    FCanvas: IChartCanvas;
    FScaleFactor: Single;
    FBackgroundColor: TAlphaColor;
    FBorderColor: TAlphaColor;
    FBorderWidth: Single;
    FClampBounds: TRectF;
    FSpacing: Single;
    FDistance: Single;
    FPlacedBoxes: TArray<TRectF>;

    function BoxPadding: Single;
    function LabelBoxSize(const LabelText: string; const TextStyle: TChartTextStyle): TSizeF;
    function BackgroundBounds(const AnchorPoint: TPointF; const TextSize: TSizeF;
                              const AlignH: TTextAlignH): TRectF;
    function BesideAnchor(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                          const TextSize: TSizeF): TPointF;
    function BesideCenter(const MarkPoint, Direction: TPointF; const TextSize: TSizeF): TPointF;
    class function ShiftTowardsMark(const Shift, Direction: TPointF): Single; static;
    function ClampShift(const Box: TRectF): TPointF;
    function IntersectsPlaced(const Box: TRectF): Boolean;
    function Place(const AnchorPoint: TPointF; const LabelText: string;
                   const TextStyle: TChartTextStyle; const AlignH: TTextAlignH;
                   const SkipWhenOverlapping: Boolean): Boolean;
  public
    /// <summary>
    /// Whether <c>Box</c> overlaps <c>Other</c> or comes closer to it than <c>Spacing</c>
    /// pixels. At spacing 0 two boxes may touch.
    /// </summary>
    class function IsTooClose(const Box, Other: TRectF; const Spacing: Single): Boolean; static;

    /// <summary>
    /// Creates a placer that draws on <c>Canvas</c> at <c>Style.ScaleFactor</c>, fills
    /// label boxes with <c>Style.LabelBackgroundColor</c>, and keeps every box inside
    /// <c>ClampBounds</c>. A label counts as overlapping one already drawn when the boxes
    /// come closer than <c>Spacing</c> pixels; at the default 0 they may touch.
    /// </summary>
    constructor Create(const Canvas: IChartCanvas; const Style: TChartStyle; const ClampBounds: TRectF;
                       const Spacing: Single = 0); overload;
    /// <summary>
    /// Creates a placer like the one above that also draws a border of
    /// <c>BorderWidth</c> pixels in <c>BorderColor</c> inside every label box. A width of 0
    /// draws no border. A label beside a point keeps <c>Distance</c> pixels from it.
    /// </summary>
    constructor Create(const Canvas: IChartCanvas; const Style: TChartStyle; const ClampBounds: TRectF;
                       const BorderColor: TAlphaColor; const BorderWidth: Single;
                       const Spacing: Single = 0; const Distance: Single = 0); overload;

    /// <summary>Draws a label, clamped into bounds, whatever is already there.</summary>
    procedure Draw(const AnchorPoint: TPointF; const LabelText: string;
                   const TextStyle: TChartTextStyle; const AlignH: TTextAlignH);

    /// <summary>
    /// Draws a centred label, clamped into bounds, unless its box would overlap one this
    /// placer has already drawn, in which case the label is dropped.
    /// </summary>
    procedure DrawIfClear(const AnchorPoint: TPointF; const LabelText: string;
                          const TextStyle: TChartTextStyle);

    /// <summary>
    /// Draws a label aligned on <c>AnchorPoint</c> by <c>AlignH</c>, clamped into bounds,
    /// unless its box would overlap one this placer has already drawn. Returns whether the
    /// label was drawn, so a caller can leave out what belongs to a dropped label.
    /// </summary>
    function TryDrawIfClear(const AnchorPoint: TPointF; const LabelText: string;
                            const TextStyle: TChartTextStyle; const AlignH: TTextAlignH): Boolean;

    /// <summary>
    /// Draws a label beside <c>MarkPoint</c>, its box the placer's distance away from the
    /// point, in the first of <c>Directions</c> where clamping the box into bounds does not
    /// move it back towards the point; a shift across the direction is allowed. When every
    /// direction would move back, the one that moves back least is used. The label is
    /// dropped when its box would overlap one this placer has already drawn.
    /// </summary>
    procedure DrawBesideIfClear(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                                const LabelText: string; const TextStyle: TChartTextStyle);

    /// <summary>
    /// Draws a label beside <c>MarkPoint</c> the way <c>DrawBesideIfClear</c> does, whatever
    /// is already there.
    /// </summary>
    procedure DrawBeside(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                         const LabelText: string; const TextStyle: TChartTextStyle);

    /// <summary>
    /// The box, clamped into bounds, that <c>DrawBeside</c> would draw the label in. Draws
    /// nothing, so a caller can move the box before drawing it with <c>DrawInBox</c>.
    /// </summary>
    function BesideBox(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                       const LabelText: string; const TextStyle: TChartTextStyle): TRectF;

    /// <summary>
    /// How far from its point the far edge of a label beside the point reaches in
    /// <c>Direction</c>: the distance plus the size of its box along that direction.
    /// </summary>
    function BesideReach(const Direction: TPointF; const LabelText: string; const TextStyle: TChartTextStyle): Single;

    /// <summary>
    /// How wide a label beside its point is across <c>Direction</c>: the size of its box
    /// on the other axis.
    /// </summary>
    function BesideBreadth(const Direction: TPointF; const LabelText: string; const TextStyle: TChartTextStyle): Single;

    /// <summary>
    /// Draws a label centred in <c>Box</c>, a box <c>BesideBox</c> returned for the same
    /// text, possibly moved since, whatever is already there.
    /// </summary>
    procedure DrawInBox(const Box: TRectF; const LabelText: string; const TextStyle: TChartTextStyle);
  end;

  /// <summary>
  /// A value label for <c>TValueLabelSpreader</c>: the point on the mark it labels, and the
  /// box it would be drawn in when nothing were in its way.
  /// </summary>
  TValueLabelBox = record
    MarkPoint: TPointF;
    Box: TRectF;
  end;

  /// <summary>
  /// A value label box that <c>TValueLabelSpreader</c> kept: the index of the label in the
  /// list it was given, and where its box ends up.
  /// </summary>
  TSpreadLabelBox = record
    Index: Integer;
    Box: TRectF;
  end;

  /// <summary>
  /// Moves value label boxes that would overlap apart along the value axis, for
  /// <c>TValueLabelOverlap.Move</c>. Labels that collide, directly or through a neighbour,
  /// form a cluster that is stacked as one <c>TLabelColumn</c> between the ends of the
  /// bounds, in the order of the points they label. When a cluster does not fit, the labels
  /// latest in the given order are left out, the same labels <c>Hide</c> leaves out first.
  /// </summary>
  TValueLabelSpreader = class
  private
    FIsHorizontal: Boolean;
    FBounds: TRectF;
    FSpacing: Single;
    FLabels: TArray<TValueLabelBox>;
    FBoxes: TArray<TRectF>;
    FIsKept: TArray<Boolean>;
    FClusters: TArray<Integer>;

    procedure StartOneClusterPerLabel(const Labels: TArray<TValueLabelBox>);
    function TryFindCollision(out First, Second: Integer): Boolean;
    function KeptBoxes: TArray<TSpreadLabelBox>;
    procedure MergeClusters(const Target, Source: Integer);
    procedure SpreadCluster(const Cluster: Integer);
    function AlongValueAxis(const Point: TPointF): Single;
    function CenterAlongValueAxis(const Box: TRectF): Single;
    function SizeAlongValueAxis(const Box: TRectF): Single;
    function MovedAlongValueAxis(const Box: TRectF; const Center: Single): TRectF;

  public
    /// <summary>
    /// Creates a spreader that moves boxes horizontally when <c>IsHorizontal</c> and
    /// vertically otherwise, keeps them inside <c>Bounds</c> on that axis, and keeps at
    /// least <c>Spacing</c> pixels between two boxes.
    /// </summary>
    constructor Create(const IsHorizontal: Boolean; const Bounds: TRectF; const Spacing: Single);

    /// <summary>
    /// Returns the boxes that fit, in the order given, each moved to where it no longer
    /// overlaps another. <c>Labels</c> are in the order <c>Hide</c> would draw them, each
    /// box already inside the bounds.
    /// </summary>
    function Spread(const Labels: TArray<TValueLabelBox>): TArray<TSpreadLabelBox>;
  end;

  /// <summary>
  /// Collects the hover hit targets of a render pass: one per data point, in the shape
  /// that point was drawn in. Every drawing path adds to the same instance, so a chart
  /// built from more than one engine still produces a single hit map, and the rule for
  /// turning a data point into a <c>TChartHitInfo</c> lives in exactly one place.
  /// </summary>
  TChartHitMap = class
  private
    FTargets: TArray<TChartHitTarget>;
    FDefaultRadius: Single;
  public
    /// <summary>
    /// Creates an empty hit map whose circular targets are <c>DefaultRadius</c> pixels
    /// wide unless a call gives an explicit radius.
    /// </summary>
    constructor Create(const DefaultRadius: Single);

    /// <summary>Builds the information a hit on a data point reports.</summary>
    class function BuildInfo(const SeriesIndex, PointIndex: Integer; const SeriesName, CategoryLabel: string;
                             const Value: Double; const AnchorPoint: TPointF;
                             const Color: TAlphaColor): TChartHitInfo; static;
    /// <summary>
    /// Returns <c>Info</c> with <c>Value</c>'s share of <c>Total</c> as its percentage, for a
    /// point that is part of a whole. A zero <c>Total</c> has no shares, and leaves
    /// <c>Info</c> without one.
    /// </summary>
    class function WithPercentage(const Info: TChartHitInfo; const Value, Total: Double): TChartHitInfo; static;

    /// <summary>Adds a circular target of <c>DefaultRadius</c> at <c>Center</c>.</summary>
    procedure AddCircle(const Center: TPointF; const Info: TChartHitInfo); overload;
    /// <summary>Adds a circular target of <c>Radius</c> at <c>Center</c>.</summary>
    procedure AddCircle(const Center: TPointF; const Info: TChartHitInfo; const Radius: Single); overload;
    /// <summary>
    /// Adds the rectangular target of a bar-shaped mark covering <c>Bounds</c>, with
    /// <c>Info</c> describing the mark as a bar of those bounds.
    /// </summary>
    procedure AddRect(const Bounds: TRectF; const Info: TChartHitInfo);
    /// <summary>
    /// Adds the annular sector target of a <c>Pie</c> or <c>Donut</c> wedge, with
    /// <c>Info</c> describing the mark as that wedge.
    /// </summary>
    procedure AddSector(const Sector: TChartSector; const Info: TChartHitInfo);

    /// <summary>Every target added so far, in the order they were drawn.</summary>
    property Targets: TArray<TChartHitTarget> read FTargets;
    /// <summary>
    /// The radius of a circular target whose drawn mark does not already give it a big
    /// enough one, such as a line point or a small scatter point.
    /// </summary>
    property DefaultRadius: Single read FDefaultRadius;
  end;

  /// <summary>
  /// The plotted value-axis range and the breaks (with their labels) drawn as gridlines
  /// and axis text, as computed by <c>TValueAxisEngine</c>, and <c>DataRange</c>, the range
  /// of the values themselves before any headroom, offset or override widened it.
  /// </summary>
  TValueAxisRange = record
    Min: Double;
    Max: Double;
    Breaks: TArray<Double>;
    BreakLabels: TArray<string>;
    DataRange: TValueRange;
  end;

  /// <summary>
  /// Computes the value axis for a plot: the data range, widened by headroom, a forced
  /// zero baseline, logarithmic snapping, or the proportional 0-1 range, depending on the
  /// chart kind and the axis options, and the breaks/labels drawn from that range. Reads
  /// only the plot; it has no dependency on layout, the canvas, or pixel mapping. The
  /// length of the axis and the room a label needs, which only the layout knows, come in
  /// as plain numbers.
  /// </summary>
  TValueAxisEngine = class
  private
    FPlot: TChartPlot;

    procedure ValidateSeriesValues;
    procedure ValidateValueArray(const SeriesName: string; const Values: TArray<Double>);
    function ComputeProportionalRange: TValueAxisRange;
    function BuildPercentageLabels(const Breaks: TArray<Double>): TArray<string>;
    function BuildValueBreakLabels(const Breaks: TArray<Double>): TArray<string>;
    function ComputeRawValueRange: TValueRange;
    function ComputeSimpleValueRange: TValueRange;
    function ComputeStackedValueRange: TValueRange;
    function ComputeDumbbellValueRange: TValueRange;
    function ApplyHeadroom(const Range: TValueRange): TValueRange;
    function ComputeLogarithmicRange: TValueAxisRange;
    procedure ValidateLogAxisValues;
    procedure ValidateLogAxisOverride(const Value: Double);
    procedure ValidateLogAxisRange(const Range: TValueRange);
    procedure ValidateLogAxisValueArray(const Values: TArray<Double>);
    function ComputeLogAxisDataRange: TValueRange;
  public
    constructor Create(const Plot: TChartPlot);
    /// <summary>
    /// Computes the axis. Automatic linear breaks aim for as many breaks as fit an axis
    /// <c>AxisLength</c> pixels long with <c>LabelPitch</c> pixels between them
    /// (<c>TAxisScale.FittingTargetCount</c>); <c>NoLabelPitch</c> keeps the default
    /// count. Manual, logarithmic and proportional breaks ignore both.
    /// </summary>
    function Compute(const AxisLength, LabelPitch: Single): TValueAxisRange;
  end;

  /// <summary>
  /// Lays out and draws the chart legend: builds the item list (one per named series, or
  /// one per category for Pie/Donut), measures and wraps it into rows for the horizontal
  /// positions, and narrows the content rect it is given by whatever space the legend
  /// takes, on whichever side <c>TChartPlot.LegendPosition</c> puts it.
  /// </summary>
  TLegendEngine = class
  private
    FPlot: TChartPlot;
    FCanvas: IChartCanvas;
    FStyle: TChartStyle;

    function BuildSeriesLegendItems: TArray<TLegendItem>;
    function BuildCategoryLegendItems: TArray<TLegendItem>;
    function SeriesTotals: TArray<Double>;
    function LegendLabelText(const Name: string; const Value, Total: Double): string;
    function LegendPercentageText(const Value, Total: Double): string;
    function ReverseLegendItems(const Items: TArray<TLegendItem>): TArray<TLegendItem>;
    function ApplyTopLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
    function ApplyBottomLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
    function ApplyLeftLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
    function ApplyRightLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
    function ComputeLegendRows(const Items: TArray<TLegendItem>; const AvailableWidth: Single): TArray<TLegendRow>;
    function DrawHorizontalLegend(const Items: TArray<TLegendItem>; const Bounds: TRectF; const StartY: Single): Single;
    procedure DrawLegendRowItems(const Items: TArray<TLegendItem>; const Row: TLegendRow; const StartX, RowY: Single);
    function MeasureHorizontalLegendHeight(const Items: TArray<TLegendItem>; const AvailableWidth: Single): Single;
    function DrawVerticalLegend(const Items: TArray<TLegendItem>; const X, StartY: Single): Single;
    function MeasureVerticalLegendWidth(const Items: TArray<TLegendItem>): Single;
    procedure DrawLegendItem(const Item: TLegendItem; const X, Y, SwatchSize: Single; const TextStyle: TChartTextStyle);
    function LegendTextStyle: TChartTextStyle;
    function LegendSwatchSize: Single;
    function LegendSwatchTextGap: Single;
    function LegendItemGap: Single;
    function LegendRowSpacing: Single;
    /// <summary>
    /// The gap between the legend and the plot area, on whichever side the legend sits.
    /// Named separately from <c>TChartRenderJob.DefaultHitTargetRadius</c>, which happens
    /// to share the same literal value at the reference scale but is an unrelated concept
    /// (a hit-test size, not a layout gap) living in a different class, so a change to one
    /// can never silently move the other.
    /// </summary>
    function LegendGap: Single;
  public
    constructor Create(const Plot: TChartPlot; const Canvas: IChartCanvas; const Style: TChartStyle);
    function BuildItems: TArray<TLegendItem>;
    function ApplyLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
  end;

  /// <summary>
  /// Draws an arrow from one point to another: a shaft that stops where the head begins,
  /// and a filled triangular head. Shared by the <c>Arrow</c> chart kind and the
  /// <c>Arrow</c> annotation, which draw the same shape from different data.
  /// </summary>
  TChartArrowPainter = class
  private
    FCanvas: IChartCanvas;
    FScaleFactor: Single;

    function HeadLength: Single;
    function HeadAngle: Single;
    /// <summary>
    /// How far back from the tip the two wings meet the shaft, which is where the shaft
    /// has to stop.
    /// </summary>
    function HeadDepth: Single;
    procedure DrawShaft(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor;
                        const Width: Single; const Dashed: Boolean);
    procedure DrawHead(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor);

  public
    /// <summary>Creates an arrow painter drawing on <c>Canvas</c> at <c>ScaleFactor</c>.</summary>
    constructor Create(const Canvas: IChartCanvas; const ScaleFactor: Single);

    /// <summary>Draws a complete arrow from <c>StartPoint</c> to <c>EndPoint</c>.</summary>
    procedure Draw(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor;
                   const Width: Single; const Dashed: Boolean);
  end;

  /// <summary>
  /// How a data coordinate becomes a pixel in one render pass, as plain data: the
  /// orientation, the value-axis mapping with its logarithm, and either the continuous X
  /// mapping or the category bands. <c>TChartGeometry</c> fills it and draws with it, and
  /// <c>TChartCoordinates</c> keeps a copy for the application, so the chart and anything
  /// drawn on top of it share one rule.
  /// </summary>
  TChartCoordinateMapping = record
    IsHorizontal: Boolean;
    IsContinuousX: Boolean;
    IsLogarithmic: Boolean;
    LogBase: Double;
    ValueMapper: TLinearMapper;
    XMapper: TLinearMapper;
    CategoryStart: Single;
    CategoryBand: Single;

    /// <summary>
    /// Maps a data value to its pixel on the value axis, through the logarithm first when
    /// the value axis is logarithmic. A value at or below zero has no place on a
    /// logarithmic scale and is pinned to the bottom of the range.
    /// </summary>
    function MapValue(const Value: Double): Single;
    /// <summary>Maps an X coordinate to its pixel on a continuous X axis.</summary>
    function MapX(const Value: Double): Single;
    /// <summary>The pixel at the centre of the band of category <c>Index</c>.</summary>
    function CategoryCenter(const Index: Integer): Single;
    /// <summary>
    /// The pixel of a category-axis coordinate expressed as a <c>Double</c>: an X value
    /// on a continuous axis, or a 0-based category index on a discrete one.
    /// </summary>
    function CategoryAxisPixel(const Coordinate: Double): Single;
    /// <summary>
    /// The pixel of a 0-based category index on the category bands, fractional indices
    /// included: 0 is the middle of the first band, 0.5 the edge between the first two.
    /// </summary>
    function CategoryBandPixel(const Coordinate: Double): Single;
    /// <summary>Combines a category-axis pixel and a data value into a screen point.</summary>
    function CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;
    /// <summary>The screen point of the category-axis coordinate <c>X</c> and the value <c>Y</c>.</summary>
    function PointAt(const X, Y: Double): TPointF;
  end;

  /// <summary>
  /// The data coordinates of a finished render, handed to the application in
  /// <c>TChartRenderLayout.Coordinates</c>: a copy of the render's
  /// <c>TChartCoordinateMapping</c> behind <c>IChartCoordinates</c>, or, for a plot with no
  /// series, nothing to map onto.
  /// </summary>
  TChartCoordinates = class(TInterfacedObject, IChartCoordinates)
  private
    FMapping: TChartCoordinateMapping;
    FIsLaidOut: Boolean;

    procedure GuardLaidOut;

  public
    /// <summary>Coordinates that map exactly as <c>Mapping</c> does.</summary>
    constructor Create(const Mapping: TChartCoordinateMapping);
    /// <summary>Coordinates of a render that laid nothing out, which raise when used.</summary>
    constructor CreateNotLaidOut;

    function XToPixel(const X: Double): Single;
    function YToPixel(const Y: Double): Single;
    function PointAt(const X, Y: Double): TPointF;
  end;

  /// <summary>
  /// The pixel geometry of one render pass: where the plot area is, and how a data
  /// coordinate becomes a point inside it. Everything that has to turn values into
  /// pixels goes through this one object, so the orientation rule ("which screen axis is
  /// the value axis") is applied in a single place instead of being re-decided at every
  /// drawing site. The rule itself is <c>TChartCoordinateMapping</c>, which the
  /// application gets a copy of.
  /// </summary>
  TChartGeometry = class
  private
    FPlot: TChartPlot;
    FMapping: TChartCoordinateMapping;
    FPlotBounds: TRectF;
    FCategoryCount: Integer;

    procedure BuildValueMapper(const ValueRange: TValueRange);
    procedure BuildCategoryMapper;
    procedure BuildXMapper(const XRange: TValueRange);

  public
    /// <summary>
    /// Creates the geometry for <c>Plot</c>. Nothing can be mapped until <c>Build</c> has
    /// been given the laid-out plot bounds.
    /// </summary>
    constructor Create(const Plot: TChartPlot; const CategoryCount: Integer);

    /// <summary>
    /// Fixes the geometry to the laid-out <c>PlotBounds</c> and the plotted ranges of the
    /// value axis and, for a continuous-X kind, the X axis.
    /// </summary>
    procedure Build(const PlotBounds: TRectF; const ValueRange, XRange: TValueRange);

    /// <summary>The value-axis pixel of <c>Value</c>; see <c>TChartCoordinateMapping.MapValue</c>.</summary>
    function MapValue(const Value: Double): Single;
    /// <summary>Maps an X coordinate to its pixel on a continuous X axis.</summary>
    function MapX(const Value: Double): Single;

    /// <summary>The pixel at the centre of the band of category <c>Index</c>.</summary>
    function CategoryCenter(const Index: Integer): Single;
    /// <summary>
    /// The pixel of a category-axis coordinate expressed as a <c>Double</c>: an X value
    /// on a continuous axis, or a 0-based category index on a discrete one.
    /// </summary>
    function CategoryAxisPixel(const Coordinate: Double): Single;

    /// <summary>Combines a category-axis pixel and a data value into a screen point.</summary>
    function CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;
    /// <summary>Combines an X coordinate and a value into a screen point.</summary>
    function XYPoint(const X, Y: Double): TPointF;
    /// <summary>Moves a point by <c>Amount</c> along whichever screen axis is the value axis.</summary>
    function OffsetAlongValueAxis(const Point: TPointF; const Amount: Single): TPointF;

    /// <summary>The rectangle of a bar-shaped mark spanning two value pixels.</summary>
    function BarBounds(const CategoryPixel, BarWidth, ValuePixel, BaselinePixel: Single): TRectF;
    /// <summary>
    /// The width of a bar, or of a grouped-bar/range dodge band, as a fraction of its
    /// category band: the single source of truth shared by every kind that draws a
    /// bar-shaped mark, so the drawing and its value-label placement can never drift apart.
    /// </summary>
    function CategoryBarWidth: Single;

    /// <summary>
    /// The X coordinates of a series: its own <c>XValues</c> when it has them, otherwise
    /// its position index.
    /// </summary>
    class function EffectiveXValues(const Series: TChartSeries): TArray<Double>; static;
    /// <summary>Maps <c>Values</c> against the series' X coordinates into screen points.</summary>
    function SeriesPoints(const Series: TChartSeries; const Values: TArray<Double>): TArray<TPointF>;
    /// <summary>The screen points of a series' primary values.</summary>
    function SeriesLinePoints(const Series: TChartSeries): TArray<TPointF>;
    /// <summary>The screen points of a series' <c>EndValues</c>, the high edge of a band.</summary>
    function SeriesHighPoints(const Series: TChartSeries): TArray<TPointF>;

    /// <summary>Closes a run of line points down to a baseline, making a fillable area polygon.</summary>
    function AreaPolygonPoints(const LinePoints: TArray<TPointF>; const BaselinePixel: Single): TArray<TPointF>;
    /// <summary>Joins a low and a high run of points into one closed band polygon.</summary>
    class function BandPolygonPoints(const LowPoints, HighPoints: TArray<TPointF>): TArray<TPointF>; static;

    /// <summary>Whether the categories run down the screen instead of across it.</summary>
    property IsHorizontal: Boolean read FMapping.IsHorizontal;
    /// <summary>Whether the category axis is a continuous X axis rather than discrete bands.</summary>
    property IsContinuousX: Boolean read FMapping.IsContinuousX;
    /// <summary>The laid-out plot area.</summary>
    property PlotBounds: TRectF read FPlotBounds;
    /// <summary>The number of discrete categories, 0 on a continuous-X plot.</summary>
    property CategoryCount: Integer read FCategoryCount;
    /// <summary>The pixel width of one category band.</summary>
    property CategoryBand: Single read FMapping.CategoryBand;
    /// <summary>The coordinate rule this geometry draws with, once <c>Build</c> has run.</summary>
    property Mapping: TChartCoordinateMapping read FMapping;
  end;

  /// <summary>
  /// Everything a series renderer draws with, gathered once by the render job after
  /// layout: the model, the surface, the resolved style, the pixel geometry, the hit map
  /// to register targets in, the shared arrow painter, and the rectangle any label it
  /// draws itself has to stay inside.
  /// </summary>
  TChartDrawContext = record
    Plot: TChartPlot;
    Canvas: IChartCanvas;
    Style: TChartStyle;
    Geometry: TChartGeometry;
    HitMap: TChartHitMap;
    Arrows: TChartArrowPainter;
    LabelClampBounds: TRectF;
    XPointLabelOptions: TAxisOptions;
  end;

  /// <summary>
  /// Draws the series of one chart kind, and says where that kind's value labels go.
  /// </summary>
  /// <remarks>
  /// One descendant per <c>TChartKind</c>, chosen by <c>CreateFor</c>. Everything that
  /// differs per kind and cannot be reduced to a fact in <c>TChartKindTraits</c> lives
  /// here, so adding a chart kind means adding one class and one line to the factory,
  /// rather than remembering to extend a drawing case and a value-label case separately.
  /// </remarks>
  TChartSeriesRenderer = class
  protected
    FPlot: TChartPlot;
    FCanvas: IChartCanvas;
    FPartCanvas: IChartPartCanvas;
    FStyle: TChartStyle;
    FGeometry: TChartGeometry;
    FHitMap: TChartHitMap;
    FArrows: TChartArrowPainter;
    FLabelClampBounds: TRectF;
    FXPointLabelOptions: TAxisOptions;

    /// <summary>Starts <c>Part</c> on a canvas that groups its drawing; does nothing on another.</summary>
    procedure BeginPart(const Part: TChartPart);
    /// <summary>Ends the part <c>BeginPart</c> started.</summary>
    procedure EndPart;
    /// <summary>The category label of <c>Index</c>, as a hit target reports it.</summary>
    function CategoryLabel(const Index: Integer): string;
    /// <summary>
    /// The X value of a continuous-axis point, formatted the way a hit target on that
    /// point reports it: as the point's date on a date axis, otherwise as the axis
    /// formats its numbers.
    /// </summary>
    function ContinuousPointLabel(const XValue: Double): string;
    /// <summary>
    /// The direction a point's value label takes across its series: up, or right in a
    /// horizontal chart.
    /// </summary>
    function AcrossSeriesDirection: TPointF;
    /// <summary>The direction the categories run in: right, or down in a horizontal chart.</summary>
    function AlongCategoriesDirection: TPointF;
    /// <summary>
    /// The direction along the value axis that moves away from <c>FromPixel</c> when going
    /// to <c>ToPixel</c>, or <c>AcrossSeriesDirection</c> when the two coincide.
    /// </summary>
    function AwayAlongValueAxis(const FromPixel, ToPixel: Single): TPointF;
    /// <summary>
    /// The label candidate of a bar-shaped mark <c>BarWidth</c> thick that runs from
    /// <c>StartPixel</c> to <c>ValuePixel</c>, placed at its far end the way
    /// <c>BarValueLabelPosition</c> says. "Past the end" points away from <c>BaselinePixel</c>.
    /// </summary>
    function BarLabelCandidate(const CategoryPixel, ValuePixel, StartPixel, BaselinePixel, BarWidth: Single;
                               const Value: Double; const Color: TAlphaColor): TValueLabelCandidate;
    /// <summary>
    /// The directions a bar label may take for <c>BarValueLabelPosition</c>: past the end and
    /// then inside it for <c>Auto</c>, the other way round for <c>Inside</c>, and past the end
    /// only for <c>Outside</c>.
    /// </summary>
    function BarLabelDirections(const PastTheEnd: TPointF): TArray<TPointF>;
    /// <summary>Whether <c>Neighbour</c> lies on the across-the-series side of <c>Point</c>.</summary>
    function IsAcross(const Neighbour, Point: TPointF): Boolean;
    /// <summary>
    /// Turns drawn points and their values into label candidates beside the points:
    /// across the series, or on the other side when there is no room. On a connected
    /// series the first label prefers to sit before the line and the last one after it,
    /// so neither covers the end of the line, and the label of a valley, whose neighbours
    /// both lie across the series, prefers the other side, out of the dip.
    /// </summary>
    function PointLabelGroup(const Points: TArray<TPointF>; const Values: TArray<Double>;
                             const IsConnected: Boolean; const Color: TAlphaColor): TArray<TValueLabelCandidate>;
    /// <summary>
    /// The label candidates of a kind whose every data point has two ends: one group for
    /// the start ends and one for the end ends, each offset away from the other end so a
    /// label never lands on its own connector. The start labels carry <c>StartColor</c> and
    /// the end labels <c>EndColor</c>, the colours of the marks at either end.
    /// </summary>
    function PairedEndGroups(const Series: TChartSeries;
                             const StartColor, EndColor: TAlphaColor): TArray<TArray<TValueLabelCandidate>>;
    /// <summary>
    /// Draws the style's mark border of <c>Edges</c> inside a bar-shaped mark, or nothing
    /// when the style's <c>MarkBorderWidth</c> is 0.
    /// </summary>
    procedure DrawBarBorder(const Bounds: TRectF; const Edges: TChartBorderEdges);
    /// <summary>
    /// Draws the style's mark border, at its full width along every edge, inside a
    /// bar-shaped mark.
    /// </summary>
    procedure DrawUniformBarBorder(const Bounds: TRectF);
    /// <summary>Draws one bar-shaped mark and registers its rectangular hit target.</summary>
    procedure DrawBar(const SeriesIndex, CategoryIndex: Integer; const SeriesName: string;
                      const CategoryPixel: Single; const Value: Double; const Color: TAlphaColor;
                      const BarWidth: Single);
    /// <summary>Draws every category of a single-series bar-shaped kind at <c>BarWidth</c>.</summary>
    procedure DrawSingleSeriesBars(const BarWidth: Single);
    /// <summary>The label candidates of a single-series bar-shaped kind drawn at <c>BarWidth</c>.</summary>
    function SingleSeriesBarGroups(const BarWidth: Single): TArray<TArray<TValueLabelCandidate>>;

  public
    /// <summary>Creates a renderer bound to the collaborators in <c>Context</c>.</summary>
    constructor Create(const Context: TChartDrawContext); virtual;

    /// <summary>Draws every series of this kind and registers their hit targets.</summary>
    procedure Draw; virtual; abstract;

    /// <summary>
    /// The groups of value-label candidates this kind offers. Each group competes for
    /// space on its own, and <c>TValueLabelMode</c> selects within a group. Kinds that
    /// carry no value labels keep the inherited empty result.
    /// </summary>
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; virtual;

    /// <summary>
    /// Creates the renderer for <c>Context.Plot.Kind</c>. The one place a chart kind is
    /// turned into behaviour.
    /// </summary>
    /// <exception cref="ENotSupportedException">Raised for a kind with no renderer.</exception>
    class function CreateFor(const Context: TChartDrawContext): TChartSeriesRenderer; static;
  end;

  /// <summary>
  /// Base for the kinds plotted against a continuous X axis. Their value labels sit just
  /// clear of each drawn point, one group per series.
  /// </summary>
  TXYSeriesRenderer = class(TChartSeriesRenderer)
  protected
    procedure AddPointHitTargets(const SeriesIndex: Integer; const Series: TChartSeries;
                                 const Points: TArray<TPointF>; const Color: TAlphaColor);
    /// <summary>Whether a series is drawn as one line through its points, so it has two ends.</summary>
    function ConnectsPoints: Boolean; virtual;
  public
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>
  /// Base for <c>Line</c> and <c>Area</c>: both draw range-band series in a pass of their
  /// own before the ordinary series, and differ only in the mark they draw for one series.
  /// </summary>
  TLineAreaSeriesRenderer = class(TXYSeriesRenderer)
  protected
    procedure DrawMark(const SeriesIndex: Integer; const Series: TChartSeries;
                       const Color: TAlphaColor); virtual; abstract;
    procedure DrawRangeBand(const SeriesIndex: Integer; const Series: TChartSeries; const Color: TAlphaColor);
  public
    procedure Draw; override;
  end;

  /// <summary>Draws a <c>Line</c> chart: one polyline per series.</summary>
  TLineSeriesRenderer = class(TLineAreaSeriesRenderer)
  protected
    procedure DrawMark(const SeriesIndex: Integer; const Series: TChartSeries; const Color: TAlphaColor); override;
  end;

  /// <summary>Draws an <c>Area</c> chart: a filled polygon down to the baseline, plus its line.</summary>
  TAreaSeriesRenderer = class(TLineAreaSeriesRenderer)
  protected
    procedure DrawMark(const SeriesIndex: Integer; const Series: TChartSeries; const Color: TAlphaColor); override;
  end;

  /// <summary>
  /// Draws a <c>Scatter</c> chart: one circle per point, area-proportional to the series'
  /// <c>Sizes</c> when it has them.
  /// </summary>
  TScatterSeriesRenderer = class(TXYSeriesRenderer)
  private
    function ComputeSizeDomain: TValueRange;
    procedure DrawPoints(const SeriesIndex: Integer; const Series: TChartSeries;
                         const Color: TAlphaColor; const SizeDomain: TValueRange);
  protected
    function ConnectsPoints: Boolean; override;
  public
    /// <summary>
    /// The radius a point is drawn at: the plain scatter radius without <c>Sizes</c>,
    /// otherwise a bubble radius interpolated over the plot-wide size domain by area.
    /// </summary>
    class function PointDrawRadius(const Style: TChartStyle; const Series: TChartSeries;
                                   const PointIndex: Integer; const SizeDomain: TValueRange): Single; static;
    procedure Draw; override;
  end;

  /// <summary>Draws a <c>DotPlot</c>: one circle per category, per series.</summary>
  TDotPlotSeriesRenderer = class(TChartSeriesRenderer)
  private
    function SeriesPoints(const Series: TChartSeries): TArray<TPointF>;
    procedure DrawPoints(const SeriesIndex: Integer; const Series: TChartSeries; const Color: TAlphaColor);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws a <c>Bar</c> chart: one bar per category from the single series.</summary>
  TBarSeriesRenderer = class(TChartSeriesRenderer)
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>
  /// Draws a <c>Histogram</c>: like a bar chart, but the bins fill their band apart from a
  /// hairline gap, because adjacent bins are contiguous rather than separate categories.
  /// </summary>
  THistogramSeriesRenderer = class(TChartSeriesRenderer)
  private
    function BinWidth: Single;
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws a <c>GroupedBar</c> chart: the series dodged side by side within each category.</summary>
  TGroupedBarSeriesRenderer = class(TChartSeriesRenderer)
  private
    function BarWidth: Single;
    function SeriesOffset(const SeriesIndex: Integer): Single;
    procedure DrawSet(const SeriesIndex: Integer);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws a <c>StackedBar</c> chart: the series stacked into one bar per category.</summary>
  TStackedBarSeriesRenderer = class(TChartSeriesRenderer)
  private
    function CategoryTotal(const CategoryIndex: Integer): Double;
    function SegmentValue(const RawValue, Total: Double): Double;
    function ColumnExtent(const CategoryIndex: Integer; const Total: Double): TValueRange;
    function IsColumnEnd(const Value: Double; const Column: TValueRange): Boolean;
    function IsSeam(const Segment, SegmentEnd: Double; const Column: TValueRange): Boolean;
    function SegmentEdgeBorderWidth(const EdgeValue: Double; const Column: TValueRange): Single;
    procedure DrawColumn(const CategoryIndex: Integer; const BarWidth: Single);
    procedure DrawSegment(const SeriesIndex, CategoryIndex: Integer; const SeriesName: string;
                          const CategoryPixel, BarWidth: Single; const StartValue, EndValue, RawValue, Total: Double;
                          const Color: TAlphaColor);
    procedure DrawSegmentBorder(const CategoryPixel, BarWidth: Single; const StartValue, EndValue: Double;
                                const Column: TValueRange);
    procedure DrawSeams(const CategoryPixel, BarWidth: Single; const Values: TArray<Double>);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws a <c>Dumbbell</c> chart: a connector between two dots per category.</summary>
  TDumbbellSeriesRenderer = class(TChartSeriesRenderer)
  private const
    StartDotColor = ChartOrange;
    EndDotColor = ChartBlue;
  private
    procedure DrawItem(const CategoryIndex: Integer; const StartValue, EndValue: Double;
                       const ConnectorWidth, CircleRadius: Single);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws a <c>Range</c> chart: a bar spanning low to high per category.</summary>
  TRangeSeriesRenderer = class(TChartSeriesRenderer)
  private
    procedure DrawItem(const CategoryIndex: Integer; const SeriesName: string;
                       const LowValue, HighValue: Double; const Color: TAlphaColor; const BarWidth: Single);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>Draws an <c>Arrow</c> chart: an arrow from start to end value per category.</summary>
  TArrowSeriesRenderer = class(TChartSeriesRenderer)
  private
    procedure DrawItem(const CategoryIndex: Integer; const SeriesName: string;
                       const StartValue, EndValue: Double; const Color: TAlphaColor);
  public
    procedure Draw; override;
    function BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>; override;
  end;

  /// <summary>
  /// Draws a <c>Pie</c> or <c>Donut</c> chart: wedge geometry, per-segment labels using
  /// the same overlap-avoidance rule value labels use (<c>TChartLabelPlacer</c>), on the
  /// segments or outside the circle, the optional donut center text, and the sector hit
  /// targets for hover. Colours and labels by category rather than by series, and carries
  /// no value labels of its own.
  /// </summary>
  TCircularSeriesRenderer = class(TChartSeriesRenderer)
  private
    FLabelPlacer: TChartLabelPlacer;

    function Center: TPointF;
    function OuterRadius(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame): Single;
    function OutsideLabelRoom(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame): TSizeF;
    function InnerRadius(const OuterRadius: Single): Single;
    function Total(const Values: TArray<Double>): Double;
    function BuildWedges(const Values: TArray<Double>; const Total: Double): TArray<TPieWedge>;
    function LabelOrder(const Wedges: TArray<TPieWedge>): TArray<TPieWedge>;
    function WedgeSector(const Wedge: TPieWedge; const Frame: TPieFrame): TChartSector;
    procedure DrawWedge(const Wedge: TPieWedge; const Frame: TPieFrame);
    procedure DrawWedgeBorder(const Wedge: TPieWedge; const Frame: TPieFrame);
    procedure DrawLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
    procedure DrawInsideLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
    procedure DrawInsideLabel(const Wedge: TPieWedge; const Frame: TPieFrame);
    procedure DrawOutsideLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
    function BuildOutsideLabel(const Wedge: TPieWedge; const Frame: TPieFrame): TOutsideLabel;
    function LabelsOnSide(const Labels: TArray<TOutsideLabel>; const IsRightSide: Boolean): TArray<TOutsideLabel>;
    procedure DrawOutsideLabel(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame);
    function LabelReach(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame): Single;
    function ClearOfTheCircle(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame): Single;
    function TryGetCrookPoint(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame; const Reach: Single;
                              out CrookPoint: TPointF): Boolean;
    function ConnectorColor(const Wedge: TPieWedge): TAlphaColor;
    function IsOnRightHalf(const Wedge: TPieWedge): Boolean;
    function OutsideLabelTextStyle: TChartTextStyle;
    function LabelDistance: Single;
    function LabelPadding: Single;
    function SegmentLabelText(const Wedge: TPieWedge; const Frame: TPieFrame): string;
    function SegmentLabelPoint(const Wedge: TPieWedge; const Frame: TPieFrame): TPointF;
    function SegmentLabelDistance(const InnerRadius, OuterRadius: Single; const IsDonut: Boolean): Single;
    function PointAtAngle(const Center: TPointF; const Distance, AngleDegrees: Single): TPointF;
    procedure DrawCenterText(const Center: TPointF);
    procedure DrawSegmentLabel(const AnchorPoint: TPointF; const LabelText: string;
                               const WedgeColor: TAlphaColor);
  public
    constructor Create(const Context: TChartDrawContext); override;
    destructor Destroy; override;
    procedure Draw; override;
  end;

  /// <summary>
  /// Performs a single render pass of a chart plot onto a canvas: validates the data,
  /// computes axes and layout, then draws axis labels, gridlines, series, annotations,
  /// and the footer in order.
  /// </summary>
  TChartRenderJob = class
  private
    FPlot: TChartPlot;
    FCanvas: IChartCanvas;
    FPartCanvas: IChartPartCanvas;
    FWidth: Single;
    FHeight: Single;
    FStyle: TChartStyle;
    FIsContinuousX: Boolean;
    /// <summary>
    /// The area the gridlines span and the axis labels line up against. The data is drawn
    /// in <c>FPlotBounds</c>, which equals it unless value labels need room beside the
    /// ends of the lines.
    /// </summary>
    FPlotFrame: TRectF;
    FPlotBounds: TRectF;
    FValueRange: TValueRange;
    FDataRange: TValueRange;
    FValueBreaks: TArray<Double>;
    FValueBreakLabels: TArray<string>;
    FCategoryLabels: TArray<string>;
    FCategoryCount: Integer;
    FXRange: TValueRange;
    FXBreaks: TArray<Double>;
    FXBreakLabels: TArray<string>;
    /// <summary>
    /// The X axis options a continuous-axis point's own label is formatted with: the X
    /// axis itself, with a date mode resolved for a single point (SPEC.md 4.16).
    /// </summary>
    FXPointLabelOptions: TAxisOptions;
    FHitMap: TChartHitMap;
    FGeometry: TChartGeometry;
    FArrows: TChartArrowPainter;
    FSeriesRenderer: TChartSeriesRenderer;

    function BuildScaledStyle(const Style: TChartStyle): TChartStyle;

    procedure ValidateInput;
    procedure ValidateCategorySeries;
    procedure ValidateSeriesLength(const Series: TChartSeries);
    procedure ValidatePairedSeries(const KindName: string);
    procedure ValidatePieSeries;
    procedure ValidateLineSeries;
    procedure ValidateLineSeriesLength(const Series: TChartSeries);
    procedure ValidateBandSeriesLength(const Series: TChartSeries);
    procedure ValidateSeriesSizesLength(const Series: TChartSeries);
    function CategoryWord(const Count: Integer): string;
    function KindName: string;
    function IsPieOrDonut: Boolean;
    procedure ComputeCircularAnnotationSpace;

    procedure ComputeValueAxis(const AxisLength, LabelPitch: Single);
    function MapValue(const Value: Double): Single;

    procedure ComputeCategoryAxis;
    procedure ComputeDiscreteCategoryAxis;
    procedure ComputeContinuousXAxis;
    procedure ComputeNiceXAxis(const Range: TValueRange);
    procedure ComputeManualOrDateXAxis(const Range: TValueRange);
    function ComputeXDataRange: TValueRange;
    function AllXValues: TArray<Double>;

    procedure PerformLayout;
    procedure DrawBackground;
    procedure DrawInPart(const Part: TChartPart; const Draw: TProc);
    procedure BeginPart(const Part: TChartPart);
    procedure EndPart;
    function ValueAxisPart: TChartPart;
    function CategoryAxisPart: TChartPart;
    function DrawTitleAndSubtitle(const ContentRect: TRectF): Single;
    function DrawTitle(const X, Y, MaxWidth: Single): Single;
    function DrawSubtitle(const X, Y, MaxWidth: Single): Single;
    function DrawWrappedTextBlock(const X, Y, MaxWidth: Single; const Text: string;
                                  const TextStyle: TChartTextStyle; const Alignment: TTextAlignH): Single;
    function AnchorX(const Left, Width: Single; const Alignment: TTextAlignH): Single;
    function WrapTextLines(const Text: string; const TextStyle: TChartTextStyle;
                           const MaxWidth: Single): TArray<string>;
    function ComputeFooterHeight: Single;
    function HasFooterContent: Boolean;

    function ComputePlotBounds(const ContentRect: TRectF): TRectF;
    function ComputeTopInset: Single;
    function ComputeFooterClearance: Single;
    function ComputeLeftInset: Single;
    function ComputeRightInset: Single;
    function ComputeBubbleRadiusInset: Single;
    procedure FitValueAxisToPlotFrame(const ContentRect: TRectF);
    function ValueAxisLength: Single;
    function ValueAxisLabelPitch: Single;
    function ValueAxisLabelExtent(const LabelText: string): Single;
    function TextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
    function InsetForLineEndLabels(const PlotFrame: TRectF): TRectF;
    function LineEndLabelRoom(const AtStart: Boolean): Single;
    function LeftEdgeAxisVisible(const IsHorizontal: Boolean): Boolean;
    function CategoryAxisLabels: TArray<string>;
    function LeftEdgeLabels(const IsHorizontal: Boolean): TArray<string>;
    function BottomEdgeLabels(const IsHorizontal: Boolean): TArray<string>;
    function ComputeBottomAxisLabelHeight: Single;
    function BottomEdgeAxisVisible(const IsHorizontal: Boolean): Boolean;
    function WidestLabelWidth(const Labels: TArray<string>; const TextStyle: TChartTextStyle): Single;
    function AxisTextStyle: TChartTextStyle;
    function LeftLabelGap: Single;
    function AxisLabelRightEdge: Single;
    function AxisLabelTopEdge: Single;
    function BottomLabelMarginAbove: Single;
    function BottomLabelMarginBelow: Single;

    procedure BuildGeometry;
    function CategoryCenter(const Index: Integer): Single;
    function CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;

    procedure DrawAxisLabels;
    procedure DrawValueAxisLabels;
    function ValueAxisLabelStride: Integer;
    function ValueAxisLabelsFit(const Stride: Integer): Boolean;
    function IsValueAxisLabelDrawn(const Index, Stride: Integer): Boolean;
    function FirstValueBreakNumber: Int64;
    function ValueAxisLabelsClear(const FirstIndex, SecondIndex: Integer): Boolean;
    procedure DrawValueAxisLabel(const Pixel: Single; const LabelText: string; const TextStyle: TChartTextStyle);
    procedure DrawCategoryAxisLabel(const Pixel: Single; const LabelText: string;
                                    const TextStyle: TChartTextStyle; const Row: Integer);
    procedure DrawCategoryAxisLabels;
    procedure DrawContinuousXLabels;
    procedure DrawDiscreteCategoryLabels;
    function CategoryLabelPlacements: TArray<TCategoryLabelPlacement>;
    function IsCategoryAxisStaggered: Boolean;
    function CategoryLabelRowCount: Integer;
    function CategoryLabelRowPitch: Single;
    function AxisLabelGap: Single;
    function CategoryLabelExtent(const Index: Integer): Single;
    procedure DrawDiscreteCategoryLabel(const Placement: TCategoryLabelPlacement;
                                        const TextStyle: TChartTextStyle);
    function MarginBounds: TRectF;
    function ValueLabelClampBounds: TRectF;
    function NarrowedToTheDataSideOfZero(const Bounds: TRectF): TRectF;

    procedure DrawRangeOverlays;
    procedure DrawHorizontalRangeOverlay(const Annotation: TChartAnnotation);
    procedure DrawVerticalRangeOverlay(const Annotation: TChartAnnotation);
    procedure FillRangeBand(const LowPoints, HighPoints: TArray<TPointF>; const Color: TAlphaColor);
    function PlotSpanAtValuePixel(const Pixel: Single): TArray<TPointF>;
    function PlotSpanAtCategoryPixel(const Pixel: Single): TArray<TPointF>;
    procedure DrawLineAcrossPlot(const Pixel: Single; const Color: TAlphaColor;
                                 const Width: Single; const Dashed: Boolean);
    procedure DrawLineAlongPlot(const Pixel: Single; const Color: TAlphaColor;
                                const Width: Single; const Dashed: Boolean);

    procedure DrawGrid;
    procedure DrawGridlines;
    procedure DrawGridline(const Value: Double);
    procedure DrawBaseline;

    procedure BuildSeriesRenderer;
    procedure DrawSeries;

    procedure DrawValueLabels;
    function SelectedValueLabelCandidates: TArray<TValueLabelCandidate>;
    function SelectValueLabelCandidates(const Group: TArray<TValueLabelCandidate>;
                                        const Mode: TValueLabelMode): TArray<TValueLabelCandidate>;
    procedure DrawEveryValueLabel(const Placer: TChartLabelPlacer; const Candidates: TArray<TValueLabelCandidate>);
    procedure DrawClearValueLabels(const Placer: TChartLabelPlacer; const Candidates: TArray<TValueLabelCandidate>);
    procedure DrawMovedValueLabels(const Placer: TChartLabelPlacer; const Candidates: TArray<TValueLabelCandidate>);
    function EffectiveValueLabelOverlap: TValueLabelOverlap;
    function FittingDirections(const Placer: TChartLabelPlacer; const Candidate: TValueLabelCandidate;
                               const LabelText: string; const TextStyle: TChartTextStyle): TArray<TPointF>;
    function ValueLabelSpacing: Single;
    function ValueLabelDistance: Single;
    function ValueLabelText(const Value: Double): string;
    function ValueLabelTextStyle(const Candidate: TValueLabelCandidate): TChartTextStyle;
    function ReadableMarkColor(const MarkColor: TAlphaColor): TAlphaColor;

    procedure DrawAnnotations;
    procedure DrawAnnotation(const Placer: TChartLabelPlacer; const Annotation: TChartAnnotation);
    procedure DrawTextLabelAnnotation(const Placer: TChartLabelPlacer; const Annotation: TChartAnnotation);
    procedure DrawSegmentAnnotation(const Annotation: TChartAnnotation);
    procedure DrawArrowAnnotation(const Annotation: TChartAnnotation);
    procedure DrawHorizontalLineAnnotation(const Annotation: TChartAnnotation);
    procedure DrawVerticalLineAnnotation(const Annotation: TChartAnnotation);
    function AnnotationPoint(const X, Y: Double): TPointF;
    function AnnotationLineWidth(const Annotation: TChartAnnotation): Single;
    function AnnotationFontSize(const Annotation: TChartAnnotation): Single;

    procedure DrawFooter;
    procedure DrawFooterSeparator(const FooterBounds: TRectF);
    procedure DrawFooterSource(const FooterBounds: TRectF);
    procedure DrawFooterLogo(const FooterBounds: TRectF);

  public
    constructor Create(const Plot: TChartPlot; const Canvas: IChartCanvas; const Width, Height: Single);
    destructor Destroy; override;
    /// <summary>
    /// The data coordinates of this render, mapping as its geometry did, or coordinates
    /// that raise when used for a plot with no series, which builds no geometry.
    /// </summary>
    function Coordinates: IChartCoordinates;
    procedure Execute;

    property HitMap: TChartHitMap read FHitMap;
    /// <summary>The plot area the layout settled on; empty for a plot with no series.</summary>
    property PlotBounds: TRectF read FPlotBounds;
  end;

class function TLegendItem.Create(const Name: string; const Color: TAlphaColor): TLegendItem;
begin
  Result.Name := Name;
  Result.Color := Color;
end;

class function TLegendRow.Create(const StartIndex, EndIndex: Integer; const Height: Single): TLegendRow;
begin
  Result.StartIndex := StartIndex;
  Result.EndIndex := EndIndex;
  Result.Height := Height;
end;

class function TCategoryLabelPlacement.Create(const Index, Row: Integer): TCategoryLabelPlacement;
begin
  Result.Index := Index;
  Result.Row := Row;
end;

class function TPieWedge.Create(const CategoryIndex: Integer; const StartAngle, SweepAngle: Single;
                                const Value: Double): TPieWedge;
begin
  Result.CategoryIndex := CategoryIndex;
  Result.StartAngle := StartAngle;
  Result.SweepAngle := SweepAngle;
  Result.Value := Value;
end;

function TPieWedge.MidAngle: Single;
begin
  Result := StartAngle + SweepAngle / 2;
end;

class function TColumnLabel.Create(const Key, Rank: Integer; const Anchor, Center, Size: Single): TColumnLabel;
begin
  Result.Key := Key;
  Result.Rank := Rank;
  Result.Anchor := Anchor;
  Result.Center := Center;
  Result.Size := Size;
end;

class function TLabelColumn.Spread(const Labels: TArray<TColumnLabel>; const Start, Finish, Gap: Single): TArray<TColumnLabel>;
begin
  const Fitting = KeepWhatFits(Labels, Finish - Start, Gap);
  const StartToFinish = SortedByAnchor(Fitting);
  const ClearOfTheStart = PushedForward(StartToFinish, Start, Gap);
  Result := PushedBack(ClearOfTheStart, Finish, Gap);
end;

/// <summary>
/// The labels whose boxes, stacked with <c>Gap</c> between them, fit in <c>ColumnLength</c>:
/// offered lowest rank first, equal ranks in key order, each kept when there is still room
/// for its box.
/// </summary>
class function TLabelColumn.KeepWhatFits(const Labels: TArray<TColumnLabel>;
                                         const ColumnLength, Gap: Single): TArray<TColumnLabel>;
begin
  var ByRank := Copy(Labels);
  TArray.Sort<TColumnLabel>(ByRank, TComparer<TColumnLabel>.Construct(
    function(const Left, Right: TColumnLabel): Integer
    begin
      Result := CompareValue(Left.Rank, Right.Rank);
      if Result = 0 then
        Result := CompareValue(Left.Key, Right.Key);
    end));

  Result := [];
  var UsedLength: Single := 0;
  for var ColumnLabel in ByRank do
  begin
    const HasKeptOne = (Length(Result) > 0);
    const NeededLength = UsedLength + IfThen(HasKeptOne, Gap, 0) + ColumnLabel.Size;
    const HasRoom = (NeededLength <= ColumnLength);
    if not HasRoom then
      Continue;

    UsedLength := NeededLength;
    Result := Result + [ColumnLabel];
  end;
end;

/// <summary>The labels from the start to the finish by their anchors, ties in key order.</summary>
class function TLabelColumn.SortedByAnchor(const Labels: TArray<TColumnLabel>): TArray<TColumnLabel>;
begin
  Result := Copy(Labels);
  TArray.Sort<TColumnLabel>(Result, TComparer<TColumnLabel>.Construct(
    function(const Left, Right: TColumnLabel): Integer
    begin
      Result := CompareValue(Left.Anchor, Right.Anchor);
      if Result = 0 then
        Result := CompareValue(Left.Key, Right.Key);
    end));
end;

/// <summary>
/// Walks the column from the start and moves every label that comes closer than
/// <c>Gap</c> to the one before it, or sticks out before <c>Start</c>, forward until it
/// just clears.
/// </summary>
class function TLabelColumn.PushedForward(const Labels: TArray<TColumnLabel>;
                                          const Start, Gap: Single): TArray<TColumnLabel>;
begin
  Result := Copy(Labels);

  var PreviousEnd := Start - Gap;
  for var Index := 0 to High(Result) do
  begin
    const HalfBox = Result[Index].Size / 2;
    Result[Index].Center := Max(Result[Index].Center, PreviousEnd + Gap + HalfBox);
    PreviousEnd := Result[Index].Center + HalfBox;
  end;
end;

/// <summary>
/// Walks the column from the finish back and moves every label that comes closer than
/// <c>Gap</c> to the one after it, or sticks out past <c>Finish</c>, back until it just
/// clears. After <c>PushedForward</c>, and with labels that fit the column, this never
/// pushes a label back before the start.
/// </summary>
class function TLabelColumn.PushedBack(const Labels: TArray<TColumnLabel>;
                                       const Finish, Gap: Single): TArray<TColumnLabel>;
begin
  Result := Copy(Labels);

  var NextStart := Finish + Gap;
  for var Index := High(Result) downto 0 do
  begin
    const HalfBox = Result[Index].Size / 2;
    Result[Index].Center := Min(Result[Index].Center, NextStart - Gap - HalfBox);
    NextStart := Result[Index].Center - HalfBox;
  end;
end;

class function TOutsideLabelColumn.Spread(const Labels: TArray<TOutsideLabel>; const Top, Bottom: Single): TArray<TOutsideLabel>;
begin
  const Ranks = RanksBySize(Labels);

  var ColumnLabels: TArray<TColumnLabel>;
  SetLength(ColumnLabels, Length(Labels));
  for var Index := 0 to High(Labels) do
  begin
    const OutsideLabel = Labels[Index];
    ColumnLabels[Index] := TColumnLabel.Create(Index, Ranks[Index], OutsideLabel.LabelY, OutsideLabel.LabelY,
                                               OutsideLabel.BoxHeight);
  end;

  Result := [];
  for var ColumnLabel in TLabelColumn.Spread(ColumnLabels, Top, Bottom, 0) do
  begin
    var OutsideLabel := Labels[ColumnLabel.Key];
    OutsideLabel.LabelY := ColumnLabel.Center;
    Result := Result + [OutsideLabel];
  end;
end;

/// <summary>
/// The rank of every label, in the order given: 0 for the largest segment, equal values in
/// category order.
/// </summary>
class function TOutsideLabelColumn.RanksBySize(const Labels: TArray<TOutsideLabel>): TArray<Integer>;
begin
  var BySize: TArray<Integer>;
  SetLength(BySize, Length(Labels));
  for var Index := 0 to High(Labels) do
  begin
    BySize[Index] := Index;
  end;

  TArray.Sort<Integer>(BySize, TComparer<Integer>.Construct(
    function(const Left, Right: Integer): Integer
    begin
      Result := CompareValue(Labels[Right].Wedge.Value, Labels[Left].Wedge.Value);
      if Result = 0 then
        Result := CompareValue(Labels[Left].Wedge.CategoryIndex, Labels[Right].Wedge.CategoryIndex);
    end));

  SetLength(Result, Length(Labels));
  for var Rank := 0 to High(BySize) do
  begin
    Result[BySize[Rank]] := Rank;
  end;
end;

constructor TChartHitMap.Create(const DefaultRadius: Single);
begin
  inherited Create;
  FDefaultRadius := DefaultRadius;
end;

class function TChartHitMap.BuildInfo(const SeriesIndex, PointIndex: Integer; const SeriesName, CategoryLabel: string;
                                      const Value: Double; const AnchorPoint: TPointF;
                                      const Color: TAlphaColor): TChartHitInfo;
begin
  Result := Default(TChartHitInfo);
  Result.HasHit := True;
  Result.SeriesIndex := SeriesIndex;
  Result.PointIndex := PointIndex;
  Result.SeriesName := SeriesName;
  Result.CategoryLabel := CategoryLabel;
  Result.Value := Value;
  Result.AnchorX := AnchorPoint.X;
  Result.AnchorY := AnchorPoint.Y;
  Result.Color := Color;
end;

class function TChartHitMap.WithPercentage(const Info: TChartHitInfo; const Value, Total: Double): TChartHitInfo;
begin
  Result := Info;

  const HasTotal = (not SameValue(Total, 0));
  if not HasTotal then
    Exit;

  Result.HasPercentage := True;
  Result.Percentage := (Value / Total) * 100;
end;

procedure TChartHitMap.AddCircle(const Center: TPointF; const Info: TChartHitInfo);
begin
  AddCircle(Center, Info, FDefaultRadius);
end;

procedure TChartHitMap.AddCircle(const Center: TPointF; const Info: TChartHitInfo; const Radius: Single);
begin
  var Target := Default(TChartHitTarget);
  Target.Center := Center;
  Target.Radius := Radius;
  Target.Info := Info;
  FTargets := FTargets + [Target];
end;

procedure TChartHitMap.AddRect(const Bounds: TRectF; const Info: TChartHitInfo);
begin
  var Target := Default(TChartHitTarget);
  Target.Bounds := Bounds;
  Target.Radius := 0;
  Target.Info := Info;
  Target.Info.Shape := TChartMarkShape.Bar;
  Target.Info.Bounds := Bounds;
  FTargets := FTargets + [Target];
end;

procedure TChartHitMap.AddSector(const Sector: TChartSector; const Info: TChartHitInfo);
begin
  var Target := Default(TChartHitTarget);
  Target.IsSector := True;
  Target.Center := Sector.Center;
  Target.InnerRadius := Sector.InnerRadius;
  Target.OuterRadius := Sector.OuterRadius;
  Target.StartAngle := Sector.StartAngle;
  Target.SweepAngle := Sector.SweepAngle;
  Target.Info := Info;
  Target.Info.Shape := TChartMarkShape.Wedge;
  Target.Info.Sector := Sector;
  FTargets := FTargets + [Target];
end;

class function TChartArray.Reversed<T>(const Values: TArray<T>): TArray<T>;
begin
  SetLength(Result, Length(Values));
  for var Index := 0 to High(Values) do
  begin
    Result[Index] := Values[High(Values) - Index];
  end;
end;

class function TChartArray.Sum(const Values: TArray<Double>): Double;
begin
  Result := 0;
  for var Value in Values do
  begin
    Result := Result + Value;
  end;
end;

class function TChartLabelPlacer.IsTooClose(const Box, Other: TRectF; const Spacing: Single): Boolean;
begin
  var SpacedBox := Box;
  SpacedBox.Inflate(Spacing, Spacing);

  Result := SpacedBox.IntersectsWith(Other);
end;

constructor TChartLabelPlacer.Create(const Canvas: IChartCanvas; const Style: TChartStyle;
                                     const ClampBounds: TRectF; const Spacing: Single);
begin
  Create(Canvas, Style, ClampBounds, TAlphaColors.Null, 0, Spacing);
end;

constructor TChartLabelPlacer.Create(const Canvas: IChartCanvas; const Style: TChartStyle;
                                     const ClampBounds: TRectF; const BorderColor: TAlphaColor;
                                     const BorderWidth: Single; const Spacing, Distance: Single);
begin
  inherited Create;
  FCanvas := Canvas;
  FScaleFactor := Style.ScaleFactor;
  FBackgroundColor := Style.LabelBackgroundColor;
  FBorderColor := BorderColor;
  FBorderWidth := BorderWidth;
  FClampBounds := ClampBounds;
  FSpacing := Spacing;
  FDistance := Distance;
end;

procedure TChartLabelPlacer.Draw(const AnchorPoint: TPointF; const LabelText: string;
                                 const TextStyle: TChartTextStyle; const AlignH: TTextAlignH);
begin
  Place(AnchorPoint, LabelText, TextStyle, AlignH, False);
end;

procedure TChartLabelPlacer.DrawIfClear(const AnchorPoint: TPointF; const LabelText: string;
                                        const TextStyle: TChartTextStyle);
begin
  Place(AnchorPoint, LabelText, TextStyle, TTextAlignH.Center, True);
end;

function TChartLabelPlacer.TryDrawIfClear(const AnchorPoint: TPointF; const LabelText: string;
                                          const TextStyle: TChartTextStyle; const AlignH: TTextAlignH): Boolean;
begin
  Result := Place(AnchorPoint, LabelText, TextStyle, AlignH, True);
end;

procedure TChartLabelPlacer.DrawBesideIfClear(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                                              const LabelText: string; const TextStyle: TChartTextStyle);
begin
  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);
  const Center = BesideAnchor(MarkPoint, Directions, TextSize);

  Place(Center, LabelText, TextStyle, TTextAlignH.Center, True);
end;

procedure TChartLabelPlacer.DrawBeside(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                                       const LabelText: string; const TextStyle: TChartTextStyle);
begin
  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);
  const Center = BesideAnchor(MarkPoint, Directions, TextSize);

  Place(Center, LabelText, TextStyle, TTextAlignH.Center, False);
end;

function TChartLabelPlacer.BesideBox(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                                     const LabelText: string; const TextStyle: TChartTextStyle): TRectF;
begin
  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);
  const Center = BesideAnchor(MarkPoint, Directions, TextSize);

  Result := BackgroundBounds(Center, TextSize, TTextAlignH.Center);
  const Shift = ClampShift(Result);
  Result.Offset(Shift.X, Shift.Y);
end;

function TChartLabelPlacer.BesideReach(const Direction: TPointF; const LabelText: string;
                                       const TextStyle: TChartTextStyle): Single;
begin
  const BoxSize = LabelBoxSize(LabelText, TextStyle);

  Result := FDistance + Abs(Direction.X) * BoxSize.Width + Abs(Direction.Y) * BoxSize.Height;
end;

function TChartLabelPlacer.BesideBreadth(const Direction: TPointF; const LabelText: string;
                                         const TextStyle: TChartTextStyle): Single;
begin
  const BoxSize = LabelBoxSize(LabelText, TextStyle);

  Result := Abs(Direction.Y) * BoxSize.Width + Abs(Direction.X) * BoxSize.Height;
end;

procedure TChartLabelPlacer.DrawInBox(const Box: TRectF; const LabelText: string; const TextStyle: TChartTextStyle);
begin
  Place(Box.CenterPoint, LabelText, TextStyle, TTextAlignH.Center, False);
end;

/// <summary>
/// The centre of the label's box beside <c>MarkPoint</c>: in the first of <c>Directions</c>
/// where clamping does not move the box back towards the point, or else in the one that
/// moves back least.
/// </summary>
function TChartLabelPlacer.BesideAnchor(const MarkPoint: TPointF; const Directions: TArray<TPointF>;
                                        const TextSize: TSizeF): TPointF;
begin
  var Center := TPointF.Zero;
  var SmallestShift := MaxSingle;
  for var Direction in Directions do
  begin
    const DirectionCenter = BesideCenter(MarkPoint, Direction, TextSize);
    const Box = BackgroundBounds(DirectionCenter, TextSize, TTextAlignH.Center);
    const Shift = ShiftTowardsMark(ClampShift(Box), Direction);
    const NeedsLessShift = (Shift < SmallestShift);
    if NeedsLessShift then
    begin
      Center := DirectionCenter;
      SmallestShift := Shift;
    end;

    const StaysBesideTheMark = (Shift = 0);
    if StaysBesideTheMark then
      Break;
  end;

  Result := Center;
end;

function TChartLabelPlacer.Place(const AnchorPoint: TPointF; const LabelText: string;
                                 const TextStyle: TChartTextStyle; const AlignH: TTextAlignH;
                                 const SkipWhenOverlapping: Boolean): Boolean;
begin
  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);

  var Background := BackgroundBounds(AnchorPoint, TextSize, AlignH);
  const Shift = ClampShift(Background);
  Background.Offset(Shift.X, Shift.Y);

  if SkipWhenOverlapping and IntersectsPlaced(Background) then
    Exit(False);

  const HasVisibleBox = (TAlphaColorRec(FBackgroundColor).A > 0);
  if HasVisibleBox then
    FCanvas.FillRect(Background, FBackgroundColor);
  const HasBorder = (FBorderWidth > 0);
  if HasBorder then
  begin
    const BorderEdges = TChartBorderEdges.Uniform(FBorderWidth);
    TChartBorderPainter.DrawInside(FCanvas, Background, BorderEdges, FBorderColor);
  end;
  FCanvas.DrawText(AnchorPoint.X + Shift.X, AnchorPoint.Y + Shift.Y, LabelText, TextStyle,
                   AlignH, TTextAlignV.Middle);

  FPlacedBoxes := FPlacedBoxes + [Background];
  Result := True;
end;

function TChartLabelPlacer.BoxPadding: Single;
begin
  Result := LabelBoxPaddingAtReferenceScale * FScaleFactor;
end;

/// <summary>The size of the box around a label: its measured text plus the padding on every side.</summary>
function TChartLabelPlacer.LabelBoxSize(const LabelText: string; const TextStyle: TChartTextStyle): TSizeF;
begin
  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);

  Result := TSizeF.Create(TextSize.Width + 2 * BoxPadding, TextSize.Height + 2 * BoxPadding);
end;

function TChartLabelPlacer.BackgroundBounds(const AnchorPoint: TPointF; const TextSize: TSizeF;
                                            const AlignH: TTextAlignH): TRectF;
begin
  const Padding = BoxPadding;
  const Origin = TChartTextAlign.ResolveOrigin(AnchorPoint.X, AnchorPoint.Y, TextSize,
                                               AlignH, TTextAlignV.Middle);

  Result := TRectF.Create(Origin.X - Padding, Origin.Y - Padding,
                          Origin.X + TextSize.Width + Padding, Origin.Y + TextSize.Height + Padding);
end;

// The center of a box whose near edge lies the placer's distance from MarkPoint, in
// Direction. A direction along one axis moves the box by half its size on that axis.
function TChartLabelPlacer.BesideCenter(const MarkPoint, Direction: TPointF; const TextSize: TSizeF): TPointF;
begin
  const HalfWidth = TextSize.Width / 2 + BoxPadding;
  const HalfHeight = TextSize.Height / 2 + BoxPadding;
  const Distance = FDistance + Abs(Direction.X) * HalfWidth + Abs(Direction.Y) * HalfHeight;

  Result := TPointF.Create(MarkPoint.X + Direction.X * Distance, MarkPoint.Y + Direction.Y * Distance);
end;

// How far a clamp moves a box back towards the point it sits beside. A shift across
// Direction keeps the box beside the point and does not count.
class function TChartLabelPlacer.ShiftTowardsMark(const Shift, Direction: TPointF): Single;
begin
  Result := Max(0, -(Shift.X * Direction.X + Shift.Y * Direction.Y));
end;

function TChartLabelPlacer.ClampShift(const Box: TRectF): TPointF;
begin
  Result := TPointF.Create(0, 0);

  if Box.Left < FClampBounds.Left then
    Result.X := FClampBounds.Left - Box.Left
  else if Box.Right > FClampBounds.Right then
    Result.X := FClampBounds.Right - Box.Right;

  if Box.Top < FClampBounds.Top then
    Result.Y := FClampBounds.Top - Box.Top
  else if Box.Bottom > FClampBounds.Bottom then
    Result.Y := FClampBounds.Bottom - Box.Bottom;
end;

function TChartLabelPlacer.IntersectsPlaced(const Box: TRectF): Boolean;
begin
  Result := False;
  for var Existing in FPlacedBoxes do
  begin
    if IsTooClose(Box, Existing, FSpacing) then
      Exit(True);
  end;
end;

constructor TValueLabelSpreader.Create(const IsHorizontal: Boolean; const Bounds: TRectF; const Spacing: Single);
begin
  inherited Create;
  FIsHorizontal := IsHorizontal;
  FBounds := Bounds;
  FSpacing := Spacing;
end;

/// <summary>
/// Starts with every label in a cluster of its own, where it wants to be. As long as two
/// labels of different clusters collide, their clusters become one and are spread again from
/// where their labels want to be. Every round joins two clusters, so this ends.
/// </summary>
function TValueLabelSpreader.Spread(const Labels: TArray<TValueLabelBox>): TArray<TSpreadLabelBox>;
begin
  StartOneClusterPerLabel(Labels);

  var First: Integer;
  var Second: Integer;
  while TryFindCollision(First, Second) do
  begin
    const Cluster = FClusters[First];
    MergeClusters(Cluster, FClusters[Second]);
    SpreadCluster(Cluster);
  end;

  Result := KeptBoxes;
end;

procedure TValueLabelSpreader.StartOneClusterPerLabel(const Labels: TArray<TValueLabelBox>);
begin
  FLabels := Copy(Labels);
  SetLength(FBoxes, Length(Labels));
  SetLength(FIsKept, Length(Labels));
  SetLength(FClusters, Length(Labels));
  for var Index := 0 to High(Labels) do
  begin
    FBoxes[Index] := Labels[Index].Box;
    FIsKept[Index] := True;
    FClusters[Index] := Index;
  end;
end;

/// <summary>Finds two kept labels of different clusters whose boxes collide.</summary>
function TValueLabelSpreader.TryFindCollision(out First, Second: Integer): Boolean;
begin
  First := -1;
  Second := -1;

  for var FirstIndex := 0 to High(FBoxes) do
  begin
    if not FIsKept[FirstIndex] then
      Continue;

    for var SecondIndex := FirstIndex + 1 to High(FBoxes) do
    begin
      const IsCandidatePair = FIsKept[SecondIndex] and (FClusters[FirstIndex] <> FClusters[SecondIndex]);
      if IsCandidatePair and TChartLabelPlacer.IsTooClose(FBoxes[FirstIndex], FBoxes[SecondIndex], FSpacing) then
      begin
        First := FirstIndex;
        Second := SecondIndex;
        Exit(True);
      end;
    end;
  end;

  Result := False;
end;

function TValueLabelSpreader.KeptBoxes: TArray<TSpreadLabelBox>;
begin
  Result := [];
  for var Index := 0 to High(FBoxes) do
  begin
    if not FIsKept[Index] then
      Continue;

    var SpreadBox: TSpreadLabelBox;
    SpreadBox.Index := Index;
    SpreadBox.Box := FBoxes[Index];
    Result := Result + [SpreadBox];
  end;
end;

procedure TValueLabelSpreader.MergeClusters(const Target, Source: Integer);
begin
  for var Index := 0 to High(FClusters) do
  begin
    const IsInSource = (FClusters[Index] = Source);
    if IsInSource then
      FClusters[Index] := Target;
  end;
end;

/// <summary>
/// Stacks every label of <c>Cluster</c> as one column along the value axis, in the order of
/// the points they label, from where each wants to be, and keeps the ones that fit, earliest
/// in the given order first.
/// </summary>
procedure TValueLabelSpreader.SpreadCluster(const Cluster: Integer);
begin
  var ColumnLabels: TArray<TColumnLabel>;
  for var Index := 0 to High(FLabels) do
  begin
    const IsInCluster = (FClusters[Index] = Cluster);
    if not IsInCluster then
      Continue;

    const ValueLabel = FLabels[Index];
    const ColumnLabel = TColumnLabel.Create(Index, Index, AlongValueAxis(ValueLabel.MarkPoint),
                                            CenterAlongValueAxis(ValueLabel.Box), SizeAlongValueAxis(ValueLabel.Box));
    ColumnLabels := ColumnLabels + [ColumnLabel];
    FIsKept[Index] := False;
  end;

  const Start = IfThen(FIsHorizontal, FBounds.Left, FBounds.Top);
  const Finish = IfThen(FIsHorizontal, FBounds.Right, FBounds.Bottom);
  for var ColumnLabel in TLabelColumn.Spread(ColumnLabels, Start, Finish, FSpacing) do
  begin
    FBoxes[ColumnLabel.Key] := MovedAlongValueAxis(FLabels[ColumnLabel.Key].Box, ColumnLabel.Center);
    FIsKept[ColumnLabel.Key] := True;
  end;
end;

function TValueLabelSpreader.AlongValueAxis(const Point: TPointF): Single;
begin
  if FIsHorizontal then
    Result := Point.X
  else
    Result := Point.Y;
end;

function TValueLabelSpreader.CenterAlongValueAxis(const Box: TRectF): Single;
begin
  Result := AlongValueAxis(Box.CenterPoint);
end;

function TValueLabelSpreader.SizeAlongValueAxis(const Box: TRectF): Single;
begin
  if FIsHorizontal then
    Result := Box.Width
  else
    Result := Box.Height;
end;

function TValueLabelSpreader.MovedAlongValueAxis(const Box: TRectF; const Center: Single): TRectF;
begin
  const Distance = Center - CenterAlongValueAxis(Box);

  Result := Box;
  if FIsHorizontal then
    Result.Offset(Distance, 0)
  else
    Result.Offset(0, Distance);
end;

constructor TValueAxisEngine.Create(const Plot: TChartPlot);
begin
  inherited Create;
  FPlot := Plot;
end;

function TValueAxisEngine.Compute(const AxisLength, LabelPitch: Single): TValueAxisRange;
begin
  ValidateSeriesValues;

  const IsStackedProportions = (FPlot.Kind = TChartKind.StackedBar) and (FPlot.StackMode = TStackMode.Proportions);
  if IsStackedProportions then
    Exit(ComputeProportionalRange);

  if FPlot.YAxis.IsLogarithmic then
    Exit(ComputeLogarithmicRange);

  const RawRange = ComputeRawValueRange;
  Result.DataRange := RawRange;
  const HeadroomRange = ApplyHeadroom(RawRange);
  const AutomaticRange = HeadroomRange.WithOffsets(FPlot.YAxis);
  const FinalRange = AutomaticRange.WithOverrides(FPlot.YAxis);

  if FPlot.YAxis.HasManualBreaks then
  begin
    Result.Min := FinalRange.Min;
    Result.Max := FinalRange.Max;
    Result.Breaks := FPlot.YAxis.Breaks;
  end
  else
  begin
    const TargetCount = TAxisScale.FittingTargetCount(FinalRange, FPlot.YAxis, AxisLength, LabelPitch);
    const NiceRange = TAxisScale.NiceAxisRange(FinalRange, FPlot.YAxis, TargetCount);
    Result.Min := NiceRange.Range.Min;
    Result.Max := NiceRange.Range.Max;
    Result.Breaks := NiceRange.Breaks;
  end;

  Result.BreakLabels := BuildValueBreakLabels(Result.Breaks);
end;

function TValueAxisEngine.BuildValueBreakLabels(const Breaks: TArray<Double>): TArray<string>;
begin
  { DateMode is meaningful only for a continuous X axis (4.16); the value axis
    ignores it, so the labels here are always plain numeric ones. }
  var Options := FPlot.YAxis;
  Options.DateMode := TAxisDateMode.None;
  Result := TAxisScale.BuildLabels(Breaks, Options);
end;

procedure TValueAxisEngine.ValidateSeriesValues;
begin
  const UsesEndValues = TChartKindTraits.HasEndValues(FPlot.Kind);
  for var CurrentSeries in FPlot.Series do
  begin
    const HasNoValues = (Length(CurrentSeries.Values) = 0);
    if HasNoValues then
      raise EChart4DException.CreateFmt(SSeriesHasNoValues, [CurrentSeries.Name]);

    ValidateValueArray(CurrentSeries.Name, CurrentSeries.Values);

    if UsesEndValues or CurrentSeries.IsRangeBand then
      ValidateValueArray(CurrentSeries.Name, CurrentSeries.EndValues);
  end;
end;

procedure TValueAxisEngine.ValidateValueArray(const SeriesName: string; const Values: TArray<Double>);
begin
  for var Index := 0 to High(Values) do
  begin
    if IsNaN(Values[Index]) then
      raise EChart4DException.CreateFmt(SSeriesValueIsNaN, [SeriesName, Index]);
  end;
end;

procedure TValueAxisEngine.ValidateLogAxisValueArray(const Values: TArray<Double>);
begin
  for var Value in Values do
  begin
    if Value <= 0 then
      raise EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Value]);
  end;
end;

procedure TValueAxisEngine.ValidateLogAxisValues;
begin
  ValidateLogAxisOverride(FPlot.YAxis.MinValue);
  ValidateLogAxisOverride(FPlot.YAxis.MaxValue);

  const HasEndValues = TChartKindTraits.HasEndValues(FPlot.Kind);
  for var CurrentSeries in FPlot.Series do
  begin
    ValidateLogAxisValueArray(CurrentSeries.Values);

    if HasEndValues then
      ValidateLogAxisValueArray(CurrentSeries.EndValues);
  end;
end;

procedure TValueAxisEngine.ValidateLogAxisOverride(const Value: Double);
begin
  const HasOverride = not IsNaN(Value);
  if HasOverride and (Value <= 0) then
    raise EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Value]);
end;

procedure TValueAxisEngine.ValidateLogAxisRange(const Range: TValueRange);
begin
  const HasNonPositiveMin = (Range.Min <= 0);
  if HasNonPositiveMin then
    raise EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Range.Min]);
end;

function TValueAxisEngine.ComputeLogAxisDataRange: TValueRange;
begin
  const HasEndValues = TChartKindTraits.HasEndValues(FPlot.Kind);

  Result := TValueRange.Empty;
  for var CurrentSeries in FPlot.Series do
  begin
    Result.Extend(CurrentSeries.Values);

    if HasEndValues then
      Result.Extend(CurrentSeries.EndValues);
  end;
end;

function TValueAxisEngine.ComputeLogarithmicRange: TValueAxisRange;
begin
  const LogBase = FPlot.YAxis.LogBase;
  const HasInvalidLogBase = (LogBase <= 1);
  if HasInvalidLogBase then
    raise EChart4DException.CreateFmt(SLogBaseMustExceedOne, [LogBase]);

  ValidateLogAxisValues;

  const RawRange = ComputeLogAxisDataRange;
  Result.DataRange := RawRange;
  const Epsilon = 1E-9;
  const MinExponent: Integer = Floor(LogN(LogBase, RawRange.Min) + Epsilon);
  const MaxExponent: Integer = Ceil(LogN(LogBase, RawRange.Max) - Epsilon);

  const SnappedRange = TValueRange.Create(Power(LogBase, MinExponent), Power(LogBase, MaxExponent));

  const OffsetRange = SnappedRange.WithOffsets(FPlot.YAxis);
  const FinalRange = OffsetRange.WithOverrides(FPlot.YAxis);
  ValidateLogAxisRange(FinalRange);

  Result.Min := FinalRange.Min;
  Result.Max := FinalRange.Max;

  if FPlot.YAxis.HasManualBreaks then
    Result.Breaks := FPlot.YAxis.Breaks
  else
    Result.Breaks := TAxisScale.LogBreaks(FinalRange.Min, FinalRange.Max, LogBase);

  Result.BreakLabels := BuildValueBreakLabels(Result.Breaks);
end;

function TValueAxisEngine.ComputeProportionalRange: TValueAxisRange;
begin
  if FPlot.YAxis.HasManualBreaks then
  begin
    Result.Breaks := FPlot.YAxis.Breaks;
    Result.BreakLabels := BuildValueBreakLabels(Result.Breaks);
  end
  else
  begin
    Result.Breaks := [0, 0.25, 0.5, 0.75, 1];
    Result.BreakLabels := BuildPercentageLabels(Result.Breaks);
  end;

  const FullRange = TValueRange.Create(0, 1);
  Result.DataRange := FullRange;
  const AutomaticRange = FullRange.WithOffsets(FPlot.YAxis);
  const ProportionRange = AutomaticRange.WithOverrides(FPlot.YAxis);
  Result.Min := ProportionRange.Min;
  Result.Max := ProportionRange.Max;
end;

function TValueAxisEngine.BuildPercentageLabels(const Breaks: TArray<Double>): TArray<string>;
begin
  if FPlot.YAxis.HasManualLabels then
    Exit(FPlot.YAxis.BreakLabels);

  SetLength(Result, Length(Breaks));
  for var Index := 0 to High(Breaks) do
  begin
    Result[Index] := TAxisScale.FormatPercentage(Breaks[Index], FPlot.YAxis);
  end;
end;

function TValueAxisEngine.ComputeRawValueRange: TValueRange;
begin
  if FPlot.Kind = TChartKind.StackedBar then
    Result := ComputeStackedValueRange
  else if TChartKindTraits.HasEndValues(FPlot.Kind) then
    Result := ComputeDumbbellValueRange
  else
    Result := ComputeSimpleValueRange;

  if TChartKindTraits.IncludesZeroBaseline(FPlot.Kind) then
    Result.Extend(0);
end;

function TValueAxisEngine.ComputeSimpleValueRange: TValueRange;
begin
  Result := TValueRange.Empty;
  for var CurrentSeries in FPlot.Series do
  begin
    Result.Extend(CurrentSeries.Values);

    if CurrentSeries.IsRangeBand then
      Result.Extend(CurrentSeries.EndValues);
  end;
end;

function TValueAxisEngine.ComputeStackedValueRange: TValueRange;
begin
  Result := TValueRange.Empty;

  for var CategoryIndex := 0 to High(FPlot.Categories) do
  begin
    var PositiveSum: Double := 0.0;
    var NegativeSum: Double := 0.0;
    for var CurrentSeries in FPlot.Series do
    begin
      const Value = CurrentSeries.Values[CategoryIndex];
      if Value >= 0 then
        PositiveSum := PositiveSum + Value
      else
        NegativeSum := NegativeSum + Value;
    end;

    Result.Extend(PositiveSum);
    Result.Extend(NegativeSum);
  end;
end;

function TValueAxisEngine.ComputeDumbbellValueRange: TValueRange;
begin
  const DumbbellSeries = FPlot.Series[0];

  Result := TValueRange.Empty;
  Result.Extend(DumbbellSeries.Values);
  Result.Extend(DumbbellSeries.EndValues);
end;

function TValueAxisEngine.ApplyHeadroom(const Range: TValueRange): TValueRange;
begin
  Result := Range;
  const Headroom = 0.04 * Range.Span;

  Result.Max := Range.Max + Headroom;

  const MinIsAutomatic = IsNaN(FPlot.YAxis.MinValue);
  const ShouldExtendBelow = TChartKindTraits.MarksPositionNotBaseline(FPlot.Kind) and MinIsAutomatic;
  if ShouldExtendBelow then
    Result.Min := Range.Min - Headroom;
end;

constructor TLegendEngine.Create(const Plot: TChartPlot; const Canvas: IChartCanvas; const Style: TChartStyle);
begin
  inherited Create;
  FPlot := Plot;
  FCanvas := Canvas;
  FStyle := Style;
end;

function TLegendEngine.BuildItems: TArray<TLegendItem>;
begin
  var Items: TArray<TLegendItem>;
  if TChartKindTraits.IsCircular(FPlot.Kind) then
    Items := BuildCategoryLegendItems
  else
    Items := BuildSeriesLegendItems;

  if FPlot.LegendReversed then
    Result := ReverseLegendItems(Items)
  else
    Result := Items;
end;

function TLegendEngine.BuildSeriesLegendItems: TArray<TLegendItem>;
begin
  const Totals = SeriesTotals;
  const GrandTotal = TChartArray.Sum(Totals);

  Result := [];
  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    const CurrentSeries = FPlot.Series[Index];
    const HasName = (CurrentSeries.Name <> '');
    if HasName then
    begin
      const LabelText = LegendLabelText(CurrentSeries.Name, Totals[Index], GrandTotal);
      Result := Result + [TLegendItem.Create(LabelText, FPlot.SeriesColor(Index))];
    end;
  end;
end;

/// <summary>
/// One item per category, valued from the single series a <c>Pie</c> or <c>Donut</c>
/// carries, which validation has already matched to the categories.
/// </summary>
function TLegendEngine.BuildCategoryLegendItems: TArray<TLegendItem>;
begin
  const Values = FPlot.Series[0].Values;
  const Total = TChartArray.Sum(Values);

  SetLength(Result, Length(FPlot.Categories));
  for var Index := 0 to High(FPlot.Categories) do
  begin
    const LabelText = LegendLabelText(FPlot.Categories[Index], Values[Index], Total);
    Result[Index] := TLegendItem.Create(LabelText, FPlot.CategoryColor(Index));
  end;
end;

function TLegendEngine.SeriesTotals: TArray<Double>;
begin
  SetLength(Result, FPlot.Series.Count);
  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    const SeriesValues = FPlot.Series[Index].Values;
    Result[Index] := TChartArray.Sum(SeriesValues);
  end;
end;

function TLegendEngine.LegendLabelText(const Name: string; const Value, Total: Double): string;
begin
  const ValueText = TAxisScale.FormatAxisValue(Value, FPlot.YAxis);
  const PercentageText = LegendPercentageText(Value, Total);

  case FPlot.LegendLabels of
    TLegendLabelMode.Name                   : Result := Name;
    TLegendLabelMode.Value                  : Result := ValueText;
    TLegendLabelMode.Percentage             : Result := PercentageText;
    TLegendLabelMode.NameAndValue           : Result := Format(LegendNameThenDetail, [Name, ValueText]);
    TLegendLabelMode.ValueAndName           : Result := Format(LegendDetailThenName, [ValueText, Name]);
    TLegendLabelMode.NameAndPercentage      : Result := Format(LegendNameThenDetail, [Name, PercentageText]);
    TLegendLabelMode.PercentageAndName      : Result := Format(LegendDetailThenName, [PercentageText, Name]);
    TLegendLabelMode.NameValueAndPercentage : Result := Format('%s (%s, %s)', [Name, ValueText, PercentageText]);
  else
    raise ENotSupportedException.CreateFmt('Unsupported legend label mode: %d', [Ord(FPlot.LegendLabels)]);
  end;
end;

/// <summary>
/// <c>Value</c>'s share of <c>Total</c>, with the decimals of <c>LegendLabelDecimals</c>
/// and the locale and thousand separator of <c>YAxis</c>. A zero total has no shares to
/// divide, so every entry then reads 0%.
/// </summary>
function TLegendEngine.LegendPercentageText(const Value, Total: Double): string;
begin
  var PercentageOptions := FPlot.YAxis;
  PercentageOptions.Decimals := FPlot.LegendLabelDecimals;

  var Proportion: Double := 0;
  const HasTotal = not SameValue(Total, 0);
  if HasTotal then
    Proportion := Value / Total;

  Result := TAxisScale.FormatPercentage(Proportion, PercentageOptions);
end;

function TLegendEngine.ReverseLegendItems(const Items: TArray<TLegendItem>): TArray<TLegendItem>;
begin
  Result := TChartArray.Reversed<TLegendItem>(Items);
end;

function TLegendEngine.ApplyLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
begin
  case FPlot.LegendPosition of
    TLegendPosition.Top    : Result := ApplyTopLegendLayout(ContentRect, Items);
    TLegendPosition.Bottom : Result := ApplyBottomLegendLayout(ContentRect, Items);
    TLegendPosition.Left   : Result := ApplyLeftLegendLayout(ContentRect, Items);
    TLegendPosition.Right  : Result := ApplyRightLegendLayout(ContentRect, Items);
  else
    Result := ContentRect;
  end;
end;

function TLegendEngine.ApplyTopLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
begin
  const LegendBottom = DrawHorizontalLegend(Items, ContentRect, ContentRect.Top);

  Result := ContentRect;
  Result.Top := LegendBottom + LegendGap;
end;

function TLegendEngine.ApplyBottomLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
begin
  const LegendHeight = MeasureHorizontalLegendHeight(Items, ContentRect.Width);
  const LegendTop = ContentRect.Bottom - LegendHeight;
  DrawHorizontalLegend(Items, ContentRect, LegendTop);

  Result := ContentRect;
  Result.Bottom := LegendTop - LegendGap;
end;

function TLegendEngine.ApplyLeftLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
begin
  const LegendWidth = MeasureVerticalLegendWidth(Items);
  DrawVerticalLegend(Items, ContentRect.Left, ContentRect.Top);

  Result := ContentRect;
  Result.Left := ContentRect.Left + LegendWidth + LegendGap;
end;

function TLegendEngine.ApplyRightLegendLayout(const ContentRect: TRectF; const Items: TArray<TLegendItem>): TRectF;
begin
  const LegendWidth = MeasureVerticalLegendWidth(Items);
  const LegendX = ContentRect.Right - LegendWidth;
  DrawVerticalLegend(Items, LegendX, ContentRect.Top);

  Result := ContentRect;
  Result.Right := LegendX - LegendGap;
end;

function TLegendEngine.ComputeLegendRows(const Items: TArray<TLegendItem>; const AvailableWidth: Single): TArray<TLegendRow>;
begin
  const SwatchSize = LegendSwatchSize;
  const SwatchTextGap = LegendSwatchTextGap;
  const ItemGap = LegendItemGap;
  const TextStyle = LegendTextStyle;

  var Rows: TArray<TLegendRow> := [];
  var RowStart := 0;
  var RowHeight := SwatchSize;
  var CursorX: Single := 0;

  for var Index := 0 to High(Items) do
  begin
    const TextSize = FCanvas.MeasureText(Items[Index].Name, TextStyle);
    const ItemWidth = SwatchSize + SwatchTextGap + TextSize.Width;

    const NeedsWrap = (CursorX > 0) and (CursorX + ItemWidth > AvailableWidth);
    if NeedsWrap then
    begin
      Rows := Rows + [TLegendRow.Create(RowStart, Index - 1, RowHeight)];
      RowStart := Index;
      CursorX := 0;
      RowHeight := SwatchSize;
    end;

    RowHeight := Max(RowHeight, TextSize.Height);
    CursorX := CursorX + ItemWidth + ItemGap;
  end;

  const HasItems = (Length(Items) > 0);
  if HasItems then
    Rows := Rows + [TLegendRow.Create(RowStart, High(Items), RowHeight)];

  Result := Rows;
end;

function TLegendEngine.DrawHorizontalLegend(const Items: TArray<TLegendItem>; const Bounds: TRectF; const StartY: Single): Single;
begin
  const Rows = ComputeLegendRows(Items, Bounds.Width);
  const RowSpacing = LegendRowSpacing;

  var CursorY := StartY;
  for var Row in Rows do
  begin
    DrawLegendRowItems(Items, Row, Bounds.Left, CursorY);
    CursorY := CursorY + Row.Height + RowSpacing;
  end;

  Result := CursorY - RowSpacing;
end;

procedure TLegendEngine.DrawLegendRowItems(const Items: TArray<TLegendItem>; const Row: TLegendRow; const StartX, RowY: Single);
begin
  const SwatchSize = LegendSwatchSize;
  const SwatchTextGap = LegendSwatchTextGap;
  const ItemGap = LegendItemGap;
  const TextStyle = LegendTextStyle;

  var CursorX := StartX;
  for var Index := Row.StartIndex to Row.EndIndex do
  begin
    DrawLegendItem(Items[Index], CursorX, RowY, SwatchSize, TextStyle);
    const TextSize = FCanvas.MeasureText(Items[Index].Name, TextStyle);
    CursorX := CursorX + SwatchSize + SwatchTextGap + TextSize.Width + ItemGap;
  end;
end;

function TLegendEngine.MeasureHorizontalLegendHeight(const Items: TArray<TLegendItem>; const AvailableWidth: Single): Single;
begin
  const Rows = ComputeLegendRows(Items, AvailableWidth);
  const RowSpacing = LegendRowSpacing;

  Result := 0;
  for var Row in Rows do
  begin
    Result := Result + Row.Height + RowSpacing;
  end;

  const HasRows = (Length(Rows) > 0);
  if HasRows then
    Result := Result - RowSpacing;
end;

function TLegendEngine.DrawVerticalLegend(const Items: TArray<TLegendItem>; const X, StartY: Single): Single;
begin
  const SwatchSize = LegendSwatchSize;
  const RowGap = LegendRowSpacing;
  const TextStyle = LegendTextStyle;

  var CursorY := StartY;
  for var Item in Items do
  begin
    DrawLegendItem(Item, X, CursorY, SwatchSize, TextStyle);
    const TextSize = FCanvas.MeasureText(Item.Name, TextStyle);
    const RowHeight = Max(SwatchSize, TextSize.Height);
    CursorY := CursorY + RowHeight + RowGap;
  end;

  Result := CursorY;
end;

function TLegendEngine.MeasureVerticalLegendWidth(const Items: TArray<TLegendItem>): Single;
begin
  const SwatchSize = LegendSwatchSize;
  const SwatchTextGap = LegendSwatchTextGap;
  const TextStyle = LegendTextStyle;

  Result := 0;
  for var Item in Items do
  begin
    const TextSize = FCanvas.MeasureText(Item.Name, TextStyle);
    Result := Max(Result, SwatchSize + SwatchTextGap + TextSize.Width);
  end;
end;

procedure TLegendEngine.DrawLegendItem(const Item: TLegendItem; const X, Y, SwatchSize: Single; const TextStyle: TChartTextStyle);
begin
  FCanvas.FillRect(TRectF.Create(X, Y, X + SwatchSize, Y + SwatchSize), Item.Color);
  FCanvas.DrawText(X + SwatchSize + LegendSwatchTextGap, Y, Item.Name, TextStyle, TTextAlignH.Left, TTextAlignV.Top);
end;

function TLegendEngine.LegendTextStyle: TChartTextStyle;
begin
  Result := TChartTextStyle.Create(FStyle.FontName, FStyle.LegendFontSize, False, FStyle.TextColor);
end;

function TLegendEngine.LegendSwatchSize: Single;
begin
  Result := 14 * FStyle.ScaleFactor;
end;

function TLegendEngine.LegendSwatchTextGap: Single;
begin
  Result := 6 * FStyle.ScaleFactor;
end;

function TLegendEngine.LegendItemGap: Single;
begin
  Result := 24 * FStyle.ScaleFactor;
end;

function TLegendEngine.LegendRowSpacing: Single;
begin
  Result := 6 * FStyle.ScaleFactor;
end;

function TLegendEngine.LegendGap: Single;
begin
  Result := 12 * FStyle.ScaleFactor;
end;

constructor TChartArrowPainter.Create(const Canvas: IChartCanvas; const ScaleFactor: Single);
begin
  inherited Create;
  FCanvas := Canvas;
  FScaleFactor := ScaleFactor;
end;

procedure TChartArrowPainter.Draw(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor;
                                  const Width: Single; const Dashed: Boolean);
begin
  DrawShaft(StartPoint, EndPoint, Color, Width, Dashed);
  DrawHead(StartPoint, EndPoint, Color);
end;

function TChartArrowPainter.HeadLength: Single;
begin
  Result := 10 * FScaleFactor;
end;

function TChartArrowPainter.HeadAngle: Single;
begin
  Result := DegToRad(25);
end;

function TChartArrowPainter.HeadDepth: Single;
begin
  Result := HeadLength * Cos(HeadAngle);
end;

procedure TChartArrowPainter.DrawShaft(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor;
                                       const Width: Single; const Dashed: Boolean);
begin
  const DeltaX = EndPoint.X - StartPoint.X;
  const DeltaY = EndPoint.Y - StartPoint.Y;
  const Distance = Sqrt(Sqr(DeltaX) + Sqr(DeltaY));

  const HeadCoversTheWholeArrow = (Distance <= HeadDepth);
  if HeadCoversTheWholeArrow then
    Exit;

  const ShaftFraction = (Distance - HeadDepth) / Distance;
  const ShaftEndX = StartPoint.X + DeltaX * ShaftFraction;
  const ShaftEndY = StartPoint.Y + DeltaY * ShaftFraction;

  FCanvas.DrawLine(StartPoint.X, StartPoint.Y, ShaftEndX, ShaftEndY, Color, Width, Dashed);
end;

procedure TChartArrowPainter.DrawHead(const StartPoint, EndPoint: TPointF; const Color: TAlphaColor);
begin
  const ArrowLength = HeadLength;
  const ArrowAngle = HeadAngle;
  const LineAngle = ArcTan2(EndPoint.Y - StartPoint.Y, EndPoint.X - StartPoint.X);

  const LeftWing = TPointF.Create(
    EndPoint.X - ArrowLength * Cos(LineAngle - ArrowAngle),
    EndPoint.Y - ArrowLength * Sin(LineAngle - ArrowAngle));
  const RightWing = TPointF.Create(
    EndPoint.X - ArrowLength * Cos(LineAngle + ArrowAngle),
    EndPoint.Y - ArrowLength * Sin(LineAngle + ArrowAngle));

  FCanvas.FillPolygon([EndPoint, LeftWing, RightWing], Color);
end;

function TChartCoordinateMapping.MapValue(const Value: Double): Single;
begin
  if not IsLogarithmic then
    Exit(ValueMapper.Map(Value));

  const HasNoLogSpaceValue = (Value <= 0);
  if HasNoLogSpaceValue then
    Exit(ValueMapper.Map(ValueMapper.DataMin));

  const LogValue = LogN(LogBase, Value);
  Result := ValueMapper.Map(LogValue);
end;

function TChartCoordinateMapping.MapX(const Value: Double): Single;
begin
  Result := XMapper.Map(Value);
end;

function TChartCoordinateMapping.CategoryCenter(const Index: Integer): Single;
begin
  Result := CategoryBandPixel(Index);
end;

function TChartCoordinateMapping.CategoryAxisPixel(const Coordinate: Double): Single;
begin
  if IsContinuousX then
    Result := MapX(Coordinate)
  else
    Result := CategoryBandPixel(Coordinate);
end;

function TChartCoordinateMapping.CategoryBandPixel(const Coordinate: Double): Single;
begin
  Result := CategoryStart + (Coordinate + 0.5) * CategoryBand;
end;

function TChartCoordinateMapping.CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;
begin
  const ValuePixel = MapValue(Value);
  if IsHorizontal then
    Result := TPointF.Create(ValuePixel, CategoryPixel)
  else
    Result := TPointF.Create(CategoryPixel, ValuePixel);
end;

function TChartCoordinateMapping.PointAt(const X, Y: Double): TPointF;
begin
  const CategoryPixel = CategoryAxisPixel(X);
  Result := CategoryValuePoint(CategoryPixel, Y);
end;

constructor TChartCoordinates.Create(const Mapping: TChartCoordinateMapping);
begin
  inherited Create;
  FMapping := Mapping;
  FIsLaidOut := True;
end;

constructor TChartCoordinates.CreateNotLaidOut;
begin
  inherited Create;
  FIsLaidOut := False;
end;

function TChartCoordinates.XToPixel(const X: Double): Single;
begin
  GuardLaidOut;
  Result := FMapping.CategoryAxisPixel(X);
end;

function TChartCoordinates.YToPixel(const Y: Double): Single;
begin
  GuardLaidOut;
  Result := FMapping.MapValue(Y);
end;

function TChartCoordinates.PointAt(const X, Y: Double): TPointF;
begin
  GuardLaidOut;
  Result := FMapping.PointAt(X, Y);
end;

procedure TChartCoordinates.GuardLaidOut;
begin
  if not FIsLaidOut then
    raise EChart4DException.Create(SCoordinatesNotLaidOut);
end;

constructor TChartGeometry.Create(const Plot: TChartPlot; const CategoryCount: Integer);
begin
  inherited Create;
  FPlot := Plot;
  FCategoryCount := CategoryCount;
  FMapping.IsHorizontal := (Plot.Orientation = TChartOrientation.Horizontal);
  FMapping.IsContinuousX := TChartKindTraits.UsesContinuousX(Plot.Kind);
  FMapping.IsLogarithmic := Plot.YAxis.IsLogarithmic;
  FMapping.LogBase := Plot.YAxis.LogBase;
end;

procedure TChartGeometry.Build(const PlotBounds: TRectF; const ValueRange, XRange: TValueRange);
begin
  FPlotBounds := PlotBounds;

  BuildValueMapper(ValueRange);
  if FMapping.IsContinuousX then
    BuildXMapper(XRange)
  else
    BuildCategoryMapper;
end;

procedure TChartGeometry.BuildValueMapper(const ValueRange: TValueRange);
begin
  var MapperRange := ValueRange;
  if FMapping.IsLogarithmic then
    MapperRange := TValueRange.Create(LogN(FMapping.LogBase, ValueRange.Min),
                                      LogN(FMapping.LogBase, ValueRange.Max));

  if FMapping.IsHorizontal then
    FMapping.ValueMapper := TLinearMapper.Create(MapperRange.Min, MapperRange.Max,
                                                 FPlotBounds.Left, FPlotBounds.Right, False)
  else
    FMapping.ValueMapper := TLinearMapper.Create(MapperRange.Min, MapperRange.Max,
                                                 FPlotBounds.Top, FPlotBounds.Bottom, True);
end;

procedure TChartGeometry.BuildCategoryMapper;
begin
  var CategoryAxisLength: Single;
  if FMapping.IsHorizontal then
  begin
    FMapping.CategoryStart := FPlotBounds.Top;
    CategoryAxisLength := FPlotBounds.Height;
  end
  else
  begin
    FMapping.CategoryStart := FPlotBounds.Left;
    CategoryAxisLength := FPlotBounds.Width;
  end;

  const HasCategories = (FCategoryCount > 0);
  if HasCategories then
    FMapping.CategoryBand := CategoryAxisLength / FCategoryCount
  else
    FMapping.CategoryBand := 0;
end;

procedure TChartGeometry.BuildXMapper(const XRange: TValueRange);
begin
  if FMapping.IsHorizontal then
    FMapping.XMapper := TLinearMapper.Create(XRange.Min, XRange.Max, FPlotBounds.Top, FPlotBounds.Bottom, False)
  else
    FMapping.XMapper := TLinearMapper.Create(XRange.Min, XRange.Max, FPlotBounds.Left, FPlotBounds.Right, False);
end;

function TChartGeometry.MapValue(const Value: Double): Single;
begin
  Result := FMapping.MapValue(Value);
end;

function TChartGeometry.MapX(const Value: Double): Single;
begin
  Result := FMapping.MapX(Value);
end;

function TChartGeometry.CategoryCenter(const Index: Integer): Single;
begin
  Result := FMapping.CategoryCenter(Index);
end;

function TChartGeometry.CategoryAxisPixel(const Coordinate: Double): Single;
begin
  Result := FMapping.CategoryAxisPixel(Coordinate);
end;

function TChartGeometry.CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;
begin
  Result := FMapping.CategoryValuePoint(CategoryPixel, Value);
end;

function TChartGeometry.XYPoint(const X, Y: Double): TPointF;
begin
  const XPixel = FMapping.MapX(X);
  Result := FMapping.CategoryValuePoint(XPixel, Y);
end;

function TChartGeometry.OffsetAlongValueAxis(const Point: TPointF; const Amount: Single): TPointF;
begin
  if FMapping.IsHorizontal then
    Result := TPointF.Create(Point.X + Amount, Point.Y)
  else
    Result := TPointF.Create(Point.X, Point.Y + Amount);
end;

function TChartGeometry.BarBounds(const CategoryPixel, BarWidth, ValuePixel, BaselinePixel: Single): TRectF;
begin
  const LowPixel = Min(ValuePixel, BaselinePixel);
  const HighPixel = Max(ValuePixel, BaselinePixel);

  if FMapping.IsHorizontal then
    Result := TRectF.Create(LowPixel, CategoryPixel - BarWidth / 2, HighPixel, CategoryPixel + BarWidth / 2)
  else
    Result := TRectF.Create(CategoryPixel - BarWidth / 2, LowPixel, CategoryPixel + BarWidth / 2, HighPixel);
end;

function TChartGeometry.CategoryBarWidth: Single;
begin
  Result := 0.7 * FMapping.CategoryBand;
end;

class function TChartGeometry.EffectiveXValues(const Series: TChartSeries): TArray<Double>;
begin
  const HasExplicitX = (Length(Series.XValues) > 0);
  if HasExplicitX then
    Exit(Series.XValues);

  SetLength(Result, Length(Series.Values));
  for var Index := 0 to High(Result) do
  begin
    Result[Index] := Index;
  end;
end;

function TChartGeometry.SeriesPoints(const Series: TChartSeries; const Values: TArray<Double>): TArray<TPointF>;
begin
  const XValues = EffectiveXValues(Series);
  SetLength(Result, Length(Values));
  for var Index := 0 to High(Values) do
  begin
    Result[Index] := XYPoint(XValues[Index], Values[Index]);
  end;
end;

function TChartGeometry.SeriesLinePoints(const Series: TChartSeries): TArray<TPointF>;
begin
  Result := SeriesPoints(Series, Series.Values);
end;

function TChartGeometry.SeriesHighPoints(const Series: TChartSeries): TArray<TPointF>;
begin
  Result := SeriesPoints(Series, Series.EndValues);
end;

function TChartGeometry.AreaPolygonPoints(const LinePoints: TArray<TPointF>;
                                          const BaselinePixel: Single): TArray<TPointF>;
begin
  const LastPoint = LinePoints[High(LinePoints)];
  const FirstPoint = LinePoints[0];

  var Closing: TArray<TPointF>;
  if FMapping.IsHorizontal then
    Closing := [TPointF.Create(BaselinePixel, LastPoint.Y), TPointF.Create(BaselinePixel, FirstPoint.Y)]
  else
    Closing := [TPointF.Create(LastPoint.X, BaselinePixel), TPointF.Create(FirstPoint.X, BaselinePixel)];

  Result := LinePoints + Closing;
end;

class function TChartGeometry.BandPolygonPoints(const LowPoints, HighPoints: TArray<TPointF>): TArray<TPointF>;
begin
  Result := LowPoints + TChartArray.Reversed<TPointF>(HighPoints);
end;

constructor TChartSeriesRenderer.Create(const Context: TChartDrawContext);
begin
  inherited Create;
  FPlot := Context.Plot;
  FCanvas := Context.Canvas;
  Supports(FCanvas, IChartPartCanvas, FPartCanvas);
  FStyle := Context.Style;
  FGeometry := Context.Geometry;
  FHitMap := Context.HitMap;
  FArrows := Context.Arrows;
  FLabelClampBounds := Context.LabelClampBounds;
  FXPointLabelOptions := Context.XPointLabelOptions;
end;

procedure TChartSeriesRenderer.BeginPart(const Part: TChartPart);
begin
  if Assigned(FPartCanvas) then
    FPartCanvas.BeginPart(Part);
end;

procedure TChartSeriesRenderer.EndPart;
begin
  if Assigned(FPartCanvas) then
    FPartCanvas.EndPart;
end;

class function TChartSeriesRenderer.CreateFor(const Context: TChartDrawContext): TChartSeriesRenderer;
begin
  case Context.Plot.Kind of
    TChartKind.Line       : Result := TLineSeriesRenderer.Create(Context);
    TChartKind.Area       : Result := TAreaSeriesRenderer.Create(Context);
    TChartKind.Scatter    : Result := TScatterSeriesRenderer.Create(Context);
    TChartKind.DotPlot    : Result := TDotPlotSeriesRenderer.Create(Context);
    TChartKind.Bar        : Result := TBarSeriesRenderer.Create(Context);
    TChartKind.Histogram  : Result := THistogramSeriesRenderer.Create(Context);
    TChartKind.GroupedBar : Result := TGroupedBarSeriesRenderer.Create(Context);
    TChartKind.StackedBar : Result := TStackedBarSeriesRenderer.Create(Context);
    TChartKind.Dumbbell   : Result := TDumbbellSeriesRenderer.Create(Context);
    TChartKind.Range      : Result := TRangeSeriesRenderer.Create(Context);
    TChartKind.Arrow      : Result := TArrowSeriesRenderer.Create(Context);
    TChartKind.Pie,
    TChartKind.Donut      : Result := TCircularSeriesRenderer.Create(Context);
  else
    raise ENotSupportedException.CreateFmt('Unsupported chart kind: %d', [Ord(Context.Plot.Kind)]);
  end;
end;

function TChartSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  Result := [];
end;

function TChartSeriesRenderer.CategoryLabel(const Index: Integer): string;
begin
  Result := FPlot.Categories[Index];
end;

function TChartSeriesRenderer.ContinuousPointLabel(const XValue: Double): string;
begin
  if FXPointLabelOptions.IsDateAxis then
    Result := TAxisScale.FormatDatePoint(XValue, FXPointLabelOptions.DateMode, FXPointLabelOptions.LocaleName)
  else
    Result := TAxisScale.FormatAxisValue(XValue, FXPointLabelOptions);
end;

function TChartSeriesRenderer.AcrossSeriesDirection: TPointF;
begin
  if FGeometry.IsHorizontal then
    Result := TPointF.Create(1, 0)
  else
    Result := TPointF.Create(0, -1);
end;

function TChartSeriesRenderer.AlongCategoriesDirection: TPointF;
begin
  if FGeometry.IsHorizontal then
    Result := TPointF.Create(0, 1)
  else
    Result := TPointF.Create(1, 0);
end;

function TChartSeriesRenderer.AwayAlongValueAxis(const FromPixel, ToPixel: Single): TPointF;
begin
  const AwaySign = Sign(ToPixel - FromPixel);
  if AwaySign = 0 then
    Result := AcrossSeriesDirection
  else
    Result := FGeometry.OffsetAlongValueAxis(TPointF.Zero, AwaySign);
end;

function TChartSeriesRenderer.BarLabelCandidate(const CategoryPixel, ValuePixel, StartPixel, BaselinePixel, BarWidth: Single;
                                                const Value: Double; const Color: TAlphaColor): TValueLabelCandidate;
begin
  if FGeometry.IsHorizontal then
    Result.MarkPoint := TPointF.Create(ValuePixel, CategoryPixel)
  else
    Result.MarkPoint := TPointF.Create(CategoryPixel, ValuePixel);

  const PastTheEnd = AwayAlongValueAxis(BaselinePixel, ValuePixel);
  Result.Directions := BarLabelDirections(PastTheEnd);
  Result.Value := Value;
  Result.Color := Color;

  const IsInside = (FPlot.BarValueLabelPosition = TBarValueLabelPosition.Inside);
  if IsInside then
  begin
    Result.Room := Abs(ValuePixel - StartPixel);
    Result.RoomAcross := BarWidth;
  end
  else
  begin
    Result.Room := UnlimitedLabelRoom;
    Result.RoomAcross := UnlimitedLabelRoom;
  end;
end;

function TChartSeriesRenderer.BarLabelDirections(const PastTheEnd: TPointF): TArray<TPointF>;
begin
  case FPlot.BarValueLabelPosition of
    TBarValueLabelPosition.Auto    : Result := [PastTheEnd, -PastTheEnd];
    TBarValueLabelPosition.Inside  : Result := [-PastTheEnd, PastTheEnd];
    TBarValueLabelPosition.Outside : Result := [PastTheEnd];
  else
    raise ENotSupportedException.CreateFmt('Unsupported bar value label position: %d',
                                           [Ord(FPlot.BarValueLabelPosition)]);
  end;
end;

function TChartSeriesRenderer.IsAcross(const Neighbour, Point: TPointF): Boolean;
begin
  const Across = AcrossSeriesDirection;
  Result := ((Neighbour.X - Point.X) * Across.X + (Neighbour.Y - Point.Y) * Across.Y) > 0;
end;

function TChartSeriesRenderer.PointLabelGroup(const Points: TArray<TPointF>; const Values: TArray<Double>;
                                              const IsConnected: Boolean;
                                              const Color: TAlphaColor): TArray<TValueLabelCandidate>;
begin
  const Across = AcrossSeriesDirection;
  const Along = AlongCategoriesDirection;
  const HasLineEnds = IsConnected and (Length(Points) > 1);

  SetLength(Result, Length(Points));
  for var Index := 0 to High(Points) do
  begin
    Result[Index].MarkPoint := Points[Index];
    Result[Index].Value := Values[Index];
    Result[Index].Room := UnlimitedLabelRoom;
    Result[Index].RoomAcross := UnlimitedLabelRoom;
    Result[Index].Color := Color;

    const IsFirstEnd = HasLineEnds and (Index = 0);
    const IsLastEnd = HasLineEnds and (Index = High(Points));
    const IsValley = HasLineEnds and not IsFirstEnd and not IsLastEnd and
                     IsAcross(Points[Index - 1], Points[Index]) and IsAcross(Points[Index + 1], Points[Index]);
    if IsFirstEnd then
      Result[Index].Directions := [-Along, Across, -Across]
    else if IsLastEnd then
      Result[Index].Directions := [Along, Across, -Across]
    else if IsValley then
      Result[Index].Directions := [-Across, Across]
    else
      Result[Index].Directions := [Across, -Across];
  end;
end;

function TChartSeriesRenderer.PairedEndGroups(const Series: TChartSeries;
                                              const StartColor, EndColor: TAlphaColor): TArray<TArray<TValueLabelCandidate>>;
begin
  var StartGroup: TArray<TValueLabelCandidate>;
  var EndGroup: TArray<TValueLabelCandidate>;
  SetLength(StartGroup, Length(Series.Values));
  SetLength(EndGroup, Length(Series.Values));

  for var Index := 0 to High(Series.Values) do
  begin
    const CategoryPixel = FGeometry.CategoryCenter(Index);
    const StartValue = Series.Values[Index];
    const EndValue = Series.EndValues[Index];
    const StartPixel = FGeometry.MapValue(StartValue);
    const EndPixel = FGeometry.MapValue(EndValue);

    StartGroup[Index].MarkPoint := FGeometry.CategoryValuePoint(CategoryPixel, StartValue);
    StartGroup[Index].Directions := [AwayAlongValueAxis(EndPixel, StartPixel)];
    StartGroup[Index].Value := StartValue;
    StartGroup[Index].Room := UnlimitedLabelRoom;
    StartGroup[Index].RoomAcross := UnlimitedLabelRoom;
    StartGroup[Index].Color := StartColor;

    EndGroup[Index].MarkPoint := FGeometry.CategoryValuePoint(CategoryPixel, EndValue);
    EndGroup[Index].Directions := [AwayAlongValueAxis(StartPixel, EndPixel)];
    EndGroup[Index].Value := EndValue;
    EndGroup[Index].Room := UnlimitedLabelRoom;
    EndGroup[Index].RoomAcross := UnlimitedLabelRoom;
    EndGroup[Index].Color := EndColor;
  end;

  Result := [StartGroup, EndGroup];
end;

procedure TChartSeriesRenderer.DrawBarBorder(const Bounds: TRectF; const Edges: TChartBorderEdges);
begin
  const HasBorder = (FStyle.MarkBorderWidth > 0);
  if HasBorder then
    TChartBorderPainter.DrawInside(FCanvas, Bounds, Edges, FStyle.MarkBorderColor);
end;

procedure TChartSeriesRenderer.DrawUniformBarBorder(const Bounds: TRectF);
begin
  const Edges = TChartBorderEdges.Uniform(FStyle.MarkBorderWidth);
  DrawBarBorder(Bounds, Edges);
end;

procedure TChartSeriesRenderer.DrawBar(const SeriesIndex, CategoryIndex: Integer; const SeriesName: string;
                                       const CategoryPixel: Single; const Value: Double; const Color: TAlphaColor;
                                       const BarWidth: Single);
begin
  const BaselinePixel = FGeometry.MapValue(0);
  const Bounds = FGeometry.BarBounds(CategoryPixel, BarWidth, FGeometry.MapValue(Value), BaselinePixel);
  FCanvas.FillRect(Bounds, Color);
  DrawUniformBarBorder(Bounds);

  const AnchorPoint = FGeometry.CategoryValuePoint(CategoryPixel, Value);
  const Info = TChartHitMap.BuildInfo(SeriesIndex, CategoryIndex, SeriesName, CategoryLabel(CategoryIndex),
                                      Value, AnchorPoint, Color);
  FHitMap.AddRect(Bounds, Info);
end;

procedure TChartSeriesRenderer.DrawSingleSeriesBars(const BarWidth: Single);
begin
  const BarSeries = FPlot.Series[0];
  const Color = FPlot.SeriesColor(0);

  for var Index := 0 to High(BarSeries.Values) do
  begin
    DrawBar(0, Index, BarSeries.Name, FGeometry.CategoryCenter(Index), BarSeries.Values[Index], Color, BarWidth);
  end;
end;

function TChartSeriesRenderer.SingleSeriesBarGroups(const BarWidth: Single): TArray<TArray<TValueLabelCandidate>>;
begin
  const BarSeries = FPlot.Series[0];
  const BaselinePixel = FGeometry.MapValue(0);
  const Color = FPlot.SeriesColor(0);

  var Group: TArray<TValueLabelCandidate>;
  SetLength(Group, Length(BarSeries.Values));
  for var Index := 0 to High(BarSeries.Values) do
  begin
    const ValuePixel = FGeometry.MapValue(BarSeries.Values[Index]);
    Group[Index] := BarLabelCandidate(FGeometry.CategoryCenter(Index), ValuePixel, BaselinePixel, BaselinePixel,
                                      BarWidth, BarSeries.Values[Index], Color);
  end;

  Result := [Group];
end;

procedure TXYSeriesRenderer.AddPointHitTargets(const SeriesIndex: Integer; const Series: TChartSeries;
                                               const Points: TArray<TPointF>; const Color: TAlphaColor);
begin
  const XValues = TChartGeometry.EffectiveXValues(Series);
  for var Index := 0 to High(Points) do
  begin
    const Info = TChartHitMap.BuildInfo(SeriesIndex, Index, Series.Name, ContinuousPointLabel(XValues[Index]),
                                        Series.Values[Index], Points[Index], Color);
    FHitMap.AddCircle(Points[Index], Info);
  end;
end;

function TXYSeriesRenderer.ConnectsPoints: Boolean;
begin
  Result := True;
end;

/// <summary>
/// One label group per ordinary series. A range band draws no marks of its own, so it
/// contributes no value-label candidates either.
/// </summary>
function TXYSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  Result := [];
  for var SeriesIndex := 0 to FPlot.Series.Count - 1 do
  begin
    const CurrentSeries = FPlot.Series[SeriesIndex];
    if CurrentSeries.IsRangeBand then
      Continue;

    const Points = FGeometry.SeriesLinePoints(CurrentSeries);
    const Color = FPlot.SeriesColor(SeriesIndex);
    Result := Result + [PointLabelGroup(Points, CurrentSeries.Values, ConnectsPoints, Color)];
  end;
end;

/// <summary>
/// Draws every series. Range bands go first, in a pass of their own, so that a shaded band
/// always ends up behind every line rather than on top of the ones that happen to be
/// declared before it.
/// </summary>
procedure TLineAreaSeriesRenderer.Draw;
begin
  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    const CurrentSeries = FPlot.Series[Index];
    if CurrentSeries.IsRangeBand then
      DrawRangeBand(Index, CurrentSeries, FPlot.SeriesColor(Index));
  end;

  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    const CurrentSeries = FPlot.Series[Index];
    if not CurrentSeries.IsRangeBand then
      DrawMark(Index, CurrentSeries, FPlot.SeriesColor(Index));
  end;
end;

procedure TLineAreaSeriesRenderer.DrawRangeBand(const SeriesIndex: Integer; const Series: TChartSeries;
                                                const Color: TAlphaColor);
begin
  const LowPoints = FGeometry.SeriesLinePoints(Series);
  const HasPoints = (Length(LowPoints) > 0);
  if not HasPoints then
    Exit;

  const HighPoints = FGeometry.SeriesHighPoints(Series);
  FCanvas.FillPolygon(TChartGeometry.BandPolygonPoints(LowPoints, HighPoints), Color);

  const XValues = TChartGeometry.EffectiveXValues(Series);
  for var Index := 0 to High(LowPoints) do
  begin
    const PointLabel = ContinuousPointLabel(XValues[Index]);

    const LowInfo = TChartHitMap.BuildInfo(SeriesIndex, Index, Series.Name, PointLabel,
                                           Series.Values[Index], LowPoints[Index], Color);
    FHitMap.AddCircle(LowPoints[Index], LowInfo);

    const HighInfo = TChartHitMap.BuildInfo(SeriesIndex, Index, Series.Name, PointLabel,
                                            Series.EndValues[Index], HighPoints[Index], Color);
    FHitMap.AddCircle(HighPoints[Index], HighInfo);
  end;
end;

procedure TLineSeriesRenderer.DrawMark(const SeriesIndex: Integer; const Series: TChartSeries;
                                       const Color: TAlphaColor);
begin
  const Points = FGeometry.SeriesLinePoints(Series);
  FCanvas.DrawPolyline(Points, Color, FStyle.SeriesLineWidth);
  AddPointHitTargets(SeriesIndex, Series, Points, Color);
end;

procedure TAreaSeriesRenderer.DrawMark(const SeriesIndex: Integer; const Series: TChartSeries;
                                       const Color: TAlphaColor);
begin
  const LinePoints = FGeometry.SeriesLinePoints(Series);
  const HasPoints = (Length(LinePoints) > 0);
  if not HasPoints then
    Exit;

  FCanvas.FillPolygon(FGeometry.AreaPolygonPoints(LinePoints, FGeometry.MapValue(0)), Color);
  FCanvas.DrawPolyline(LinePoints, Color, FStyle.SeriesLineWidth);
  AddPointHitTargets(SeriesIndex, Series, LinePoints, Color);
end;

function TScatterSeriesRenderer.ConnectsPoints: Boolean;
begin
  Result := False;
end;

procedure TScatterSeriesRenderer.Draw;
begin
  const SizeDomain = ComputeSizeDomain;
  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    DrawPoints(Index, FPlot.Series[Index], FPlot.SeriesColor(Index), SizeDomain);
  end;
end;

function TScatterSeriesRenderer.ComputeSizeDomain: TValueRange;
begin
  Result := TValueRange.Empty;
  for var CurrentSeries in FPlot.Series do
  begin
    Result.Extend(CurrentSeries.Sizes);
  end;
end;

class function TScatterSeriesRenderer.PointDrawRadius(const Style: TChartStyle; const Series: TChartSeries;
                                                      const PointIndex: Integer;
                                                      const SizeDomain: TValueRange): Single;
begin
  const HasSizes = (Length(Series.Sizes) > 0);
  if not HasSizes then
    Exit(Style.ScatterPointRadius);

  const IsDegenerateDomain = SameValue(SizeDomain.Min, SizeDomain.Max);
  if IsDegenerateDomain then
    Exit((Style.MinBubbleRadius + Style.MaxBubbleRadius) / 2);

  const NormalizedSize = (Series.Sizes[PointIndex] - SizeDomain.Min) / SizeDomain.Span;
  Result := Style.MinBubbleRadius + (Style.MaxBubbleRadius - Style.MinBubbleRadius) * Sqrt(NormalizedSize);
end;

procedure TScatterSeriesRenderer.DrawPoints(const SeriesIndex: Integer; const Series: TChartSeries;
                                            const Color: TAlphaColor; const SizeDomain: TValueRange);
begin
  const Points = FGeometry.SeriesLinePoints(Series);
  const XValues = TChartGeometry.EffectiveXValues(Series);

  for var Index := 0 to High(Points) do
  begin
    const DrawnRadius = PointDrawRadius(FStyle, Series, Index, SizeDomain);
    FCanvas.FillCircle(Points[Index].X, Points[Index].Y, DrawnRadius, Color);

    const Info = TChartHitMap.BuildInfo(SeriesIndex, Index, Series.Name, ContinuousPointLabel(XValues[Index]),
                                        Series.Values[Index], Points[Index], Color);
    FHitMap.AddCircle(Points[Index], Info, Max(DrawnRadius, FHitMap.DefaultRadius));
  end;
end;

procedure TDotPlotSeriesRenderer.Draw;
begin
  for var Index := 0 to FPlot.Series.Count - 1 do
  begin
    DrawPoints(Index, FPlot.Series[Index], FPlot.SeriesColor(Index));
  end;
end;

function TDotPlotSeriesRenderer.SeriesPoints(const Series: TChartSeries): TArray<TPointF>;
begin
  SetLength(Result, Length(Series.Values));
  for var Index := 0 to High(Series.Values) do
  begin
    Result[Index] := FGeometry.CategoryValuePoint(FGeometry.CategoryCenter(Index), Series.Values[Index]);
  end;
end;

procedure TDotPlotSeriesRenderer.DrawPoints(const SeriesIndex: Integer; const Series: TChartSeries;
                                            const Color: TAlphaColor);
begin
  const Radius = FStyle.ScatterPointRadius;
  const HitRadius = Max(Radius, FHitMap.DefaultRadius);
  const Points = SeriesPoints(Series);

  for var CategoryIndex := 0 to High(Points) do
  begin
    const Point = Points[CategoryIndex];
    FCanvas.FillCircle(Point.X, Point.Y, Radius, Color);

    const Info = TChartHitMap.BuildInfo(SeriesIndex, CategoryIndex, Series.Name, CategoryLabel(CategoryIndex),
                                        Series.Values[CategoryIndex], Point, Color);
    FHitMap.AddCircle(Point, Info, HitRadius);
  end;
end;

function TDotPlotSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  SetLength(Result, FPlot.Series.Count);
  for var SeriesIndex := 0 to FPlot.Series.Count - 1 do
  begin
    const CurrentSeries = FPlot.Series[SeriesIndex];
    const Color = FPlot.SeriesColor(SeriesIndex);
    Result[SeriesIndex] := PointLabelGroup(SeriesPoints(CurrentSeries), CurrentSeries.Values, False, Color);
  end;
end;

procedure TBarSeriesRenderer.Draw;
begin
  DrawSingleSeriesBars(FGeometry.CategoryBarWidth);
end;

function TBarSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  Result := SingleSeriesBarGroups(FGeometry.CategoryBarWidth);
end;

/// <summary>
/// A histogram bin fills its whole band apart from a hairline gap on either side, because
/// adjacent bins are contiguous ranges rather than separate categories: a bar-chart gap
/// would read as a break in the distribution that the data does not have.
/// </summary>
function THistogramSeriesRenderer.BinWidth: Single;
begin
  const Gap = 1 * FStyle.ScaleFactor;
  Result := FGeometry.CategoryBand - (2 * Gap);
end;

procedure THistogramSeriesRenderer.Draw;
begin
  DrawSingleSeriesBars(BinWidth);
end;

function THistogramSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  Result := SingleSeriesBarGroups(BinWidth);
end;

function TGroupedBarSeriesRenderer.BarWidth: Single;
begin
  Result := FGeometry.CategoryBarWidth / FPlot.Series.Count;
end;

function TGroupedBarSeriesRenderer.SeriesOffset(const SeriesIndex: Integer): Single;
begin
  Result := -FGeometry.CategoryBarWidth / 2 + (SeriesIndex + 0.5) * BarWidth;
end;

procedure TGroupedBarSeriesRenderer.Draw;
begin
  for var SeriesIndex := 0 to FPlot.Series.Count - 1 do
  begin
    DrawSet(SeriesIndex);
  end;
end;

procedure TGroupedBarSeriesRenderer.DrawSet(const SeriesIndex: Integer);
begin
  const GroupedSeries = FPlot.Series[SeriesIndex];
  const Color = FPlot.SeriesColor(SeriesIndex);
  const Offset = SeriesOffset(SeriesIndex);

  for var CategoryIndex := 0 to High(GroupedSeries.Values) do
  begin
    const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex) + Offset;
    DrawBar(SeriesIndex, CategoryIndex, GroupedSeries.Name, CategoryPixel,
            GroupedSeries.Values[CategoryIndex], Color, BarWidth);
  end;
end;

function TGroupedBarSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  const BaselinePixel = FGeometry.MapValue(0);

  SetLength(Result, FPlot.Series.Count);
  for var SeriesIndex := 0 to FPlot.Series.Count - 1 do
  begin
    const GroupedSeries = FPlot.Series[SeriesIndex];
    const Offset = SeriesOffset(SeriesIndex);
    const Color = FPlot.SeriesColor(SeriesIndex);

    var Group: TArray<TValueLabelCandidate>;
    SetLength(Group, Length(GroupedSeries.Values));
    for var CategoryIndex := 0 to High(GroupedSeries.Values) do
    begin
      const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex) + Offset;
      const ValuePixel = FGeometry.MapValue(GroupedSeries.Values[CategoryIndex]);
      Group[CategoryIndex] := BarLabelCandidate(CategoryPixel, ValuePixel, BaselinePixel, BaselinePixel, BarWidth,
                                                GroupedSeries.Values[CategoryIndex], Color);
    end;
    Result[SeriesIndex] := Group;
  end;
end;

function TStackedBarSeriesRenderer.CategoryTotal(const CategoryIndex: Integer): Double;
begin
  Result := 0;
  for var CurrentSeries in FPlot.Series do
  begin
    Result := Result + CurrentSeries.Values[CategoryIndex];
  end;
end;

function TStackedBarSeriesRenderer.SegmentValue(const RawValue, Total: Double): Double;
begin
  const IsProportions = (FPlot.StackMode = TStackMode.Proportions);
  if not IsProportions then
    Exit(RawValue);

  const HasZeroTotal = SameValue(Total, 0);
  if HasZeroTotal then
    Exit(0);

  Result := RawValue / Total;
end;

procedure TStackedBarSeriesRenderer.Draw;
begin
  const BarWidth = FGeometry.CategoryBarWidth;
  for var CategoryIndex := 0 to FGeometry.CategoryCount - 1 do
  begin
    DrawColumn(CategoryIndex, BarWidth);
  end;
end;

/// <summary>
/// The values a column reaches: the sum of its negative segments up to the sum of its
/// positive ones, so 0 when it has no segments of that sign.
/// </summary>
function TStackedBarSeriesRenderer.ColumnExtent(const CategoryIndex: Integer; const Total: Double): TValueRange;
begin
  Result := TValueRange.Create(0, 0);
  for var CurrentSeries in FPlot.Series do
  begin
    const Segment = SegmentValue(CurrentSeries.Values[CategoryIndex], Total);
    if Segment >= 0 then
      Result.Max := Result.Max + Segment
    else
      Result.Min := Result.Min + Segment;
  end;
end;

procedure TStackedBarSeriesRenderer.DrawColumn(const CategoryIndex: Integer; const BarWidth: Single);
begin
  const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex);
  const Total = CategoryTotal(CategoryIndex);
  const Column = ColumnExtent(CategoryIndex, Total);

  var Seams: TArray<Double> := [];
  const CrossesZero = (Column.Min < 0) and (Column.Max > 0);
  if CrossesZero then
    Seams := [0.0];

  var PositiveRunning: Double := 0.0;
  var NegativeRunning: Double := 0.0;
  for var SeriesIndex := 0 to FPlot.Series.Count - 1 do
  begin
    const StackedSeries = FPlot.Series[SeriesIndex];
    const RawValue = StackedSeries.Values[CategoryIndex];
    const Segment = SegmentValue(RawValue, Total);

    var StartValue: Double;
    if Segment >= 0 then
    begin
      StartValue := PositiveRunning;
      PositiveRunning := PositiveRunning + Segment;
    end
    else
    begin
      StartValue := NegativeRunning;
      NegativeRunning := NegativeRunning + Segment;
    end;

    const EndValue = StartValue + Segment;
    DrawSegment(SeriesIndex, CategoryIndex, StackedSeries.Name, CategoryPixel, BarWidth,
                StartValue, EndValue, RawValue, Total, FPlot.SeriesColor(SeriesIndex));
    DrawSegmentBorder(CategoryPixel, BarWidth, StartValue, EndValue, Column);

    if IsSeam(Segment, EndValue, Column) then
      Seams := Seams + [EndValue];
  end;

  DrawSeams(CategoryPixel, BarWidth, Seams);
end;

/// <summary>
/// Whether a segment ends where the next segment of the column starts: it is not empty, and
/// its end is not an end of the column. The seam at 0, between the positive and the negative
/// segments, is not the end of any segment and is added by <c>DrawColumn</c> itself.
/// </summary>
function TStackedBarSeriesRenderer.IsSeam(const Segment, SegmentEnd: Double; const Column: TValueRange): Boolean;
begin
  const IsEmptySegment = SameValue(Segment, 0);
  Result := not IsEmptySegment and not IsColumnEnd(SegmentEnd, Column);
end;

function TStackedBarSeriesRenderer.IsColumnEnd(const Value: Double; const Column: TValueRange): Boolean;
begin
  Result := SameValue(Value, Column.Min) or SameValue(Value, Column.Max);
end;

procedure TStackedBarSeriesRenderer.DrawSegment(const SeriesIndex, CategoryIndex: Integer; const SeriesName: string;
                                                const CategoryPixel, BarWidth: Single;
                                                const StartValue, EndValue, RawValue, Total: Double;
                                                const Color: TAlphaColor);
begin
  const Bounds = FGeometry.BarBounds(CategoryPixel, BarWidth,
                                     FGeometry.MapValue(StartValue), FGeometry.MapValue(EndValue));
  FCanvas.FillRect(Bounds, Color);

  const AnchorPoint = FGeometry.CategoryValuePoint(CategoryPixel, (StartValue + EndValue) / 2);
  const Info = TChartHitMap.BuildInfo(SeriesIndex, CategoryIndex, SeriesName, CategoryLabel(CategoryIndex),
                                      RawValue, AnchorPoint, Color);
  const SegmentInfo = TChartHitMap.WithPercentage(Info, RawValue, Total);
  FHitMap.AddRect(Bounds, SegmentInfo);
end;

/// <summary>
/// Draws a segment's border inside it, except along an edge it shares with the next
/// segment: that edge is left to <c>DrawSeams</c>.
/// </summary>
procedure TStackedBarSeriesRenderer.DrawSegmentBorder(const CategoryPixel, BarWidth: Single;
                                                      const StartValue, EndValue: Double;
                                                      const Column: TValueRange);
begin
  const StartPixel = FGeometry.MapValue(StartValue);
  const EndPixel = FGeometry.MapValue(EndValue);
  const Bounds = FGeometry.BarBounds(CategoryPixel, BarWidth, StartPixel, EndPixel);

  const StartWidth = SegmentEdgeBorderWidth(StartValue, Column);
  const EndWidth = SegmentEdgeBorderWidth(EndValue, Column);

  var LowPixelWidth := StartWidth;
  var HighPixelWidth := EndWidth;
  const StartIsHighPixel = (StartPixel > EndPixel);
  if StartIsHighPixel then
  begin
    LowPixelWidth := EndWidth;
    HighPixelWidth := StartWidth;
  end;

  var Edges := TChartBorderEdges.Uniform(FStyle.MarkBorderWidth);
  if FGeometry.IsHorizontal then
  begin
    Edges.Left := LowPixelWidth;
    Edges.Right := HighPixelWidth;
  end
  else
  begin
    Edges.Top := LowPixelWidth;
    Edges.Bottom := HighPixelWidth;
  end;

  DrawBarBorder(Bounds, Edges);
end;

function TStackedBarSeriesRenderer.SegmentEdgeBorderWidth(const EdgeValue: Double; const Column: TValueRange): Single;
begin
  if IsColumnEnd(EdgeValue, Column) then
    Result := FStyle.MarkBorderWidth
  else
    Result := 0;
end;

/// <summary>
/// Draws one border-wide strip centred on every seam between two segments, between the
/// borders along the sides of the column. One strip rather than half a border inside
/// each segment: two half strips that meet off the pixel grid each blend with their own
/// segment's color, which turns a thin seam into a tint instead of the border color.
/// </summary>
procedure TStackedBarSeriesRenderer.DrawSeams(const CategoryPixel, BarWidth: Single; const Values: TArray<Double>);
begin
  const BorderWidth = FStyle.MarkBorderWidth;
  const SeamLength = BarWidth - 2 * BorderWidth;
  const HasSeams = (BorderWidth > 0) and (SeamLength > 0);
  if not HasSeams then
    Exit;

  for var Value in Values do
  begin
    const SeamPixel = FGeometry.MapValue(Value);
    const Bounds = FGeometry.BarBounds(CategoryPixel, SeamLength,
                                       SeamPixel - BorderWidth / 2, SeamPixel + BorderWidth / 2);
    FCanvas.FillRect(Bounds, FStyle.MarkBorderColor);
  end;
end;

function TStackedBarSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  const SeriesCount = FPlot.Series.Count;
  const BaselinePixel = FGeometry.MapValue(0);
  const BarWidth = FGeometry.CategoryBarWidth;

  SetLength(Result, SeriesCount);
  for var SeriesIndex := 0 to SeriesCount - 1 do
  begin
    SetLength(Result[SeriesIndex], FGeometry.CategoryCount);
  end;

  for var CategoryIndex := 0 to FGeometry.CategoryCount - 1 do
  begin
    const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex);
    const Total = CategoryTotal(CategoryIndex);

    var PositiveRunning: Double := 0.0;
    var NegativeRunning: Double := 0.0;
    for var SeriesIndex := 0 to SeriesCount - 1 do
    begin
      const RawValue = FPlot.Series[SeriesIndex].Values[CategoryIndex];
      const Segment = SegmentValue(RawValue, Total);

      var SegmentStart: Double;
      var SegmentEnd: Double;
      if Segment >= 0 then
      begin
        SegmentStart := PositiveRunning;
        PositiveRunning := PositiveRunning + Segment;
        SegmentEnd := PositiveRunning;
      end
      else
      begin
        SegmentStart := NegativeRunning;
        NegativeRunning := NegativeRunning + Segment;
        SegmentEnd := NegativeRunning;
      end;

      const EndPixel = FGeometry.MapValue(SegmentEnd);
      const StartPixel = FGeometry.MapValue(SegmentStart);
      const Color = FPlot.SeriesColor(SeriesIndex);
      Result[SeriesIndex][CategoryIndex] := BarLabelCandidate(CategoryPixel, EndPixel, StartPixel, BaselinePixel,
                                                              BarWidth, RawValue, Color);
    end;
  end;
end;

procedure TDumbbellSeriesRenderer.Draw;
begin
  const DumbbellSeries = FPlot.Series[0];
  const ConnectorWidth = 3 * FStyle.ScaleFactor;
  const CircleRadius = 5 * FStyle.ScaleFactor;

  for var Index := 0 to High(DumbbellSeries.Values) do
  begin
    DrawItem(Index, DumbbellSeries.Values[Index], DumbbellSeries.EndValues[Index], ConnectorWidth, CircleRadius);
  end;
end;

procedure TDumbbellSeriesRenderer.DrawItem(const CategoryIndex: Integer; const StartValue, EndValue: Double;
                                           const ConnectorWidth, CircleRadius: Single);
begin
  const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex);
  const StartPoint = FGeometry.CategoryValuePoint(CategoryPixel, StartValue);
  const EndPoint = FGeometry.CategoryValuePoint(CategoryPixel, EndValue);

  FCanvas.DrawLine(StartPoint.X, StartPoint.Y, EndPoint.X, EndPoint.Y, ChartLightGrey, ConnectorWidth, False);
  FCanvas.FillCircle(StartPoint.X, StartPoint.Y, CircleRadius, StartDotColor);
  FCanvas.FillCircle(EndPoint.X, EndPoint.Y, CircleRadius, EndDotColor);

  const StartInfo = TChartHitMap.BuildInfo(0, CategoryIndex, '', CategoryLabel(CategoryIndex),
                                           StartValue, StartPoint, StartDotColor);
  FHitMap.AddCircle(StartPoint, StartInfo);

  const EndInfo = TChartHitMap.BuildInfo(0, CategoryIndex, '', CategoryLabel(CategoryIndex),
                                         EndValue, EndPoint, EndDotColor);
  FHitMap.AddCircle(EndPoint, EndInfo);
end;

function TDumbbellSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  Result := PairedEndGroups(FPlot.Series[0], StartDotColor, EndDotColor);
end;

procedure TRangeSeriesRenderer.Draw;
begin
  const RangeSeries = FPlot.Series[0];
  const Color = FPlot.SeriesColor(0);
  const BarWidth = FGeometry.CategoryBarWidth;

  for var Index := 0 to High(RangeSeries.Values) do
  begin
    DrawItem(Index, RangeSeries.Name, RangeSeries.Values[Index], RangeSeries.EndValues[Index], Color, BarWidth);
  end;
end;

procedure TRangeSeriesRenderer.DrawItem(const CategoryIndex: Integer; const SeriesName: string;
                                        const LowValue, HighValue: Double; const Color: TAlphaColor;
                                        const BarWidth: Single);
begin
  const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex);
  const Bounds = FGeometry.BarBounds(CategoryPixel, BarWidth,
                                     FGeometry.MapValue(HighValue), FGeometry.MapValue(LowValue));
  FCanvas.FillRect(Bounds, Color);
  DrawUniformBarBorder(Bounds);

  const AnchorPoint = FGeometry.CategoryValuePoint(CategoryPixel, HighValue);
  const Info = TChartHitMap.BuildInfo(0, CategoryIndex, SeriesName, CategoryLabel(CategoryIndex),
                                      HighValue, AnchorPoint, Color);
  FHitMap.AddRect(Bounds, Info);
end;

function TRangeSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  const Color = FPlot.SeriesColor(0);
  Result := PairedEndGroups(FPlot.Series[0], Color, Color);
end;

procedure TArrowSeriesRenderer.Draw;
begin
  const ArrowSeries = FPlot.Series[0];
  const Color = FPlot.SeriesColor(0);

  for var Index := 0 to High(ArrowSeries.Values) do
  begin
    DrawItem(Index, ArrowSeries.Name, ArrowSeries.Values[Index], ArrowSeries.EndValues[Index], Color);
  end;
end;

procedure TArrowSeriesRenderer.DrawItem(const CategoryIndex: Integer; const SeriesName: string;
                                        const StartValue, EndValue: Double; const Color: TAlphaColor);
begin
  const CategoryPixel = FGeometry.CategoryCenter(CategoryIndex);
  const StartPoint = FGeometry.CategoryValuePoint(CategoryPixel, StartValue);
  const EndPoint = FGeometry.CategoryValuePoint(CategoryPixel, EndValue);

  FArrows.Draw(StartPoint, EndPoint, Color, FStyle.SeriesLineWidth, False);

  const StartInfo = TChartHitMap.BuildInfo(0, CategoryIndex, SeriesName, CategoryLabel(CategoryIndex),
                                           StartValue, StartPoint, Color);
  FHitMap.AddCircle(StartPoint, StartInfo);

  const EndInfo = TChartHitMap.BuildInfo(0, CategoryIndex, SeriesName, CategoryLabel(CategoryIndex),
                                         EndValue, EndPoint, Color);
  FHitMap.AddCircle(EndPoint, EndInfo);
end;

/// <summary>
/// An arrow is labelled at its head only: the tail is where the value came from, and the
/// chart is about where it arrived. The head group is the second of the paired groups.
/// </summary>
function TArrowSeriesRenderer.BuildValueLabelGroups: TArray<TArray<TValueLabelCandidate>>;
begin
  const Color = FPlot.SeriesColor(0);
  const PairedGroups = PairedEndGroups(FPlot.Series[0], Color, Color);
  Result := [PairedGroups[1]];
end;

constructor TCircularSeriesRenderer.Create(const Context: TChartDrawContext);
begin
  inherited Create(Context);
  FLabelPlacer := TChartLabelPlacer.Create(Context.Canvas, Context.Style, Context.LabelClampBounds,
                                           Context.Style.ValueLabelBorderColor, Context.Style.ValueLabelBorderWidth);
end;

destructor TCircularSeriesRenderer.Destroy;
begin
  FLabelPlacer.Free;
  inherited Destroy;
end;

procedure TCircularSeriesRenderer.Draw;
begin
  const PieSeries = FPlot.Series[0];

  var Frame: TPieFrame;
  Frame.Center := Center;
  Frame.IsDonut := (FPlot.Kind = TChartKind.Donut);
  Frame.Total := Total(PieSeries.Values);

  const Wedges = BuildWedges(PieSeries.Values, Frame.Total);

  { The radius comes after the wedges: outside labels need room around the circle, and
    how much depends on the text of the labels, which depends on the wedges. }
  Frame.OuterRadius := OuterRadius(Wedges, Frame);
  Frame.InnerRadius := InnerRadius(Frame.OuterRadius);

  { Every wedge before any label: a label drawn right after its own wedge would be painted
    over by the next one, and would still hold its place against the labels after it. }
  for var Wedge in Wedges do
    DrawWedge(Wedge, Frame);

  { The borders after every wedge: a border is centred on the wedge's outline, so the next
    wedge would cover the half of it that lies over that wedge. }
  const HasBorders = (FStyle.MarkBorderWidth > 0);
  if HasBorders then
  begin
    for var Wedge in Wedges do
    begin
      DrawWedgeBorder(Wedge, Frame);
    end;
  end;

  const HasSegmentLabels = (FPlot.SegmentLabels <> TSegmentLabelMode.None);
  if HasSegmentLabels then
  begin
    BeginPart(TChartPart.SegmentLabels);
    DrawLabels(Wedges, Frame);
    EndPart;
  end;

  if Frame.IsDonut then
  begin
    BeginPart(TChartPart.DonutCenter);
    DrawCenterText(Frame.Center);
    EndPart;
  end;
end;

function TCircularSeriesRenderer.BuildWedges(const Values: TArray<Double>; const Total: Double): TArray<TPieWedge>;
begin
  Result := [];

  const HasZeroTotal = SameValue(Total, 0);
  if HasZeroTotal then
    Exit;

  var CumulativeValue: Double := 0.0;
  for var Index := 0 to High(Values) do
  begin
    const Value = Values[Index];
    const SweepAngle = 360 * Value / Total;
    const StartAngle = -90 + 360 * CumulativeValue / Total;
    CumulativeValue := CumulativeValue + Value;

    const HasNoSweep = SameValue(SweepAngle, 0);
    if HasNoSweep then
      Continue;

    Result := Result + [TPieWedge.Create(Index, StartAngle, SweepAngle, Value)];
  end;
end;

function TCircularSeriesRenderer.Center: TPointF;
begin
  Result := FGeometry.PlotBounds.CenterPoint;
end;

/// <summary>
/// The radius the circle is drawn at: as large as the plot area allows, less the room
/// outside labels claim on every side, but never below
/// <c>MinimumOutsideLabelRadiusFactor</c> of the full radius.
/// </summary>
function TCircularSeriesRenderer.OuterRadius(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame): Single;
begin
  const Bounds = FGeometry.PlotBounds;
  Result := Min(Bounds.Width, Bounds.Height) / 2;

  const HasOutsideLabels = (FPlot.SegmentLabelPosition = TSegmentLabelPosition.Outside) and
                           (FPlot.SegmentLabels <> TSegmentLabelMode.None);
  if not HasOutsideLabels then
    Exit;

  const Room = OutsideLabelRoom(Wedges, Frame);
  const FittingRadius = Min(Bounds.Width / 2 - Room.Width, Bounds.Height / 2 - Room.Height);
  Result := Max(FittingRadius, MinimumOutsideLabelRadiusFactor * Result);
end;

/// <summary>
/// The room an outside label needs beyond the circle: sideways, the label distance and the
/// widest label box; up and down, the label distance and half the tallest label box, since
/// a label is centred on the end of its connector.
/// </summary>
function TCircularSeriesRenderer.OutsideLabelRoom(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame): TSizeF;
begin
  var WidestText: Single := 0;
  var TallestText: Single := 0;
  for var Wedge in Wedges do
  begin
    const LabelText = SegmentLabelText(Wedge, Frame);
    const TextSize = FCanvas.MeasureText(LabelText, OutsideLabelTextStyle);
    WidestText := Max(WidestText, TextSize.Width);
    TallestText := Max(TallestText, TextSize.Height);
  end;

  Result.Width  := LabelDistance + WidestText + 2 * LabelPadding;
  Result.Height := LabelDistance + TallestText / 2 + LabelPadding;
end;

function TCircularSeriesRenderer.InnerRadius(const OuterRadius: Single): Single;
begin
  if FPlot.Kind = TChartKind.Donut then
    Result := OuterRadius * FStyle.DonutInnerRadiusFactor
  else
    Result := 0;
end;

function TCircularSeriesRenderer.Total(const Values: TArray<Double>): Double;
begin
  Result := TChartArray.Sum(Values);
end;

/// <summary>
/// The wedges in the order their labels are offered to the placer: the largest value
/// first, so when two labels collide it is the smaller segment's that goes. Equal values
/// keep category order, which the comparison spells out because <c>TArray.Sort</c> is not
/// stable, so the same data always keeps the same labels.
/// </summary>
function TCircularSeriesRenderer.LabelOrder(const Wedges: TArray<TPieWedge>): TArray<TPieWedge>;
begin
  Result := Copy(Wedges);
  TArray.Sort<TPieWedge>(Result, TComparer<TPieWedge>.Construct(
    function(const Left, Right: TPieWedge): Integer
    begin
      Result := CompareValue(Right.Value, Left.Value);
      if Result = 0 then
        Result := CompareValue(Left.CategoryIndex, Right.CategoryIndex);
    end));
end;

function TCircularSeriesRenderer.WedgeSector(const Wedge: TPieWedge; const Frame: TPieFrame): TChartSector;
begin
  Result := TChartSector.Create(Frame.Center, Frame.InnerRadius, Frame.OuterRadius, Wedge.StartAngle,
                                Wedge.SweepAngle);
end;

procedure TCircularSeriesRenderer.DrawWedge(const Wedge: TPieWedge; const Frame: TPieFrame);
begin
  const Color = FPlot.CategoryColor(Wedge.CategoryIndex);
  const Sector = WedgeSector(Wedge, Frame);
  const Points = TChartSectorOutline.Points(Sector);
  FCanvas.FillPolygon(Points, Color);

  const Info = TChartHitMap.BuildInfo(0, Wedge.CategoryIndex, '', CategoryLabel(Wedge.CategoryIndex),
                                      Wedge.Value, SegmentLabelPoint(Wedge, Frame), Color);
  const WedgeInfo = TChartHitMap.WithPercentage(Info, Wedge.Value, Frame.Total);
  FHitMap.AddSector(Sector, WedgeInfo);
end;

procedure TCircularSeriesRenderer.DrawWedgeBorder(const Wedge: TPieWedge; const Frame: TPieFrame);
begin
  const Sector = WedgeSector(Wedge, Frame);
  TChartBorderPainter.DrawSectorOutline(FCanvas, Sector, FStyle.MarkBorderColor, FStyle.MarkBorderWidth);
end;

procedure TCircularSeriesRenderer.DrawLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
begin
  case FPlot.SegmentLabelPosition of
    TSegmentLabelPosition.Inside  : DrawInsideLabels(Wedges, Frame);
    TSegmentLabelPosition.Outside : DrawOutsideLabels(Wedges, Frame);
  else
    raise ENotSupportedException.CreateFmt('Unsupported segment label position: %d', [Ord(FPlot.SegmentLabelPosition)]);
  end;
end;

procedure TCircularSeriesRenderer.DrawInsideLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
begin
  for var Wedge in LabelOrder(Wedges) do
  begin
    DrawInsideLabel(Wedge, Frame);
  end;
end;

procedure TCircularSeriesRenderer.DrawInsideLabel(const Wedge: TPieWedge; const Frame: TPieFrame);
begin
  DrawSegmentLabel(SegmentLabelPoint(Wedge, Frame), SegmentLabelText(Wedge, Frame),
                   FPlot.CategoryColor(Wedge.CategoryIndex));
end;

/// <summary>
/// Draws the labels beside the circle. Each side of the circle is one column: labels that
/// would overlap there are spread apart rather than dropped, and only when a column is full
/// do the smallest segments lose their labels (<c>TOutsideLabelColumn</c>).
/// </summary>
procedure TCircularSeriesRenderer.DrawOutsideLabels(const Wedges: TArray<TPieWedge>; const Frame: TPieFrame);
begin
  var Labels: TArray<TOutsideLabel>;
  for var Wedge in Wedges do
  begin
    const OutsideLabel = BuildOutsideLabel(Wedge, Frame);
    Labels := Labels + [OutsideLabel];
  end;

  const Bounds = FGeometry.PlotBounds;
  const RightLabels = LabelsOnSide(Labels, True);
  const LeftLabels = LabelsOnSide(Labels, False);
  const RightColumn = TOutsideLabelColumn.Spread(RightLabels, Bounds.Top, Bounds.Bottom);
  const LeftColumn = TOutsideLabelColumn.Spread(LeftLabels, Bounds.Top, Bounds.Bottom);

  for var OutsideLabel in RightColumn + LeftColumn do
  begin
    DrawOutsideLabel(OutsideLabel, Frame);
  end;
end;

function TCircularSeriesRenderer.BuildOutsideLabel(const Wedge: TPieWedge; const Frame: TPieFrame): TOutsideLabel;
begin
  Result.Wedge := Wedge;
  Result.Text := SegmentLabelText(Wedge, Frame);

  const TextSize = FCanvas.MeasureText(Result.Text, OutsideLabelTextStyle);
  Result.BoxHeight := TextSize.Height + 2 * LabelPadding;

  Result.EdgePoint := PointAtAngle(Frame.Center, Frame.OuterRadius, Wedge.MidAngle);
  Result.NaturalPoint := PointAtAngle(Frame.Center, Frame.OuterRadius + LabelDistance, Wedge.MidAngle);
  Result.IsOnRightHalf := IsOnRightHalf(Wedge);
  Result.LabelY := Result.NaturalPoint.Y;
end;

function TCircularSeriesRenderer.LabelsOnSide(const Labels: TArray<TOutsideLabel>;
                                              const IsRightSide: Boolean): TArray<TOutsideLabel>;
begin
  Result := [];
  for var OutsideLabel in Labels do
  begin
    if OutsideLabel.IsOnRightHalf = IsRightSide then
      Result := Result + [OutsideLabel];
  end;
end;

/// <summary>
/// Draws one label beside the circle. The label sits on the label circle at the height the
/// column gave it (<c>LabelReach</c>), or further out where that is needed to keep its box
/// off the circle (<c>ClearOfTheCircle</c>), left-aligned on the right half and
/// right-aligned on the left half. Its connector runs from the edge of the segment along
/// the mid-angle and bends level towards the label where that radial line reaches the
/// label's height (<c>TryGetCrookPoint</c>); a label that kept its natural place is joined
/// by one straight radial line, and one that has no such bend by one straight slanted
/// line. If the placer drops the label, its connector is left out too.
/// </summary>
procedure TCircularSeriesRenderer.DrawOutsideLabel(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame);
begin
  var Direction: Single;
  var AlignH: TTextAlignH;
  if OutsideLabel.IsOnRightHalf then
  begin
    Direction := 1;
    AlignH := TTextAlignH.Left;
  end
  else
  begin
    Direction := -1;
    AlignH := TTextAlignH.Right;
  end;

  const CircleReach = LabelReach(OutsideLabel, Frame);
  const CircleClearance = ClearOfTheCircle(OutsideLabel, Frame);
  const Reach = Max(CircleReach, CircleClearance);
  const EndPoint = TPointF.Create(Frame.Center.X + Direction * Reach, OutsideLabel.LabelY);
  const AnchorPoint = TPointF.Create(EndPoint.X + Direction * LabelPadding, EndPoint.Y);

  const IsDrawn = FLabelPlacer.TryDrawIfClear(AnchorPoint, OutsideLabel.Text, OutsideLabelTextStyle, AlignH);
  if not IsDrawn then
    Exit;

  var ConnectorPoints: TArray<TPointF> := [OutsideLabel.EdgePoint];
  var CrookPoint: TPointF;
  if TryGetCrookPoint(OutsideLabel, Frame, Reach, CrookPoint) then
    ConnectorPoints := ConnectorPoints + [CrookPoint];
  ConnectorPoints := ConnectorPoints + [EndPoint];

  const LineColor = ConnectorColor(OutsideLabel.Wedge);
  const LineWidth = SegmentConnectorWidthAtReferenceScale * FStyle.ScaleFactor;
  FCanvas.DrawPolyline(ConnectorPoints, LineColor, LineWidth);
end;

/// <summary>
/// How far from the circle's vertical center line a label sits on the label circle, the
/// circle <c>LabelDistance</c> wider than the pie, at the height the column gave it. A
/// label moved above or below that circle keeps the distance of its natural point.
/// </summary>
function TCircularSeriesRenderer.LabelReach(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame): Single;
begin
  const NaturalOffset = OutsideLabel.NaturalPoint.X - Frame.Center.X;
  Result := Abs(NaturalOffset);

  const LabelRadius = Frame.OuterRadius + LabelDistance;
  const DistanceToCenter = Abs(OutsideLabel.LabelY - Frame.Center.Y);
  const IsBesideTheLabelCircle = (DistanceToCenter < LabelRadius);
  if not IsBesideTheLabelCircle then
    Exit;

  const LabelCircleHalfWidth = Sqrt(Sqr(LabelRadius) - Sqr(DistanceToCenter));
  Result := Max(Result, LabelCircleHalfWidth);
end;

/// <summary>
/// The point where the segment's radial line, running out of the circle along its
/// mid-angle, reaches the height of the label: where the connector bends to run level to
/// the label. There is a bend only when that point lies beyond the edge of the circle and
/// clearly short of the label, <c>Reach</c> from the center line; otherwise the connector
/// runs straight from the edge to the label.
/// </summary>
function TCircularSeriesRenderer.TryGetCrookPoint(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame;
                                                  const Reach: Single; out CrookPoint: TPointF): Boolean;
begin
  CrookPoint := Default(TPointF);

  const Angle = DegToRad(OutsideLabel.Wedge.MidAngle);
  const VerticalPart = Sin(Angle);
  const IsLevel = SameValue(VerticalPart, 0, RadialLineLevelTolerance);
  if IsLevel then
    Exit(False);

  const DistanceAlongRadius = (OutsideLabel.LabelY - Frame.Center.Y) / VerticalPart;
  const CrookX = Frame.Center.X + Cos(Angle) * DistanceAlongRadius;
  const CrookReach = Abs(CrookX - Frame.Center.X);

  const IsBeyondTheEdge = (DistanceAlongRadius > Frame.OuterRadius);
  const IsShortOfTheLabel = (CrookReach < Reach - CrookMinimumLevelLength);
  Result := IsBeyondTheEdge and IsShortOfTheLabel;
  if Result then
    CrookPoint := TPointF.Create(CrookX, OutsideLabel.LabelY);
end;

/// <summary>
/// How far from the circle's vertical center line a label's box has to start to stay one
/// label padding clear of the circle, at the height the column gave the label: the
/// half-width of the circle grown by that padding, taken at the edge of the box nearest
/// the center. Zero for a box entirely above or below that grown circle.
/// </summary>
function TCircularSeriesRenderer.ClearOfTheCircle(const OutsideLabel: TOutsideLabel; const Frame: TPieFrame): Single;
begin
  const KeepOutRadius = Frame.OuterRadius + LabelPadding;
  const HalfBox = OutsideLabel.BoxHeight / 2;
  const DistanceToCenter = Abs(OutsideLabel.LabelY - Frame.Center.Y);
  const NearestEdgeDistance = Max(0, DistanceToCenter - HalfBox);

  const IsBesideTheCircle = (NearestEdgeDistance < KeepOutRadius);
  if not IsBesideTheCircle then
    Exit(0);

  Result := Sqrt(Sqr(KeepOutRadius) - Sqr(NearestEdgeDistance));
end;

/// <summary>
/// The segment's own color, unless it is too pale to see against the chart background
/// (below <c>MinimumConnectorContrast</c>), in which case the style's text color.
/// </summary>
function TCircularSeriesRenderer.ConnectorColor(const Wedge: TPieWedge): TAlphaColor;
begin
  Result := FPlot.CategoryColor(Wedge.CategoryIndex);

  const Contrast = TChartColors.ContrastRatio(Result, FStyle.BackgroundColor);
  const IsTooPale = (Contrast < MinimumConnectorContrast);
  if IsTooPale then
    Result := FStyle.TextColor;
end;

function TCircularSeriesRenderer.IsOnRightHalf(const Wedge: TPieWedge): Boolean;
begin
  const MidAngleRadians = DegToRad(Wedge.MidAngle);
  Result := (Cos(MidAngleRadians) >= 0);
end;

/// <summary>
/// The text style of an outside label. Its box sits on the chart background rather than on
/// a wedge, so the style's text color is kept while it reads well enough against the box
/// composited over that background.
/// </summary>
function TCircularSeriesRenderer.OutsideLabelTextStyle: TChartTextStyle;
begin
  const Behind = TChartColors.Blend(FStyle.LabelBackgroundColor, FStyle.BackgroundColor);
  const TextColor = TChartColors.ReadableTextColor(FStyle.TextColor, Behind, FStyle.MinimumTextContrast);
  Result := TChartTextStyle.Create(FStyle.FontName, FStyle.AxisFontSize, False, TextColor);
end;

function TCircularSeriesRenderer.LabelDistance: Single;
begin
  Result := SegmentLabelDistanceAtReferenceScale * FStyle.ScaleFactor;
end;

function TCircularSeriesRenderer.LabelPadding: Single;
begin
  Result := LabelBoxPaddingAtReferenceScale * FStyle.ScaleFactor;
end;

function TCircularSeriesRenderer.SegmentLabelText(const Wedge: TPieWedge; const Frame: TPieFrame): string;
begin
  var PercentageOptions := FPlot.YAxis;
  PercentageOptions.Decimals := FPlot.SegmentLabelDecimals;

  const CategoryText = CategoryLabel(Wedge.CategoryIndex);
  const PercentageText = TAxisScale.FormatPercentage(Wedge.Value / Frame.Total, PercentageOptions);

  case FPlot.SegmentLabels of
    TSegmentLabelMode.CategoryAndPercentage : Result := Format('%s (%s)', [CategoryText, PercentageText]);
    TSegmentLabelMode.Percentage            : Result := PercentageText;
    TSegmentLabelMode.Category              : Result := CategoryText;
  else
    raise ENotSupportedException.CreateFmt('Unsupported segment label mode: %d', [Ord(FPlot.SegmentLabels)]);
  end;
end;

function TCircularSeriesRenderer.SegmentLabelPoint(const Wedge: TPieWedge; const Frame: TPieFrame): TPointF;
begin
  const LabelDistance = SegmentLabelDistance(Frame.InnerRadius, Frame.OuterRadius, Frame.IsDonut);
  Result := PointAtAngle(Frame.Center, LabelDistance, Wedge.MidAngle);
end;

function TCircularSeriesRenderer.SegmentLabelDistance(const InnerRadius, OuterRadius: Single;
                                                      const IsDonut: Boolean): Single;
begin
  if IsDonut then
    Result := (InnerRadius + OuterRadius) / 2
  else
    Result := 0.65 * OuterRadius;
end;

function TCircularSeriesRenderer.PointAtAngle(const Center: TPointF; const Distance, AngleDegrees: Single): TPointF;
begin
  const Angle = DegToRad(AngleDegrees);
  Result := TPointF.Create(Center.X + Distance * Cos(Angle), Center.Y + Distance * Sin(Angle));
end;

procedure TCircularSeriesRenderer.DrawCenterText(const Center: TPointF);
begin
  const HasCenterText = (FPlot.DonutCenterText <> '');
  if not HasCenterText then
    Exit;

  const TextStyle = TChartTextStyle.Create(FStyle.FontName, FStyle.TitleFontSize, False, FStyle.TitleColor);
  FCanvas.DrawText(Center.X, Center.Y, FPlot.DonutCenterText, TextStyle, TTextAlignH.Center, TTextAlignV.Middle);
end;

procedure TCircularSeriesRenderer.DrawSegmentLabel(const AnchorPoint: TPointF; const LabelText: string;
                                                   const WedgeColor: TAlphaColor);
begin
  { A segment label sits on its own wedge, so what is behind the text is the label box
    composited over that wedge: the box itself when it is opaque, the wedge when there is no
    box. The style's text color is kept while it reaches the style's minimum contrast there. }
  const Behind = TChartColors.Blend(FStyle.LabelBackgroundColor, WedgeColor);
  const TextColor = TChartColors.ReadableTextColor(FStyle.TextColor, Behind, FStyle.MinimumTextContrast);
  const TextStyle = TChartTextStyle.Create(FStyle.FontName, FStyle.AxisFontSize, False, TextColor);
  FLabelPlacer.DrawIfClear(AnchorPoint, LabelText, TextStyle);
end;

class procedure TChartRenderer.Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                                      const Width, Height: Single);
begin
  var DiscardedHitMap: TArray<TChartHitTarget>;
  Render(Plot, Canvas, Width, Height, DiscardedHitMap);
end;

class procedure TChartRenderer.Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                                      const Width, Height: Single;
                                      out HitMap: TArray<TChartHitTarget>);
begin
  var Layout: TChartRenderLayout;
  Render(Plot, Canvas, Width, Height, Layout);
  HitMap := Layout.DataPoints;
end;

class procedure TChartRenderer.Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                                      const Width, Height: Single;
                                      out Layout: TChartRenderLayout);
begin
  const Job = TChartRenderJob.Create(Plot, Canvas, Width, Height);
  try
    Job.Execute;
    Layout.Width := Width;
    Layout.Height := Height;
    Layout.PlotBounds := Job.PlotBounds;
    Layout.DataPoints := Job.HitMap.Targets;
    Layout.Coordinates := Job.Coordinates;
  finally
    Job.Free;
  end;
end;

constructor TChartRenderJob.Create(const Plot: TChartPlot; const Canvas: IChartCanvas; const Width, Height: Single);
begin
  inherited Create;

  if Plot = nil then
    raise EChart4DException.Create(SRenderPlotRequired);
  if Canvas = nil then
    raise EChart4DException.Create(SRenderCanvasRequired);

  FPlot := Plot;
  FCanvas := Canvas;
  Supports(FCanvas, IChartPartCanvas, FPartCanvas);
  FWidth := Width;
  FHeight := Height;
  FStyle := BuildScaledStyle(Plot.Style);
  FHitMap := TChartHitMap.Create(DefaultHitTargetRadius * FStyle.ScaleFactor);
  FArrows := TChartArrowPainter.Create(Canvas, FStyle.ScaleFactor);
end;

destructor TChartRenderJob.Destroy;
begin
  FSeriesRenderer.Free;
  FArrows.Free;
  FGeometry.Free;
  FHitMap.Free;
  inherited Destroy;
end;

function TChartRenderJob.Coordinates: IChartCoordinates;
begin
  const HasGeometry = Assigned(FGeometry);
  if HasGeometry then
    Result := TChartCoordinates.Create(FGeometry.Mapping)
  else
    Result := TChartCoordinates.CreateNotLaidOut;
end;

procedure TChartRenderJob.Execute;
begin
  { A plot with no series yet is a normal state for a control that paints before its
    first AddSeries, not an error: the render fills the background and stops, and the
    explicit export entry points (SaveToPng) guard against it themselves. }
  const HasNoSeries = (FPlot.Series.Count = 0);
  if HasNoSeries then
  begin
    DrawInPart(TChartPart.Background, DrawBackground);
    Exit;
  end;

  ValidateInput;

  if IsPieOrDonut then
  begin
    { Pie/Donut have no axes at all: title/subtitle/legend/footer layout is unchanged,
      but insets are always 0 (ComputeLeftInset/ComputeRightInset/ComputeBottomAxisLabelHeight
      guard on IsPieOrDonut), and ComputeValueAxis, ComputeCategoryAxis, DrawAxisLabels,
      DrawGrid and DrawValueLabels are skipped entirely: there is no value axis, category
      axis, gridlines, or baseline for a shape with no axes. Annotations are still
      supported, so ComputeCircularAnnotationSpace gives them a coordinate space of their
      own. See SPEC.md 4.23. }
    ComputeCircularAnnotationSpace;
    PerformLayout;
    BuildGeometry;
    BuildSeriesRenderer;
    DrawInPart(TChartPart.Plot, DrawSeries);
    DrawInPart(TChartPart.Annotations, DrawAnnotations);
    DrawInPart(TChartPart.Source, DrawFooter);
    Exit;
  end;

  ComputeValueAxis(UnknownAxisLength, NoLabelPitch);
  ComputeCategoryAxis;
  PerformLayout;
  BuildGeometry;
  BuildSeriesRenderer;
  DrawAxisLabels;
  DrawInPart(TChartPart.RangeOverlays, DrawRangeOverlays);
  DrawGrid;
  DrawInPart(TChartPart.Plot, DrawSeries);
  DrawInPart(TChartPart.ValueLabels, DrawValueLabels);
  DrawInPart(TChartPart.Annotations, DrawAnnotations);
  DrawInPart(TChartPart.Source, DrawFooter);
end;

function TChartRenderJob.BuildScaledStyle(const Style: TChartStyle): TChartStyle;
begin
  Result := Style;
  Result.TitleFontSize := Style.TitleFontSize * Style.ScaleFactor;
  Result.SubtitleFontSize := Style.SubtitleFontSize * Style.ScaleFactor;
  Result.LegendFontSize := Style.LegendFontSize * Style.ScaleFactor;
  Result.AxisFontSize := Style.AxisFontSize * Style.ScaleFactor;
  Result.CaptionFontSize := Style.CaptionFontSize * Style.ScaleFactor;
  Result.GridLineWidth := Style.GridLineWidth * Style.ScaleFactor;
  Result.BaselineWidth := Style.BaselineWidth * Style.ScaleFactor;
  Result.SeriesLineWidth := Style.SeriesLineWidth * Style.ScaleFactor;
  Result.ScatterPointRadius := Style.ScatterPointRadius * Style.ScaleFactor;
  Result.MinBubbleRadius := Style.MinBubbleRadius * Style.ScaleFactor;
  Result.MaxBubbleRadius := Style.MaxBubbleRadius * Style.ScaleFactor;
  Result.ValueLabelBorderWidth := Style.ValueLabelBorderWidth * Style.ScaleFactor;
  Result.MarkBorderWidth := Style.MarkBorderWidth * Style.ScaleFactor;
end;

/// <summary>
/// Checks that the plot's data fits the shape its kind draws. Which check applies follows
/// from <c>TChartKindTraits</c> rather than from a list of kinds repeated here, so a new
/// kind is validated the way its traits say it should be instead of silently falling
/// through to the category check.
/// </summary>
procedure TChartRenderJob.ValidateInput;
begin
  if TChartKindTraits.IsCircular(FPlot.Kind) then
    ValidatePieSeries
  else if TChartKindTraits.HasEndValues(FPlot.Kind) then
    ValidatePairedSeries(KindName)
  else if TChartKindTraits.UsesContinuousX(FPlot.Kind) then
    ValidateLineSeries
  else
    ValidateCategorySeries;
end;

/// <summary>The plot's chart kind as it is written in <c>TChartKind</c>, for error messages.</summary>
function TChartRenderJob.KindName: string;
begin
  Result := GetEnumName(TypeInfo(TChartKind), Ord(FPlot.Kind));
end;

procedure TChartRenderJob.ValidateCategorySeries;
begin
  for var CurrentSeries in FPlot.Series do
  begin
    ValidateSeriesLength(CurrentSeries);
  end;
end;

procedure TChartRenderJob.ValidateSeriesLength(const Series: TChartSeries);
begin
  const CategoryCount = Length(FPlot.Categories);
  const HasMismatch = (Length(Series.Values) <> CategoryCount);
  if HasMismatch then
    raise EChart4DException.CreateFmt(SSeriesValueCountMismatch,
                                      [Series.Name, Length(Series.Values), CategoryCount, CategoryWord(CategoryCount)]);
end;

/// <summary>
/// Validates the single series of a kind that reads <c>EndValues</c> as the second end of
/// every data point: its values have to match the categories, and its two ends each other.
/// <c>KindName</c> names the kind in the error message.
/// </summary>
procedure TChartRenderJob.ValidatePairedSeries(const KindName: string);
begin
  const PairedSeries = FPlot.Series[0];
  ValidateSeriesLength(PairedSeries);

  const HasEndMismatch = (Length(PairedSeries.Values) <> Length(PairedSeries.EndValues));
  if HasEndMismatch then
    raise EChart4DException.CreateFmt(SPairedValueCountMismatch,
                                      [KindName, Length(PairedSeries.Values), Length(PairedSeries.EndValues)]);
end;

procedure TChartRenderJob.ValidatePieSeries;
begin
  const HasSingleSeries = (FPlot.Series.Count = 1);
  if not HasSingleSeries then
    raise EChart4DException.CreateFmt(SPieRequiresSingleSeries, [FPlot.Series.Count]);

  const PieSeries = FPlot.Series[0];
  ValidateSeriesLength(PieSeries);

  for var Value in PieSeries.Values do
  begin
    if Value < 0 then
      raise EChart4DException.CreateFmt(SPieValuesMustBeNonNegative, [Value]);
  end;
end;

procedure TChartRenderJob.ValidateLineSeries;
begin
  const IsScatter = (FPlot.Kind = TChartKind.Scatter);
  for var CurrentSeries in FPlot.Series do
  begin
    ValidateLineSeriesLength(CurrentSeries);
    if CurrentSeries.IsRangeBand then
      ValidateBandSeriesLength(CurrentSeries);
    if IsScatter then
      ValidateSeriesSizesLength(CurrentSeries);
  end;
end;

procedure TChartRenderJob.ValidateLineSeriesLength(const Series: TChartSeries);
begin
  const HasExplicitX = (Length(Series.XValues) > 0);
  if HasExplicitX then
  begin
    const HasXYMismatch = (Length(Series.XValues) <> Length(Series.Values));
    if HasXYMismatch then
      raise EChart4DException.CreateFmt(SXYValueCountMismatch,
                                        [Series.Name, Length(Series.XValues), Length(Series.Values)]);
  end
  else
  begin
    const CategoryCount = Length(FPlot.Categories);
    const HasCategories = (CategoryCount > 0);
    const HasCategoryMismatch = HasCategories and (Length(Series.Values) <> CategoryCount);
    if HasCategoryMismatch then
      raise EChart4DException.CreateFmt(SSeriesValueCountMismatch,
                                        [Series.Name, Length(Series.Values), CategoryCount, CategoryWord(CategoryCount)]);
  end;
end;

procedure TChartRenderJob.ValidateBandSeriesLength(const Series: TChartSeries);
begin
  const HasMismatch = (Length(Series.Values) <> Length(Series.EndValues));
  if HasMismatch then
    raise EChart4DException.CreateFmt(SBandValueCountMismatch,
                                      [Series.Name, Length(Series.Values), Length(Series.EndValues)]);
end;

procedure TChartRenderJob.ValidateSeriesSizesLength(const Series: TChartSeries);
begin
  const HasSizes = (Length(Series.Sizes) > 0);
  if not HasSizes then
    Exit;

  const HasMismatch = (Length(Series.Sizes) <> Length(Series.Values));
  if HasMismatch then
    raise EChart4DException.CreateFmt(SSeriesSizeCountMismatch,
                                      [Series.Name, Length(Series.Values), Length(Series.Sizes)]);
end;

function TChartRenderJob.CategoryWord(const Count: Integer): string;
begin
  if Count = 1 then
    Result := 'y'
  else
    Result := 'ies';
end;

function TChartRenderJob.IsPieOrDonut: Boolean;
begin
  Result := TChartKindTraits.IsCircular(FPlot.Kind);
end;

/// <summary>
/// Gives a Pie/Donut chart, which has no axes, a coordinate space for its annotations:
/// X is the 0-based category index, exactly as on any other category chart, and Y is a
/// fraction of the plot height (0 = bottom edge, 1 = top edge), since a shape without a
/// value axis has no data scale to place an annotation on.
/// </summary>
procedure TChartRenderJob.ComputeCircularAnnotationSpace;
begin
  FCategoryCount := Length(FPlot.Categories);
  FValueRange := TValueRange.Create(0, 1);
end;

procedure TChartRenderJob.ComputeValueAxis(const AxisLength, LabelPitch: Single);
begin
  const AxisEngine = TValueAxisEngine.Create(FPlot);
  try
    const Range = AxisEngine.Compute(AxisLength, LabelPitch);
    FValueRange := TValueRange.Create(Range.Min, Range.Max);
    FDataRange := Range.DataRange;
    FValueBreaks := Range.Breaks;
    FValueBreakLabels := Range.BreakLabels;
  finally
    AxisEngine.Free;
  end;
end;

function TChartRenderJob.MapValue(const Value: Double): Single;
begin
  Result := FGeometry.MapValue(Value);
end;

procedure TChartRenderJob.ComputeCategoryAxis;
begin
  FIsContinuousX := TChartKindTraits.UsesContinuousX(FPlot.Kind);
  if FIsContinuousX then
    ComputeContinuousXAxis
  else
    ComputeDiscreteCategoryAxis;
end;

procedure TChartRenderJob.ComputeDiscreteCategoryAxis;
begin
  FCategoryLabels := FPlot.Categories;
  FCategoryCount := Length(FCategoryLabels);
end;

procedure TChartRenderJob.ComputeContinuousXAxis;
begin
  const DataRange = ComputeXDataRange;
  const AutomaticRange = DataRange.WithOffsets(FPlot.XAxis);
  const FinalRange = AutomaticRange.WithOverrides(FPlot.XAxis);
  FXPointLabelOptions := FPlot.XAxis;

  const UsesNiceBreaks = (not FPlot.XAxis.HasManualBreaks) and (not FPlot.XAxis.IsDateAxis);
  if UsesNiceBreaks then
    ComputeNiceXAxis(FinalRange)
  else
    ComputeManualOrDateXAxis(FinalRange);
end;

procedure TChartRenderJob.ComputeNiceXAxis(const Range: TValueRange);
begin
  const NiceRange = TAxisScale.NiceAxisRange(Range, FPlot.XAxis);

  FXRange := NiceRange.Range;
  FXBreaks := NiceRange.Breaks;
  FXBreakLabels := TAxisScale.BuildLabels(FXBreaks, FPlot.XAxis);
end;

procedure TChartRenderJob.ComputeManualOrDateXAxis(const Range: TValueRange);
begin
  FXRange := Range;

  { A DateMode of Auto is resolved exactly once, from the data range, and that one
    concrete mode drives both break placement and label formatting: re-resolving from the
    break span could pick a different granularity near a threshold. See SPEC.md 4.16. }
  var LabelOptions := FPlot.XAxis;
  if FPlot.XAxis.IsDateAxis then
  begin
    LabelOptions.DateMode := TAxisScale.ResolveDateMode(Range.Min, Range.Max, FPlot.XAxis.DateMode);
    FXPointLabelOptions.DateMode := TAxisScale.PointDateMode(AllXValues, LabelOptions.DateMode);
  end;

  if FPlot.XAxis.HasManualBreaks then
    FXBreaks := FPlot.XAxis.Breaks
  else
    FXBreaks := TAxisScale.DateBreaks(Range.Min, Range.Max, LabelOptions.DateMode);

  FXBreakLabels := TAxisScale.BuildLabels(FXBreaks, LabelOptions);
end;

function TChartRenderJob.ComputeXDataRange: TValueRange;
begin
  Result := TValueRange.Empty;
  Result.Extend(AllXValues);
end;

function TChartRenderJob.AllXValues: TArray<Double>;
begin
  Result := [];
  for var CurrentSeries in FPlot.Series do
  begin
    Result := Result + TChartGeometry.EffectiveXValues(CurrentSeries);
  end;
end;

procedure TChartRenderJob.PerformLayout;
begin
  DrawInPart(TChartPart.Background, DrawBackground);

  var ContentRect := MarginBounds;
  ContentRect.Top := DrawTitleAndSubtitle(ContentRect);
  ContentRect.Bottom := ContentRect.Bottom - ComputeFooterHeight;

  const LegendEngine = TLegendEngine.Create(FPlot, FCanvas, FStyle);
  try
    const LegendItems = LegendEngine.BuildItems;
    const HasEnoughItems = ((Length(LegendItems) > 1) or
                            (FPlot.LegendForSingleItem and (Length(LegendItems) = 1)));
    const ShowLegend = ((FPlot.LegendPosition <> TLegendPosition.None) and HasEnoughItems);
    if ShowLegend then
    begin
      BeginPart(TChartPart.Legend);
      ContentRect := LegendEngine.ApplyLayout(ContentRect, LegendItems);
      EndPart;
    end;
  finally
    LegendEngine.Free;
  end;

  FPlotFrame := ComputePlotBounds(ContentRect);
  FitValueAxisToPlotFrame(ContentRect);
  FPlotBounds := InsetForLineEndLabels(FPlotFrame);
end;

procedure TChartRenderJob.DrawBackground;
begin
  FCanvas.FillBackground(FWidth, FHeight, FStyle.BackgroundColor);
end;

procedure TChartRenderJob.DrawInPart(const Part: TChartPart; const Draw: TProc);
begin
  BeginPart(Part);
  Draw;
  EndPart;
end;

procedure TChartRenderJob.BeginPart(const Part: TChartPart);
begin
  if Assigned(FPartCanvas) then
    FPartCanvas.BeginPart(Part);
end;

procedure TChartRenderJob.EndPart;
begin
  if Assigned(FPartCanvas) then
    FPartCanvas.EndPart;
end;

function TChartRenderJob.ValueAxisPart: TChartPart;
begin
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  if IsHorizontal then
    Exit(TChartPart.AxisX);

  Result := TChartPart.AxisY;
end;

function TChartRenderJob.CategoryAxisPart: TChartPart;
begin
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  if IsHorizontal then
    Exit(TChartPart.AxisY);

  Result := TChartPart.AxisX;
end;

function TChartRenderJob.DrawTitleAndSubtitle(const ContentRect: TRectF): Single;
begin
  Result := ContentRect.Top;

  const MaxWidth = ContentRect.Width;

  const HasTitle = (FPlot.Title <> '');
  if HasTitle then
    Result := DrawTitle(ContentRect.Left, Result, MaxWidth);

  const HasSubtitle = (FPlot.Subtitle <> '');
  if HasSubtitle then
    Result := DrawSubtitle(ContentRect.Left, Result, MaxWidth);
end;

function TChartRenderJob.DrawTitle(const X, Y, MaxWidth: Single): Single;
begin
  const TextStyle = TChartTextStyle.Create(FStyle.FontName, FStyle.TitleFontSize, True, FStyle.TitleColor);
  BeginPart(TChartPart.Title);
  Result := DrawWrappedTextBlock(X, Y, MaxWidth, FPlot.Title, TextStyle, FPlot.TitleAlignment);
  EndPart;
end;

function TChartRenderJob.DrawSubtitle(const X, Y, MaxWidth: Single): Single;
begin
  const Margin = 9 * FStyle.ScaleFactor;
  const TextStyle = TChartTextStyle.Create(FStyle.FontName, FStyle.SubtitleFontSize, False, FStyle.TextColor);
  BeginPart(TChartPart.Subtitle);
  const TextTop = DrawWrappedTextBlock(X, Y + Margin, MaxWidth, FPlot.Subtitle, TextStyle, FPlot.SubtitleAlignment);
  EndPart;
  Result := TextTop + Margin;
end;

function TChartRenderJob.DrawWrappedTextBlock(const X, Y, MaxWidth: Single; const Text: string;
                                              const TextStyle: TChartTextStyle; const Alignment: TTextAlignH): Single;
begin
  const Lines = WrapTextLines(Text, TextStyle, MaxWidth);
  const LineHeight = FCanvas.MeasureText(LineHeightSampleText, TextStyle).Height;
  const LineX = AnchorX(X, MaxWidth, Alignment);

  var LineTop := Y;
  for var Line in Lines do
  begin
    FCanvas.DrawText(LineX, LineTop, Line, TextStyle, Alignment, TTextAlignV.Top);
    LineTop := LineTop + LineHeight;
  end;

  Result := LineTop;
end;

function TChartRenderJob.AnchorX(const Left, Width: Single; const Alignment: TTextAlignH): Single;
begin
  case Alignment of
    TTextAlignH.Left   : Result := Left;
    TTextAlignH.Center : Result := Left + Width / 2;
    TTextAlignH.Right  : Result := Left + Width;
  else
    raise ENotSupportedException.CreateFmt('Unsupported text alignment: %d', [Ord(Alignment)]);
  end;
end;

function TChartRenderJob.WrapTextLines(const Text: string; const TextStyle: TChartTextStyle;
                                       const MaxWidth: Single): TArray<string>;
begin
  Result := [];

  const Words = Text.Split([' ']);
  var CurrentLine := '';
  for var Word in Words do
  begin
    const IsFirstWordOnLine = (CurrentLine = '');
    var Candidate := Word;
    if not IsFirstWordOnLine then
      Candidate := CurrentLine + ' ' + Word;
    const CandidateFits = (FCanvas.MeasureText(Candidate, TextStyle).Width <= MaxWidth);

    if CandidateFits or IsFirstWordOnLine then
      CurrentLine := Candidate
    else
    begin
      Result := Result + [CurrentLine];
      CurrentLine := Word;
    end;
  end;

  Result := Result + [CurrentLine];
end;

function TChartRenderJob.ComputeFooterHeight: Single;
begin
  if HasFooterContent then
    Result := 2.2 * FStyle.CaptionFontSize
  else
    Result := 0;
end;

/// <summary>
/// Whether the chart has anything to put in a footer: a source text or a logo. The
/// single source of truth for both the layout pass, which reserves the footer's height,
/// and the draw pass, which decides whether to draw it at all.
/// </summary>
function TChartRenderJob.HasFooterContent: Boolean;
begin
  Result := (FPlot.Source <> '') or (FPlot.LogoFilePath <> '');
end;

function TChartRenderJob.ComputePlotBounds(const ContentRect: TRectF): TRectF;
begin
  Result := ContentRect;
  Result.Left := Result.Left + ComputeLeftInset;
  Result.Right := Result.Right - ComputeRightInset;
  Result.Top := Result.Top + ComputeTopInset;
  Result.Bottom := Result.Bottom - Max(ComputeBottomAxisLabelHeight, ComputeFooterClearance);

  const BubbleInset = ComputeBubbleRadiusInset;
  if BubbleInset > 0 then
  begin
    Result.Left := Result.Left + BubbleInset;
    Result.Right := Result.Right - BubbleInset;
    Result.Top := Result.Top + BubbleInset;
    Result.Bottom := Result.Bottom - BubbleInset;
  end;
end;

/// <summary>
/// Room above the plot area for the topmost value-axis label. A label is centred on its
/// gridline, so half of it sits above that line. A scale with headroom above the data keeps
/// its highest break clear of the top edge by itself, while a scale that snaps its range
/// outward to round values, as a logarithmic one does, puts a break exactly on the edge
/// where its label would reach into the subtitle. Half a line of axis text is reserved in
/// that case only, so a scale that does not need it pays nothing for it.
/// </summary>
function TChartRenderJob.ComputeTopInset: Single;
begin
  if IsPieOrDonut then
    Exit(0);

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const AxisVisible = LeftEdgeAxisVisible(IsHorizontal);
  if IsHorizontal or not AxisVisible then
    Exit(0);

  const HasBreaks = (Length(FValueBreaks) > 0);
  if not HasBreaks then
    Exit(0);

  const HighestBreak = FValueBreaks[High(FValueBreaks)];
  const TopBreakSitsOnTheEdge = (HighestBreak >= FValueRange.Max);
  if not TopBreakSitsOnTheEdge then
    Exit(0);

  Result := FCanvas.MeasureText(LineHeightSampleText, AxisTextStyle).Height / 2;
end;

/// <summary>
/// The space kept between the plot area and the footer separator: the same space the axis
/// labels of a chart keep above it. A chart without bottom axis labels, such as a pie or a
/// chart whose bottom axis is hidden, would otherwise draw right up to the separator.
/// </summary>
function TChartRenderJob.ComputeFooterClearance: Single;
begin
  if HasFooterContent then
    Result := BottomLabelMarginBelow
  else
    Result := 0;
end;

function TChartRenderJob.ComputeLeftInset: Single;
begin
  if IsPieOrDonut then
    Exit(0);

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const AxisVisible = LeftEdgeAxisVisible(IsHorizontal);
  if not AxisVisible then
    Exit(0);

  const Labels = LeftEdgeLabels(IsHorizontal);
  Result := WidestLabelWidth(Labels, AxisTextStyle) + LeftLabelGap;
end;

function TChartRenderJob.ComputeRightInset: Single;
begin
  if IsPieOrDonut then
    Exit(0);

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const AxisVisible = BottomEdgeAxisVisible(IsHorizontal);
  if not AxisVisible then
    Exit(0);

  const Labels = BottomEdgeLabels(IsHorizontal);
  const HasLabels = (Length(Labels) > 0);
  if not HasLabels then
    Exit(0);

  const LastLabelWidth = FCanvas.MeasureText(Labels[High(Labels)], AxisTextStyle).Width;
  Result := LastLabelWidth / 2;
end;

/// <summary>
/// How far the largest bubble overhangs the point it is centred on. The plot area is
/// pulled in by that much so a bubble at the edge of the data still fits inside the chart.
/// Asked of the scatter renderer rather than recomputed here, so the inset can never be
/// based on a different radius than the one actually drawn.
/// </summary>
function TChartRenderJob.ComputeBubbleRadiusInset: Single;
begin
  Result := 0;
  const IsScatter = (FPlot.Kind = TChartKind.Scatter);
  if not IsScatter then
    Exit;

  var SizeDomain := TValueRange.Empty;
  for var CurrentSeries in FPlot.Series do
  begin
    SizeDomain.Extend(CurrentSeries.Sizes);
  end;

  for var CurrentSeries in FPlot.Series do
  begin
    for var PointIndex := 0 to High(CurrentSeries.Sizes) do
    begin
      Result := Max(Result, TScatterSeriesRenderer.PointDrawRadius(FStyle, CurrentSeries, PointIndex, SizeDomain));
    end;
  end;
end;

/// <summary>
/// Computes the value axis again now that the layout knows how long it is, so a short axis
/// aims for fewer breaks than the default, and lays the plot frame out again for the
/// labels of those breaks. An axis with room for the default breaks gets exactly the same
/// breaks, and so the same frame, as before. Nothing changes for a chart without a value
/// axis or with hidden value labels, whose breaks only place gridlines.
/// </summary>
procedure TChartRenderJob.FitValueAxisToPlotFrame(const ContentRect: TRectF);
begin
  const HasValueAxisLabels = ((not IsPieOrDonut) and FPlot.YAxis.Visible);
  if not HasValueAxisLabels then
    Exit;

  const AxisLength = ValueAxisLength;
  const LabelPitch = ValueAxisLabelPitch;
  ComputeValueAxis(AxisLength, LabelPitch);
  FPlotFrame := ComputePlotBounds(ContentRect);
end;

function TChartRenderJob.ValueAxisLength: Single;
begin
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  if IsHorizontal then
    Result := FPlotFrame.Width
  else
    Result := FPlotFrame.Height;
end;

/// <summary>
/// The distance two neighbouring breaks need for their labels to keep
/// <c>AxisLabelGap</c> between them, whichever two labels they are.
/// </summary>
function TChartRenderJob.ValueAxisLabelPitch: Single;
begin
  var LargestExtent: Single := 0;
  for var LabelText in FValueBreakLabels do
  begin
    const Extent = ValueAxisLabelExtent(LabelText);
    LargestExtent := Max(LargestExtent, Extent);
  end;

  Result := LargestExtent + AxisLabelGap;
end;

/// <summary>
/// The room a value axis label takes along the axis: the height of its ink beside a
/// vertical axis, since the line spacing above and below the digits leaves neighbouring
/// labels readable, and its width under a horizontal one.
/// </summary>
function TChartRenderJob.ValueAxisLabelExtent(const LabelText: string): Single;
begin
  const TextStyle = AxisTextStyle;
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  if not IsHorizontal then
    Exit(TextInkHeight(LabelText, TextStyle));

  const TextSize = FCanvas.MeasureText(LabelText, TextStyle);
  Result := TextSize.Width;
end;

/// <summary>
/// The height of the glyphs of <c>Text</c>, from a canvas that measures ink
/// (<c>IChartTextInkMeasurer</c>), or the height of its text line from one that does not
/// or that finds no ink.
/// </summary>
function TChartRenderJob.TextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
begin
  Result := 0;
  var InkMeasurer: IChartTextInkMeasurer;
  if Supports(FCanvas, IChartTextInkMeasurer, InkMeasurer) then
    Result := InkMeasurer.MeasureTextInkHeight(Text, TextStyle);

  const HasInk = (Result > 0);
  if HasInk then
    Exit;

  const TextSize = FCanvas.MeasureText(Text, TextStyle);
  Result := TextSize.Height;
end;

/// <summary>
/// The plot area pulled in from <c>PlotFrame</c> so the first and last value label of a
/// line can sit before and after it rather than on it. The right edge already keeps half
/// of the last X-axis label clear, so only what the labels need beyond that is added.
/// </summary>
function TChartRenderJob.InsetForLineEndLabels(const PlotFrame: TRectF): TRectF;
begin
  Result := PlotFrame;
  Result.Left := Result.Left + LineEndLabelRoom(True);
  Result.Right := Result.Right - Max(0, LineEndLabelRoom(False) - ComputeRightInset);
end;

/// <summary>
/// The room the value labels of a line chart need before its first points, or after its
/// last points: the widest of those labels, its box, and the gap to the point. Zero when
/// no value labels are shown, for kinds other than <c>Line</c> and <c>Area</c>, and in a
/// horizontal chart, whose lines start at the top rather than at the left.
/// </summary>
function TChartRenderJob.LineEndLabelRoom(const AtStart: Boolean): Single;
begin
  Result := 0;

  const HasValueLabels = (FPlot.ValueLabels <> TValueLabelMode.None);
  const IsLineKind = (FPlot.Kind in [TChartKind.Line, TChartKind.Area]);
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const NeedsRoom = (HasValueLabels and IsLineKind and not IsHorizontal);
  if not NeedsRoom then
    Exit;

  var WidestLabel: Single := 0;
  for var CurrentSeries in FPlot.Series do
  begin
    const HasLineEnds = (not CurrentSeries.IsRangeBand) and (Length(CurrentSeries.Values) > 1);
    if not HasLineEnds then
      Continue;

    var EndValue: Double;
    if AtStart then
      EndValue := CurrentSeries.Values[0]
    else
      EndValue := CurrentSeries.Values[High(CurrentSeries.Values)];

    const LabelWidth = FCanvas.MeasureText(ValueLabelText(EndValue), AxisTextStyle).Width;
    WidestLabel := Max(WidestLabel, LabelWidth);
  end;

  const HasLabels = (WidestLabel > 0);
  if HasLabels then
    Result := WidestLabel + (2 * LabelBoxPaddingAtReferenceScale + FPlot.ValueLabelDistance) * FStyle.ScaleFactor;
end;

function TChartRenderJob.LeftEdgeAxisVisible(const IsHorizontal: Boolean): Boolean;
begin
  if IsHorizontal then
    Result := FPlot.XAxis.Visible
  else
    Result := FPlot.YAxis.Visible;
end;

/// <summary>The labels drawn along the category axis, however that axis is built.</summary>
function TChartRenderJob.CategoryAxisLabels: TArray<string>;
begin
  if FIsContinuousX then
    Result := FXBreakLabels
  else
    Result := FCategoryLabels;
end;

/// <summary>
/// The labels running down the left edge of the plot. A horizontal chart runs its
/// categories down that edge and its values along the bottom; a vertical one is the other
/// way round.
/// </summary>
function TChartRenderJob.LeftEdgeLabels(const IsHorizontal: Boolean): TArray<string>;
begin
  if IsHorizontal then
    Result := CategoryAxisLabels
  else
    Result := FValueBreakLabels;
end;

/// <summary>The labels running along the bottom edge, the counterpart of <c>LeftEdgeLabels</c>.</summary>
function TChartRenderJob.BottomEdgeLabels(const IsHorizontal: Boolean): TArray<string>;
begin
  if IsHorizontal then
    Result := FValueBreakLabels
  else
    Result := CategoryAxisLabels;
end;

function TChartRenderJob.ComputeBottomAxisLabelHeight: Single;
begin
  if IsPieOrDonut then
    Exit(0);

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const AxisVisible = BottomEdgeAxisVisible(IsHorizontal);
  if not AxisVisible then
    Exit(0);

  { A staggered category axis, which only a vertical chart has, spends its extra row here.
    The room is reserved whenever the layout is selected, whether or not a label actually
    reaches the second row: a plot area that grew and shrank by a line of text as the data
    or the window changed would be worse than one that is a line shorter throughout. }
  const ExtraRows = CategoryLabelRowCount - 1;

  const SampleSize = FCanvas.MeasureText('0', AxisTextStyle);
  Result := BottomLabelMarginAbove + SampleSize.Height + (ExtraRows * CategoryLabelRowPitch) +
            BottomLabelMarginBelow;
end;

function TChartRenderJob.BottomEdgeAxisVisible(const IsHorizontal: Boolean): Boolean;
begin
  if IsHorizontal then
    Result := FPlot.YAxis.Visible
  else
    Result := FPlot.XAxis.Visible;
end;

function TChartRenderJob.WidestLabelWidth(const Labels: TArray<string>; const TextStyle: TChartTextStyle): Single;
begin
  Result := 0;
  for var LabelText in Labels do
  begin
    const TextSize = FCanvas.MeasureText(LabelText, TextStyle);
    Result := Max(Result, TextSize.Width);
  end;
end;

function TChartRenderJob.AxisTextStyle: TChartTextStyle;
begin
  Result := TChartTextStyle.Create(FStyle.FontName, FStyle.AxisFontSize, False, FStyle.TextColor);
end;

function TChartRenderJob.LeftLabelGap: Single;
begin
  Result := 8 * FStyle.ScaleFactor;
end;

function TChartRenderJob.BottomLabelMarginAbove: Single;
begin
  Result := 5 * FStyle.ScaleFactor;
end;

/// <summary>
/// Where a value-axis label ends, to the left of the plot area. The plot area is inset for
/// a mark that can overhang its edge, a bubble being the kind that does. Labels belong to
/// the frame around the plot rather than to the plot itself, so that inset is taken off
/// again here: otherwise the labels would move inward with the plot and the overhanging
/// mark would come to rest on top of them.
/// </summary>
function TChartRenderJob.AxisLabelRightEdge: Single;
begin
  Result := FPlotFrame.Left - LeftLabelGap - ComputeBubbleRadiusInset;
end;

/// <summary>Where a label under the plot area starts, the counterpart of
/// <c>AxisLabelRightEdge</c> for the bottom edge.</summary>
function TChartRenderJob.AxisLabelTopEdge: Single;
begin
  Result := FPlotBounds.Bottom + BottomLabelMarginAbove + ComputeBubbleRadiusInset;
end;

function TChartRenderJob.BottomLabelMarginBelow: Single;
begin
  Result := 10 * FStyle.ScaleFactor;
end;

procedure TChartRenderJob.BuildGeometry;
begin
  FGeometry := TChartGeometry.Create(FPlot, FCategoryCount);
  FGeometry.Build(FPlotBounds, FValueRange, FXRange);
end;

function TChartRenderJob.CategoryCenter(const Index: Integer): Single;
begin
  Result := FGeometry.CategoryCenter(Index);
end;

function TChartRenderJob.CategoryValuePoint(const CategoryPixel: Single; const Value: Double): TPointF;
begin
  Result := FGeometry.CategoryValuePoint(CategoryPixel, Value);
end;

procedure TChartRenderJob.DrawAxisLabels;
begin
  DrawInPart(ValueAxisPart, DrawValueAxisLabels);
  DrawInPart(CategoryAxisPart, DrawCategoryAxisLabels);
end;

/// <summary>
/// Draws the label of every break, or of every second, third and so on when neighbouring
/// labels would otherwise come closer than <c>AxisLabelGap</c>. Each break keeps its
/// gridline either way (<c>DrawGridlines</c>).
/// </summary>
procedure TChartRenderJob.DrawValueAxisLabels;
begin
  if not FPlot.YAxis.Visible then
    Exit;

  const TextStyle = AxisTextStyle;
  const Stride = ValueAxisLabelStride;
  for var Index := 0 to High(FValueBreaks) do
  begin
    if not IsValueAxisLabelDrawn(Index, Stride) then
      Continue;

    const Pixel = MapValue(FValueBreaks[Index]);
    DrawValueAxisLabel(Pixel, FValueBreakLabels[Index], TextStyle);
  end;
end;

/// <summary>
/// The smallest stride at which at least two drawn labels keep their distance: 1 draws
/// every label. When not even the first and last label fit, only the first break keeps one.
/// </summary>
function TChartRenderJob.ValueAxisLabelStride: Integer;
begin
  const BreakCount = Length(FValueBreaks);
  for var Stride := 1 to BreakCount - 1 do
  begin
    if ValueAxisLabelsFit(Stride) then
      Exit(Stride);
  end;

  Result := Max(BreakCount, 1);
end;

/// <summary>
/// Whether <c>Stride</c> draws at least two labels and keeps every two neighbours apart. A
/// single label gives no scale, so a stride that leaves one does not fit, and the search
/// goes on to the stride that labels the first and last break.
/// </summary>
function TChartRenderJob.ValueAxisLabelsFit(const Stride: Integer): Boolean;
begin
  const NoLabelDrawn = -1;
  const MinimumLabelCount = 2;

  var PreviousIndex := NoLabelDrawn;
  var DrawnCount := 0;
  for var Index := 0 to High(FValueBreaks) do
  begin
    if not IsValueAxisLabelDrawn(Index, Stride) then
      Continue;

    const HasPrevious = (PreviousIndex <> NoLabelDrawn);
    if HasPrevious and not ValueAxisLabelsClear(PreviousIndex, Index) then
      Exit(False);

    PreviousIndex := Index;
    Inc(DrawnCount);
  end;

  Result := (DrawnCount >= MinimumLabelCount);
end;

/// <summary>
/// Whether the label of break <c>Index</c> is drawn at <c>Stride</c>. A stride that steps
/// from the first break exactly onto the last counts from the first, so both ends keep
/// their label; so does a stride past the last break, which leaves only the first. Any
/// other stride draws the breaks a whole number of strides from zero, so the labels stay
/// on round values and a zero break keeps its label.
/// </summary>
function TChartRenderJob.IsValueAxisLabelDrawn(const Index, Stride: Integer): Boolean;
begin
  const LastIndex = High(FValueBreaks);
  const CountsFromFirstBreak = ((Stride > LastIndex) or (LastIndex mod Stride = 0));
  if CountsFromFirstBreak then
    Result := (Index mod Stride = 0)
  else
    Result := ((FirstValueBreakNumber + Index) mod Stride = 0);
end;

/// <summary>
/// How many steps the first break lies from zero, a step being the distance between the
/// first two breaks. Automatic breaks are whole multiples of their step, so adding a
/// break's index gives the multiple that break is.
/// </summary>
function TChartRenderJob.FirstValueBreakNumber: Int64;
begin
  const HasTwoBreaks = (Length(FValueBreaks) >= 2);
  if not HasTwoBreaks then
    Exit(0);

  const Step = FValueBreaks[1] - FValueBreaks[0];
  if IsZero(Step) then
    Exit(0);

  Result := Round(FValueBreaks[0] / Step);
end;

function TChartRenderJob.ValueAxisLabelsClear(const FirstIndex, SecondIndex: Integer): Boolean;
begin
  const FirstPixel = MapValue(FValueBreaks[FirstIndex]);
  const SecondPixel = MapValue(FValueBreaks[SecondIndex]);
  const Distance = Abs(SecondPixel - FirstPixel);
  const FirstExtent = ValueAxisLabelExtent(FValueBreakLabels[FirstIndex]);
  const SecondExtent = ValueAxisLabelExtent(FValueBreakLabels[SecondIndex]);
  const RequiredDistance = (FirstExtent + SecondExtent) / 2 + AxisLabelGap;

  Result := (Distance >= RequiredDistance);
end;

/// <summary>
/// Draws one label beside the value axis, on whichever edge of the plot that axis runs
/// along: to the left of it, right-aligned and centred on its gridline, or under it,
/// centred on its gridline horizontally.
/// </summary>
procedure TChartRenderJob.DrawValueAxisLabel(const Pixel: Single; const LabelText: string;
                                             const TextStyle: TChartTextStyle);
begin
  if FGeometry.IsHorizontal then
    FCanvas.DrawText(Pixel, AxisLabelTopEdge, LabelText, TextStyle, TTextAlignH.Center, TTextAlignV.Top)
  else
    FCanvas.DrawText(AxisLabelRightEdge, Pixel, LabelText, TextStyle, TTextAlignH.Right, TTextAlignV.Middle);
end;

/// <summary>The counterpart of <c>DrawValueAxisLabel</c> for the category axis' edge.</summary>
procedure TChartRenderJob.DrawCategoryAxisLabel(const Pixel: Single; const LabelText: string;
                                                const TextStyle: TChartTextStyle; const Row: Integer);
begin
  { Only the bottom edge of a vertical chart ever has a second row, stepping down the page
    away from the plot; a horizontal chart's labels always have Row 0. }
  if FGeometry.IsHorizontal then
    FCanvas.DrawText(AxisLabelRightEdge, Pixel, LabelText, TextStyle, TTextAlignH.Right, TTextAlignV.Middle)
  else
    FCanvas.DrawText(Pixel, AxisLabelTopEdge + Row * CategoryLabelRowPitch, LabelText, TextStyle,
                     TTextAlignH.Center, TTextAlignV.Top);
end;

procedure TChartRenderJob.DrawCategoryAxisLabels;
begin
  if not FPlot.XAxis.Visible then
    Exit;

  if FIsContinuousX then
    DrawContinuousXLabels
  else
    DrawDiscreteCategoryLabels;
end;

procedure TChartRenderJob.DrawContinuousXLabels;
begin
  const TextStyle = AxisTextStyle;
  for var Index := 0 to High(FXBreaks) do
  begin
    DrawCategoryAxisLabel(FGeometry.MapX(FXBreaks[Index]), FXBreakLabels[Index], TextStyle, 0);
  end;
end;

procedure TChartRenderJob.DrawDiscreteCategoryLabels;
begin
  const TextStyle = AxisTextStyle;
  for var Placement in CategoryLabelPlacements do
    DrawDiscreteCategoryLabel(Placement, TextStyle);
end;

function TChartRenderJob.CategoryLabelExtent(const Index: Integer): Single;
begin
  const TextSize = FCanvas.MeasureText(FCategoryLabels[Index], AxisTextStyle);
  if FGeometry.IsHorizontal then
    Result := TextSize.Height
  else
    Result := TextSize.Width;
end;

/// <summary>
/// Whether the category labels get a second row: only for a discrete category axis along
/// the bottom of a vertical chart. A horizontal chart stacks its labels one per bar down the
/// left edge, where a second "row" would be a second column costing the plot a whole label
/// width, so it keeps the single-row rule however the setting reads.
/// </summary>
function TChartRenderJob.IsCategoryAxisStaggered: Boolean;
begin
  const IsStaggered = (FPlot.XAxis.CategoryLabelLayout = TCategoryLabelLayout.Staggered);
  const IsVertical = (FPlot.Orientation = TChartOrientation.Vertical);
  Result := IsStaggered and IsVertical and not FIsContinuousX and not IsPieOrDonut;
end;

function TChartRenderJob.CategoryLabelRowCount: Integer;
begin
  if IsCategoryAxisStaggered then
    Result := StaggeredCategoryLabelRowCount
  else
    Result := 1;
end;

/// <summary>
/// The step from one category label row to the next, downward below a vertical chart: a
/// line of axis text plus a clear gap, so the second row reads as its own line.
/// </summary>
function TChartRenderJob.CategoryLabelRowPitch: Single;
begin
  const SampleSize = FCanvas.MeasureText('0', AxisTextStyle);
  Result := SampleSize.Height + (StaggeredCategoryLabelGapAtReferenceScale * FStyle.ScaleFactor);
end;

/// <summary>
/// The clear space two neighbouring axis labels keep between them: category labels on one
/// row, or value axis labels.
/// </summary>
function TChartRenderJob.AxisLabelGap: Single;
begin
  Result := AxisLabelGapAtReferenceScale * FStyle.ScaleFactor;
end;

/// <summary>
/// Walks the categories in order and hands each label the first row it fits on, which is
/// the single-row thinning rule generalized: a label fits an empty row, or one whose last
/// label is far enough away that the two keep <c>AxisLabelGap</c> between them. A
/// label that fits no row is dropped. With one row this is the single-row rule, which
/// always keeps index 0, since nothing has been placed when index 0 is offered row 0.
/// </summary>
function TChartRenderJob.CategoryLabelPlacements: TArray<TCategoryLabelPlacement>;
begin
  Result := [];
  if FCategoryCount = 0 then
    Exit;

  const RowCount = CategoryLabelRowCount;
  const NoLabelPlaced = -1;

  var LastIndexInRow: TArray<Integer>;
  var LastExtentInRow: TArray<Single>;
  SetLength(LastIndexInRow, RowCount);
  SetLength(LastExtentInRow, RowCount);
  for var Row := 0 to RowCount - 1 do
  begin
    LastIndexInRow[Row] := NoLabelPlaced;
    LastExtentInRow[Row] := 0;
  end;

  for var Index := 0 to FCategoryCount - 1 do
  begin
    const Extent = CategoryLabelExtent(Index);

    for var Row := 0 to RowCount - 1 do
    begin
      const IsRowEmpty = (LastIndexInRow[Row] = NoLabelPlaced);
      const Distance = (Index - LastIndexInRow[Row]) * FGeometry.CategoryBand;
      const RequiredDistance = (LastExtentInRow[Row] + Extent) / 2 + AxisLabelGap;
      const Fits = IsRowEmpty or (Distance >= RequiredDistance);
      if not Fits then
        Continue;

      Result := Result + [TCategoryLabelPlacement.Create(Index, Row)];
      LastIndexInRow[Row] := Index;
      LastExtentInRow[Row] := Extent;
      Break;
    end;
  end;
end;

procedure TChartRenderJob.DrawDiscreteCategoryLabel(const Placement: TCategoryLabelPlacement;
                                                    const TextStyle: TChartTextStyle);
begin
  DrawCategoryAxisLabel(CategoryCenter(Placement.Index), FCategoryLabels[Placement.Index],
                        TextStyle, Placement.Row);
end;

procedure TChartRenderJob.DrawRangeOverlays;
begin
  for var Annotation in FPlot.Annotations do
  begin
    if Annotation.Kind = TAnnotationKind.HorizontalRangeOverlay then
      DrawHorizontalRangeOverlay(Annotation)
    else if Annotation.Kind = TAnnotationKind.VerticalRangeOverlay then
      DrawVerticalRangeOverlay(Annotation);
  end;
end;

procedure TChartRenderJob.DrawHorizontalRangeOverlay(const Annotation: TChartAnnotation);
begin
  FillRangeBand(PlotSpanAtValuePixel(MapValue(Annotation.Y)),
                PlotSpanAtValuePixel(MapValue(Annotation.Y2)), Annotation.Color);
end;

procedure TChartRenderJob.DrawVerticalRangeOverlay(const Annotation: TChartAnnotation);
begin
  FillRangeBand(PlotSpanAtCategoryPixel(FGeometry.CategoryAxisPixel(Annotation.X)),
                PlotSpanAtCategoryPixel(FGeometry.CategoryAxisPixel(Annotation.X2)), Annotation.Color);
end;

procedure TChartRenderJob.FillRangeBand(const LowPoints, HighPoints: TArray<TPointF>; const Color: TAlphaColor);
begin
  FCanvas.FillPolygon(TChartGeometry.BandPolygonPoints(LowPoints, HighPoints), Color);
end;

/// <summary>
/// The two ends of the line that crosses the whole plot area at a given value-axis pixel:
/// a gridline, the baseline, a horizontal reference line, and the edge of a shaded value
/// band are all that same line, so they are all drawn from this one span.
/// </summary>
function TChartRenderJob.PlotSpanAtValuePixel(const Pixel: Single): TArray<TPointF>;
begin
  if FGeometry.IsHorizontal then
    Result := [TPointF.Create(Pixel, FPlotFrame.Top), TPointF.Create(Pixel, FPlotFrame.Bottom)]
  else
    Result := [TPointF.Create(FPlotFrame.Left, Pixel), TPointF.Create(FPlotFrame.Right, Pixel)];
end;

/// <summary>The counterpart of <c>PlotSpanAtValuePixel</c> for the category axis.</summary>
function TChartRenderJob.PlotSpanAtCategoryPixel(const Pixel: Single): TArray<TPointF>;
begin
  if FGeometry.IsHorizontal then
    Result := [TPointF.Create(FPlotBounds.Left, Pixel), TPointF.Create(FPlotBounds.Right, Pixel)]
  else
    Result := [TPointF.Create(Pixel, FPlotBounds.Top), TPointF.Create(Pixel, FPlotBounds.Bottom)];
end;

procedure TChartRenderJob.DrawLineAcrossPlot(const Pixel: Single; const Color: TAlphaColor;
                                             const Width: Single; const Dashed: Boolean);
begin
  const Span = PlotSpanAtValuePixel(Pixel);
  FCanvas.DrawLine(Span[0].X, Span[0].Y, Span[1].X, Span[1].Y, Color, Width, Dashed);
end;

procedure TChartRenderJob.DrawLineAlongPlot(const Pixel: Single; const Color: TAlphaColor;
                                            const Width: Single; const Dashed: Boolean);
begin
  const Span = PlotSpanAtCategoryPixel(Pixel);
  FCanvas.DrawLine(Span[0].X, Span[0].Y, Span[1].X, Span[1].Y, Color, Width, Dashed);
end;

procedure TChartRenderJob.DrawGrid;
begin
  if FStyle.ShowGridlines then
    DrawInPart(TChartPart.Grid, DrawGridlines);
  if FStyle.ShowBaseline then
    DrawInPart(TChartPart.Baseline, DrawBaseline);
end;

procedure TChartRenderJob.DrawGridlines;
begin
  for var BreakValue in FValueBreaks do
  begin
    DrawGridline(BreakValue);
  end;
end;

procedure TChartRenderJob.DrawGridline(const Value: Double);
begin
  DrawLineAcrossPlot(MapValue(Value), FStyle.GridColor, FStyle.GridLineWidth, False);
end;

procedure TChartRenderJob.DrawBaseline;
begin
  const IsZeroInRange = (FValueRange.Min <= 0) and (FValueRange.Max >= 0);
  if not IsZeroInRange then
    Exit;

  DrawLineAcrossPlot(MapValue(0), FStyle.BaselineColor, FStyle.BaselineWidth, False);
end;

procedure TChartRenderJob.BuildSeriesRenderer;
begin
  var Context := Default(TChartDrawContext);
  Context.Plot := FPlot;
  Context.Canvas := FCanvas;
  Context.Style := FStyle;
  Context.Geometry := FGeometry;
  Context.HitMap := FHitMap;
  Context.Arrows := FArrows;
  Context.LabelClampBounds := MarginBounds;
  Context.XPointLabelOptions := FXPointLabelOptions;

  FSeriesRenderer := TChartSeriesRenderer.CreateFor(Context);
end;

procedure TChartRenderJob.DrawSeries;
begin
  FSeriesRenderer.Draw;
end;

procedure TChartRenderJob.DrawValueLabels;
begin
  const HasNoLabels = (FPlot.ValueLabels = TValueLabelMode.None);
  if HasNoLabels then
    Exit;

  const Candidates = SelectedValueLabelCandidates;
  const Placer = TChartLabelPlacer.Create(FCanvas, FStyle, ValueLabelClampBounds,
                                         FStyle.ValueLabelBorderColor, FStyle.ValueLabelBorderWidth,
                                         ValueLabelSpacing, ValueLabelDistance);
  try
    const Overlap = EffectiveValueLabelOverlap;
    case Overlap of
      TValueLabelOverlap.None : DrawEveryValueLabel(Placer, Candidates);
      TValueLabelOverlap.Hide : DrawClearValueLabels(Placer, Candidates);
      TValueLabelOverlap.Move : DrawMovedValueLabels(Placer, Candidates);
    else
      raise ENotSupportedException.CreateFmt('Unsupported value label overlap: %d', [Ord(Overlap)]);
    end;
  finally
    Placer.Free;
  end;
end;

/// <summary>
/// The overlap rule the value labels follow: <c>Plot.ValueLabelOverlap</c>, except that
/// <c>Move</c> falls back to <c>Hide</c> on a kind that draws bars, where a moved label
/// would cover the end of its bar.
/// </summary>
function TChartRenderJob.EffectiveValueLabelOverlap: TValueLabelOverlap;
begin
  const MovesOverBars = (FPlot.ValueLabelOverlap = TValueLabelOverlap.Move) and
                        TChartKindTraits.DrawsBars(FPlot.Kind);
  if MovesOverBars then
    Exit(TValueLabelOverlap.Hide);

  Result := FPlot.ValueLabelOverlap;
end;

/// <summary>
/// The candidates that get a value label, in the fixed order of SPEC.md 4.12: group by
/// group, and within a group in the order of its points.
/// </summary>
function TChartRenderJob.SelectedValueLabelCandidates: TArray<TValueLabelCandidate>;
begin
  Result := [];
  for var Group in FSeriesRenderer.BuildValueLabelGroups do
  begin
    Result := Result + SelectValueLabelCandidates(Group, FPlot.ValueLabels);
  end;
end;

function TChartRenderJob.SelectValueLabelCandidates(const Group: TArray<TValueLabelCandidate>;
                                                     const Mode: TValueLabelMode): TArray<TValueLabelCandidate>;
begin
  const HasNoCandidates = (Length(Group) = 0);
  case Mode of
    TValueLabelMode.All :
      Result := Group;
    TValueLabelMode.FirstAndLast :
      if HasNoCandidates then
        Result := []
      else if Length(Group) = 1 then
        Result := [Group[0]]
      else
        Result := [Group[0], Group[High(Group)]];
    TValueLabelMode.Extremes :
      begin
        if HasNoCandidates then
        begin
          Result := [];
          Exit;
        end;

        var MinIndex := 0;
        var MaxIndex := 0;
        for var Index := 1 to High(Group) do
        begin
          if Group[Index].Value < Group[MinIndex].Value then
            MinIndex := Index;
          if Group[Index].Value > Group[MaxIndex].Value then
            MaxIndex := Index;
        end;

        if MinIndex = MaxIndex then
          Result := [Group[MinIndex]]
        else if MinIndex < MaxIndex then
          Result := [Group[MinIndex], Group[MaxIndex]]
        else
          Result := [Group[MaxIndex], Group[MinIndex]];
      end;
  else
    raise ENotSupportedException.CreateFmt('Unsupported value label mode: %d', [Ord(Mode)]);
  end;
end;

procedure TChartRenderJob.DrawEveryValueLabel(const Placer: TChartLabelPlacer;
                                              const Candidates: TArray<TValueLabelCandidate>);
begin
  for var Candidate in Candidates do
  begin
    const LabelText = ValueLabelText(Candidate.Value);
    const TextStyle = ValueLabelTextStyle(Candidate);
    const Directions = FittingDirections(Placer, Candidate, LabelText, TextStyle);
    Placer.DrawBeside(Candidate.MarkPoint, Directions, LabelText, TextStyle);
  end;
end;

procedure TChartRenderJob.DrawClearValueLabels(const Placer: TChartLabelPlacer;
                                               const Candidates: TArray<TValueLabelCandidate>);
begin
  for var Candidate in Candidates do
  begin
    const LabelText = ValueLabelText(Candidate.Value);
    const TextStyle = ValueLabelTextStyle(Candidate);
    const Directions = FittingDirections(Placer, Candidate, LabelText, TextStyle);
    Placer.DrawBesideIfClear(Candidate.MarkPoint, Directions, LabelText, TextStyle);
  end;
end;

/// <summary>
/// Works out where every label wants to be first, then lets <c>TValueLabelSpreader</c> move
/// the ones that collide apart along the value axis, and draws the ones that fit.
/// </summary>
procedure TChartRenderJob.DrawMovedValueLabels(const Placer: TChartLabelPlacer;
                                               const Candidates: TArray<TValueLabelCandidate>);
begin
  var Labels: TArray<TValueLabelBox>;
  SetLength(Labels, Length(Candidates));
  for var Index := 0 to High(Candidates) do
  begin
    const Candidate = Candidates[Index];
    const LabelText = ValueLabelText(Candidate.Value);
    const TextStyle = ValueLabelTextStyle(Candidate);
    const Directions = FittingDirections(Placer, Candidate, LabelText, TextStyle);
    Labels[Index].MarkPoint := Candidate.MarkPoint;
    Labels[Index].Box := Placer.BesideBox(Candidate.MarkPoint, Directions, LabelText, TextStyle);
  end;

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const Spreader = TValueLabelSpreader.Create(IsHorizontal, ValueLabelClampBounds, ValueLabelSpacing);
  try
    for var SpreadBox in Spreader.Spread(Labels) do
    begin
      const Candidate = Candidates[SpreadBox.Index];
      Placer.DrawInBox(SpreadBox.Box, ValueLabelText(Candidate.Value), ValueLabelTextStyle(Candidate));
    end;
  finally
    Spreader.Free;
  end;
end;

/// <summary>
/// The directions the label of <c>Candidate</c> may take: all of them, or all but the first
/// when its box would reach further than the candidate's room or be wider than its room
/// across, which leaves a label that does not fit inside its bar past the end of it.
/// </summary>
function TChartRenderJob.FittingDirections(const Placer: TChartLabelPlacer; const Candidate: TValueLabelCandidate;
                                           const LabelText: string; const TextStyle: TChartTextStyle): TArray<TPointF>;
begin
  Result := Candidate.Directions;
  const HasOtherDirections = (Length(Result) > 1);
  if not HasOtherDirections then
    Exit;

  const Reach = Placer.BesideReach(Result[0], LabelText, TextStyle);
  const Breadth = Placer.BesideBreadth(Result[0], LabelText, TextStyle);
  const FitsFirstDirection = (Reach <= Candidate.Room) and (Breadth <= Candidate.RoomAcross);
  if not FitsFirstDirection then
    Result := Copy(Result, 1, Length(Result) - 1);
end;

function TChartRenderJob.ValueLabelSpacing: Single;
begin
  Result := FPlot.ValueLabelSpacing * FStyle.ScaleFactor;
end;

function TChartRenderJob.ValueLabelDistance: Single;
begin
  Result := FPlot.ValueLabelDistance * FStyle.ScaleFactor;
end;

function TChartRenderJob.ValueLabelText(const Value: Double): string;
begin
  const FormattedValue = TAxisScale.FormatAxisValue(Value, FPlot.YAxis);
  Result := Format('%s%s', [FormattedValue, FPlot.YAxis.LabelSuffix]);
end;

/// <summary>
/// The text style of a value label: the axis text style, in the colour of the mark the
/// label belongs to when <c>Plot.ValueLabelColor</c> is <c>Series</c>.
/// </summary>
function TChartRenderJob.ValueLabelTextStyle(const Candidate: TValueLabelCandidate): TChartTextStyle;
begin
  const ValueLabelColor = FPlot.ValueLabelColor;
  case ValueLabelColor of
    TValueLabelColor.Text   : Result := AxisTextStyle;
    TValueLabelColor.Series : Result := TChartTextStyle.Create(FStyle.FontName, FStyle.AxisFontSize, False,
                                                               ReadableMarkColor(Candidate.Color));
  else
    raise ENotSupportedException.CreateFmt('Unsupported value label color: %d', [Ord(ValueLabelColor)]);
  end;
end;

/// <summary>
/// The colour of a mark as label text: the mark's own colour while it reaches the style's
/// <c>ValueLabelMinimumContrast</c> against the label box composited over the chart
/// background, darkened in the same hue until it does otherwise.
/// </summary>
function TChartRenderJob.ReadableMarkColor(const MarkColor: TAlphaColor): TAlphaColor;
begin
  const Behind = TChartColors.Blend(FStyle.LabelBackgroundColor, FStyle.BackgroundColor);
  Result := TChartColors.DarkenedForContrast(MarkColor, Behind, FStyle.ValueLabelMinimumContrast);
end;

procedure TChartRenderJob.DrawAnnotations;
begin
  const Placer = TChartLabelPlacer.Create(FCanvas, FStyle, MarginBounds);
  try
    for var Annotation in FPlot.Annotations do
    begin
      const IsAlreadyDrawnRangeOverlay = (Annotation.Kind in
        [TAnnotationKind.HorizontalRangeOverlay, TAnnotationKind.VerticalRangeOverlay]);
      if IsAlreadyDrawnRangeOverlay then
        Continue;

      DrawAnnotation(Placer, Annotation);
    end;
  finally
    Placer.Free;
  end;
end;

procedure TChartRenderJob.DrawAnnotation(const Placer: TChartLabelPlacer; const Annotation: TChartAnnotation);
begin
  case Annotation.Kind of
    TAnnotationKind.TextLabel      : DrawTextLabelAnnotation(Placer, Annotation);
    TAnnotationKind.Segment        : DrawSegmentAnnotation(Annotation);
    TAnnotationKind.Arrow          : DrawArrowAnnotation(Annotation);
    TAnnotationKind.HorizontalLine : DrawHorizontalLineAnnotation(Annotation);
    TAnnotationKind.VerticalLine   : DrawVerticalLineAnnotation(Annotation);
  else
    raise ENotSupportedException.CreateFmt('Unsupported annotation kind: %d', [Ord(Annotation.Kind)]);
  end;
end;

procedure TChartRenderJob.DrawTextLabelAnnotation(const Placer: TChartLabelPlacer;
                                                  const Annotation: TChartAnnotation);
begin
  const AnchorPoint = AnnotationPoint(Annotation.X, Annotation.Y);
  const TextStyle = TChartTextStyle.Create(FStyle.FontName, AnnotationFontSize(Annotation), False, Annotation.Color);

  Placer.Draw(AnchorPoint, Annotation.Text, TextStyle, Annotation.AlignH);
end;

function TChartRenderJob.MarginBounds: TRectF;
begin
  const Padding = FStyle.Padding;
  const Scale = FStyle.ScaleFactor;

  Result := TRectF.Create(Padding.Left * Scale,
                          Padding.Top * Scale,
                          FWidth - Padding.Right * Scale,
                          FHeight - Padding.Bottom * Scale);
end;

function TChartRenderJob.ValueLabelClampBounds: TRectF;
begin
  Result := MarginBounds;

  if IsPieOrDonut then
    Exit;

  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);

  Result.Top := Max(Result.Top, FPlotFrame.Top);

  if LeftEdgeAxisVisible(IsHorizontal) then
    Result.Left := Max(Result.Left, FPlotFrame.Left);

  if BottomEdgeAxisVisible(IsHorizontal) then
    Result.Bottom := Min(Result.Bottom, FPlotFrame.Bottom);

  Result := NarrowedToTheDataSideOfZero(Result);
end;

/// <summary>
/// <c>Bounds</c> narrowed to the zero line when every value of the chart lies on one side
/// of it: the bottom edge moves up to that line when no value is below zero, the top edge
/// moves down to it when no value is above zero, and on a <c>Horizontal</c> chart the left
/// and right edge do the same. The headroom the value axis keeps beyond the data (SPEC.md
/// 4.8) then stays free of labels, so a label never sits across the zero line from all of
/// the data, where it reads as an axis label.
/// </summary>
function TChartRenderJob.NarrowedToTheDataSideOfZero(const Bounds: TRectF): TRectF;
begin
  Result := Bounds;

  const IsZeroInRange = (FValueRange.Min <= 0) and (FValueRange.Max >= 0);
  if not IsZeroInRange then
    Exit;

  const ZeroPixel = MapValue(0);
  const IsHorizontal = (FPlot.Orientation = TChartOrientation.Horizontal);
  const HasNoValueBelowZero = (FDataRange.Min >= 0);
  const HasNoValueAboveZero = (FDataRange.Max <= 0);
  if HasNoValueBelowZero then
  begin
    if IsHorizontal then
      Result.Left := Max(Result.Left, ZeroPixel)
    else
      Result.Bottom := Min(Result.Bottom, ZeroPixel);
  end
  else if HasNoValueAboveZero then
  begin
    if IsHorizontal then
      Result.Right := Min(Result.Right, ZeroPixel)
    else
      Result.Top := Max(Result.Top, ZeroPixel);
  end;
end;

procedure TChartRenderJob.DrawSegmentAnnotation(const Annotation: TChartAnnotation);
begin
  const StartPoint = AnnotationPoint(Annotation.X, Annotation.Y);
  const EndPoint = AnnotationPoint(Annotation.X2, Annotation.Y2);
  const Width = AnnotationLineWidth(Annotation);

  FCanvas.DrawLine(StartPoint.X, StartPoint.Y, EndPoint.X, EndPoint.Y, Annotation.Color, Width, Annotation.Dashed);
end;

procedure TChartRenderJob.DrawArrowAnnotation(const Annotation: TChartAnnotation);
begin
  const StartPoint = AnnotationPoint(Annotation.X, Annotation.Y);
  const EndPoint = AnnotationPoint(Annotation.X2, Annotation.Y2);
  const Width = AnnotationLineWidth(Annotation);

  FArrows.Draw(StartPoint, EndPoint, Annotation.Color, Width, Annotation.Dashed);
end;

procedure TChartRenderJob.DrawHorizontalLineAnnotation(const Annotation: TChartAnnotation);
begin
  DrawLineAcrossPlot(MapValue(Annotation.Y), Annotation.Color,
                     AnnotationLineWidth(Annotation), Annotation.Dashed);
end;

procedure TChartRenderJob.DrawVerticalLineAnnotation(const Annotation: TChartAnnotation);
begin
  DrawLineAlongPlot(FGeometry.CategoryAxisPixel(Annotation.X), Annotation.Color,
                    AnnotationLineWidth(Annotation), Annotation.Dashed);
end;

function TChartRenderJob.AnnotationPoint(const X, Y: Double): TPointF;
begin
  Result := CategoryValuePoint(FGeometry.CategoryAxisPixel(X), Y);
end;

function TChartRenderJob.AnnotationLineWidth(const Annotation: TChartAnnotation): Single;
begin
  const HasCustomWidth = (Annotation.LineWidth <> 0);
  if HasCustomWidth then
    Result := Annotation.LineWidth * FStyle.ScaleFactor
  else
    Result := FStyle.SeriesLineWidth;
end;

function TChartRenderJob.AnnotationFontSize(const Annotation: TChartAnnotation): Single;
begin
  const HasCustomSize = (Annotation.FontSize <> 0);
  if HasCustomSize then
    Result := Annotation.FontSize * FStyle.ScaleFactor
  else
    Result := FStyle.AxisFontSize;
end;

procedure TChartRenderJob.DrawFooter;
begin
  if not HasFooterContent then
    Exit;

  var FooterBounds := MarginBounds;
  FooterBounds.Top := FooterBounds.Bottom - ComputeFooterHeight;

  DrawFooterSeparator(FooterBounds);
  DrawFooterSource(FooterBounds);
  DrawFooterLogo(FooterBounds);
end;

procedure TChartRenderJob.DrawFooterSeparator(const FooterBounds: TRectF);
begin
  FCanvas.DrawLine(FooterBounds.Left, FooterBounds.Top, FooterBounds.Right, FooterBounds.Top,
                   ChartTextDark, 1 * FStyle.ScaleFactor, False);
end;

procedure TChartRenderJob.DrawFooterSource(const FooterBounds: TRectF);
begin
  const HasSource = (FPlot.Source <> '');
  if not HasSource then
    Exit;

  const TextStyle = TChartTextStyle.Create(FStyle.FontName, FStyle.CaptionFontSize, False, FStyle.MutedTextColor);
  const CenterY = FooterBounds.Top + FooterBounds.Height / 2;
  FCanvas.DrawText(FooterBounds.Left, CenterY, FPlot.Source, TextStyle, TTextAlignH.Left, TTextAlignV.Middle);
end;

procedure TChartRenderJob.DrawFooterLogo(const FooterBounds: TRectF);
begin
  const HasLogo = (FPlot.LogoFilePath <> '');
  if not HasLogo then
    Exit;

  FCanvas.DrawImage(FPlot.LogoFilePath, FooterBounds);
end;

end.
