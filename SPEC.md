# Chart4D Specification

Chart4D is a zero-dependency Delphi library that produces publication-ready,
editorial-style charts for both VCL and FireMonkey: clean typography, a light horizontal
grid, direct labelling, and a publication footer with source text and an optional logo.

This document is the authoritative design contract. Implementations must match the public
APIs declared here exactly. Section 8 gives the source conventions they are written to.

## 1. Scope (v1)

Thirteen chart kinds: line (single and multiple series), area, bar, grouped bar,
stacked bar (absolute and proportional), histogram, dot plot, dumbbell, range, arrow,
scatter (with optional bubble sizing), pie and donut. One built-in visual style
(`TChartStyle.Default`) with user-overridable properties. Annotations (text labels,
segments, arrows, reference lines, shaded range overlays) and uncertainty/range band
series. Value labels with deterministic placement (4.12) and series highlighting (4.13).
Legend control. Axis label formatting, including locale-aware formatting (4.14),
logarithmic value axes (4.15) and date axes (4.16). PNG export, and SVG export (4.36),
with publication finishing: left-aligned title/subtitle by default, footer with source text (left),
a full-width separator line above the footer, and an optional logo (right). Default
export size 640x450 pixels. Hover interaction on both controls: nearest data point
highlighting with an in-chart tooltip (see 4.11), on by default, whose text can be
formatted or replaced (4.33).

Out of scope for v1: facets/small multiples, zoom/pan, 3D, design-time component
registration (runtime creation only), animation.

## 2. Repository layout

```
Chart4D/
├── Source/                      Core, RTL-only (no platform-specific APIs)
│   ├── Chart4D.Types.pas
│   ├── Chart4D.Consts.pas
│   ├── Chart4D.Style.pas
│   ├── Chart4D.Series.pas
│   ├── Chart4D.Axis.pas
│   ├── Chart4D.Canvas.Interfaces.pas
│   ├── Chart4D.Plot.pas
│   ├── Chart4D.Borders.pas      Bar and wedge outlines and their borders (4.35)
│   ├── Chart4D.Renderer.pas
│   ├── Chart4D.Tooltip.pas      Hit-testing and the hover tooltip (4.11)
│   ├── Chart4D.Hover.pas        Hover state shared by both controls (4.11)
│   ├── Chart4D.View.pas         TChartView: render validity, hover, overlay (4.25)
│   ├── Chart4D.Preview.pas      TChartPreview: the design-time sample chart (4.26)
│   ├── Chart4D.Svg.pas          TChartSvgExport: SVG export (4.36)
│   ├── Chart4D.Svg.Canvas.pas   TSvgChartCanvas, the IChartCanvas that writes SVG (4.36)
│   ├── Chart4D.Svg.TextMetrics.pas / .FontMetrics.pas   Text measuring without a font engine
│   ├── Chart4D.Svg.Markup.pas / .Description.pas        SVG text rules, accessible text
│   ├── Chart4D.Svg.Element.pas  TSvgElement, the element tree of the SVG canvas (4.36)
│   ├── VCL/
│   │   ├── Chart4D.VCL.pas      GDI+ canvas, TChartPainter, TChart4D control, PNG export
│   │   └── Chart4D.VCL.Register.pas   Palette registration, design-time package only
│   └── FMX/
│       ├── Chart4D.FMX.pas      FMX canvas, TChartPainter, TChart4D control, PNG export
│       └── Chart4D.FMX.Register.pas   Palette registration, design-time package only
├── packages/RAD Studio 13.0/
│   ├── Chart4D_R.dpk/.dproj         requires rtl
│   ├── Chart4D_VCL_R.dpk/.dproj     requires rtl, vcl, Chart4D_R
│   ├── Chart4D_FMX_R.dpk/.dproj     requires rtl, fmx, Chart4D_R
│   ├── Chart4D_VCL_D.dpk/.dproj     design-only, requires designide, Chart4D_VCL_R
│   └── Chart4D_FMX_D.dpk/.dproj     design-only, requires designide, Chart4D_FMX_R
├── packages/
│   ├── Chart4D.Icons.rc/.dcr        Palette bitmaps for TChart4D
│   └── icons/                       24 and 32 pixel bitmaps, and make-icons.ps1
├── Tests/                       DUnitX console project + build.bat
├── Examples/
│   ├── Common/                  Chart4DDemo.Catalog.pas, shared by both demos
│   ├── VCL/                     Chart4DDemoVcl.dpr
│   ├── FMX/                     Chart4DDemoFmx.dpr
│   ├── CppBuilderVCL/           Chart4DDemoCppVcl.cbproj, TChart4D on a C++Builder form
│   └── CppBuilderFMX/           Chart4DDemoCppFmx.cbproj, the same on FireMonkey
├── Tools/
│   ├── CoreCheck/               Console .dpr that uses every core unit (compile check)
│   ├── VclCheck/                Renders and exports through the VCL adapter, plus tooltip,
│   │                            the design-time preview and the DFM round trip (4.26)
│   ├── FmxCheck/                Same for FMX, plus series-pixel checks on the paint path
│   ├── SvgExport/               Writes every catalogue example as SVG, RTL-only (4.36)
│   └── SvgMetrics/              Generates Chart4D.Svg.FontMetrics.pas from GDI+ (4.36)
├── assets/                      Chart4D.ico and the mark, plus the .rc/.res that embeds it
├── docs/images/                 Rendered charts used by README.md
├── Build.bat                    Builds packages, tests, demos
└── SPEC.md, README.md, LICENSE, GDK.Chart4D.dspec
```

Dependency rules: core units use only `System.*`. `Chart4D.VCL.pas` additionally uses
`Vcl.*`/`Winapi.*`; `Chart4D.FMX.pas` additionally uses `FMX.*`. Nothing in core may
reference an adapter.

## 3. Default editorial style

All colors are `TAlphaColor` ($AARRGGBB). Sizes are pixels at the 640x450 reference size,
multiplied by `TChartStyle.ScaleFactor` when rendering.

| Element | Value |
|---|---|
| Title | bold, 28, $FF222222 |
| Subtitle | regular, 22, $FF222222, 9 px margin above and below |
| Legend text | 18, $FF222222, no legend title, top position, left aligned |
| Axis text | 18, $FF222222; no axis titles, no tick marks, no axis lines |
| X-axis labels | 5 px margin above, 10 px below the labels |
| Gridlines | value-axis only, $FFCBCBCB, width 1; none on the category axis |
| Baseline at value 0 | $FF333333, width 2 (drawn when 0 is inside the value range) |
| Background | $FFFFFFFF |
| Footer (source) | 16, $FF555555, bottom left; separator line $FF222222 width 1 above the footer area |
| Tooltip | white box, border $FFCBCBCB width 1, text 16 $FF222222, 8 px padding; highlight circle radius 5 in the series color, or the hover border on a bar or wedge when one is set (see 4.35) |
| Series line width | 3 |
| Font | 'Helvetica'; on Windows 'Arial' (`{$IFDEF MSWINDOWS}`) |
| Value labels | text `AxisFontSize`/`TextColor` (or the series color, `ValueLabelColor`), background box in `LabelBackgroundColor`, white by default (3 px padding), same convention as `TextLabel` annotations and segment labels (see 4.12, 4.29) |
| Series highlight (muted series) | drawn in `ChartLightGrey` (see 4.13) |
| Scatter point radius | 4 (uniform, used when a series has no per-point `Sizes`; see 4.19) |
| Bubble radius range | 4 to 24, area-proportional (`Sqrt` scaling), domain shared across the whole plot (see 4.19) |
| Donut inner radius | 0.6 &times; outer radius (see 4.24) |
| Value label border | none (width 0); `ChartTextDark` when a width is set (see 4.35) |
| Bar and wedge border | none (width 0); `ChartMarkBorder`, white, when a width is set (see 4.35) |
| Hover border | none (width 0), so a hovered bar or wedge gets the highlight circle; `ChartTextDark` when a width is set (see 4.35) |

The four rows above the three border rows are carried by `TChartStyle` fields: `ScatterPointRadius: Single` (4),
`MinBubbleRadius: Single` (4), `MaxBubbleRadius: Single` (24), `DonutInnerRadiusFactor: Single` (0.6). See 4.3.

Palette constants in `Chart4D.Style.pas`:

```pascal
const
  ChartBlue         = TAlphaColor($FF1380A1);
  ChartOrange       = TAlphaColor($FFFAAB18);
  ChartDarkRed      = TAlphaColor($FF990000);
  ChartGreen        = TAlphaColor($FF588300);
  ChartTextDark     = TAlphaColor($FF222222);
  ChartTextMuted    = TAlphaColor($FF555555);
  ChartBaselineGrey = TAlphaColor($FF333333);
  ChartGridGrey     = TAlphaColor($FFCBCBCB);
  ChartLightGrey    = TAlphaColor($FFDDDDDD);
  ChartMarkBorder   = TAlphaColor($FFFFFFFF);

  DefaultPalette: array[0..5] of TAlphaColor =
    (ChartBlue, ChartOrange, ChartDarkRed, ChartGreen, ChartBaselineGrey, ChartLightGrey);
```

## 4. Public API contracts

Signatures below are normative. Add `/// <summary>` docs; private helpers are free.

### 4.1 Chart4D.Types.pas

```pascal
{$SCOPEDENUMS ON}
type
  TChartKind = (Line, Bar, GroupedBar, StackedBar, Dumbbell, Histogram, Area,
               Scatter, DotPlot, Range, Arrow, Pie, Donut);
  TChartOrientation = (Vertical, Horizontal);
  TStackMode = (Values, Proportions);
  TLegendPosition = (None, Top, Right, Bottom, Left);
  TAnnotationKind = (TextLabel, Segment, Arrow, HorizontalLine, VerticalLine,
                     HorizontalRangeOverlay, VerticalRangeOverlay);
  TTextAlignH = (Left, Center, Right);
  TTextAlignV = (Top, Middle, Bottom);

  TChartAnnotation = record
    Kind: TAnnotationKind;
    X, Y, X2, Y2: Double;
    Text: string;
    Color: TAlphaColor;
    FontSize: Single;
    LineWidth: Single;
    Dashed: Boolean;
    AlignH: TTextAlignH;
  end;

  EChart4DException = class(Exception);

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
  end;
```

Annotation coordinates are in data space. For category charts the category axis
coordinate is the 0-based category index as `Double`. `Pie`/`Donut` charts have no
axes to define a data space, so annotations there use a coordinate space of their own:
X is still the 0-based category index, and Y is a fraction of the plot height, 0 at
the bottom edge and 1 at the top (4.23). `FontSize`/`LineWidth` value 0
means "use style default". `TextLabel` annotations are drawn with a background
rectangle behind the text, in the style's `LabelBackgroundColor` (opaque white by default,
4.29), so they stay readable on top of series.

`TChartKindTraits` is the single authority on the per-kind facts that more than one
part of the library has to agree on; every site that needs one of these answers asks
this record rather than keeping its own `Kind in [...]` set.

Bubble charts are not a separate `TChartKind`: a `Scatter` series with a non-empty
`Sizes` array (4.4) is a bubble series. A dedicated kind would duplicate every scatter
code path (axis computation, hit map, legend) for a difference that is really a
per-series data fact, not a chart-kind fact; see 4.19.

`TAnnotationKind`'s `HorizontalRangeOverlay` is a filled band between `Y` and `Y2`,
spanning the full plot width; `VerticalRangeOverlay` is a filled band between `X` and
`X2`, spanning the full plot height; see 4.18. Both reuse the `X2`/`Y2` fields that
`Segment`/`Arrow` also read, so `TChartAnnotation` needs no extra field for them.

### 4.2 Chart4D.Consts.pas

`resourcestring` error messages (English) and:

```pascal
const
  DefaultExportWidth  = 640;
  DefaultExportHeight = 450;
  AutomaticDecimals   = -1; // TAxisOptions.Decimals default; see 4.27
  DefaultBreakTargetCount = 5; // NiceBreaks/NiceAxisRange default; the value axis' maximum; see 4.5
  DefaultValueLabelDistance = 4; // TChartPlot.ValueLabelDistance default; see 4.12
```

The `resourcestring` entries for the capabilities in 4.12 to 4.25:

```pascal
resourcestring
  SSeriesSizeCountMismatch = 'Series "%s" has %d value(s) but %d size(s)';
  SLogAxisRequiresPositiveValues = 'Logarithmic value axis requires every value to be greater than 0, got %g';
  SPairedValueCountMismatch = '%s series has %d start value(s) but %d end value(s)';
  SBandValueCountMismatch = 'Band series "%s" has %d low value(s) but %d high value(s)';
  SPieRequiresSingleSeries = 'Pie/Donut charts require exactly one series, got %d';
  SPieValuesMustBeNonNegative = 'Pie/Donut values must not be negative, got %g';
  SPaintBoundsNegativeSize = 'Cannot paint a chart into bounds of negative size (%g x %g)';
```

### 4.3 Chart4D.Style.pas

```pascal
type
  TChartPadding = record
    Left: Single;
    Top: Single;
    Right: Single;
    Bottom: Single;
    class function Uniform(const Value: Single): TChartPadding; static;
  end;

  TChartStyle = record
    FontName: string;
    TitleFontSize: Single;      // 28
    SubtitleFontSize: Single;   // 22
    LegendFontSize: Single;     // 18
    AxisFontSize: Single;       // 18
    CaptionFontSize: Single;    // 16
    TooltipFontSize: Single;    // 0 = CaptionFontSize, see 4.11
    TitleColor: TAlphaColor;    // ChartTextDark
    TextColor: TAlphaColor;     // ChartTextDark
    MutedTextColor: TAlphaColor;// ChartTextMuted
    BackgroundColor: TAlphaColor;
    GridColor: TAlphaColor;
    BaselineColor: TAlphaColor;
    ShowGridlines: Boolean;     // True: gridlines on the value axis
    ShowBaseline: Boolean;      // True
    GridLineWidth: Single;      // 1
    BaselineWidth: Single;      // 2
    SeriesLineWidth: Single;    // 3
    ScaleFactor: Single;        // 1.0
    Padding: TChartPadding;     // 16 on every side, see 4.8
    ScatterPointRadius: Single;      // 4, see 4.19
    MinBubbleRadius: Single;         // 4, see 4.19
    MaxBubbleRadius: Single;         // 24, see 4.19
    DonutInnerRadiusFactor: Single;  // 0.6, see 4.24
    LabelBackgroundColor: TAlphaColor; // ChartLabelBackground, see 4.29
    ValueLabelBorderColor: TAlphaColor; // ChartTextDark, see 4.35
    ValueLabelBorderWidth: Single;      // 0 = no border, see 4.35
    MarkBorderColor: TAlphaColor;       // ChartMarkBorder, see 4.35
    MarkBorderWidth: Single;            // 0 = no border, see 4.35
    HoverBorderColor: TAlphaColor;      // ChartTextDark, see 4.35
    HoverBorderWidth: Single;           // 0 = highlight circle, see 4.35
    MinimumTextContrast: Double;       // 4.5, see 4.29
    ValueLabelMinimumContrast: Double; // 3, see 4.12
    Palette: TArray<TAlphaColor>;      // [] = DefaultPalette, see 4.30
    class function Default: TChartStyle; static;
  end;

  TChartColors = record
    class function Blend(const Over, Under: TAlphaColor): TAlphaColor; static;
    class function RelativeLuminance(const Color: TAlphaColor): Double; static;
    class function ContrastRatio(const First, Second: TAlphaColor): Double; static;
    class function ReadableTextColor(const Preferred, Background: TAlphaColor;
                                     const MinimumContrast: Double = MaximumContrastRatio): TAlphaColor; static;
    class function DarkenedForContrast(const Color, Background: TAlphaColor;
                                       const MinimumContrast: Double): TAlphaColor; static;
  end;
```

`MaximumContrastRatio = 21.0` (black against white) is declared alongside.

`TChartColors` is the color arithmetic behind legible label text (4.29): `Blend`
composites `Over` onto `Under` with the "over" operator, `RelativeLuminance` and
`ContrastRatio` are the WCAG 2 definitions (sRGB channels linearized, weights 0.2126,
0.7152, 0.0722; ratio `(L1 + 0.05) / (L2 + 0.05)` with `L1` the lighter), and
`ReadableTextColor` returns `Preferred` when its contrast ratio against `Background` is at
least `MinimumContrast`, and otherwise whichever of `Preferred` and white has the higher
ratio, `Preferred` on a tie. With the default `MaximumContrastRatio` only black on white
reaches the minimum, and there `Preferred` is also the better of the two, so the default
always returns the more legible color; a minimum of 1 or less always returns `Preferred`.
`DarkenedForContrast` returns `Color` when its contrast ratio against `Background` is at
least `MinimumContrast`; otherwise it multiplies red, green and blue alike by 0.99, 0.98 and
so on down to 0 (black), keeping the hue and the alpha, and returns the first step that
reaches the minimum, or, when none does, the step with the highest ratio. A minimum of 1 or
less always returns `Color`.

### 4.4 Chart4D.Series.pas

```pascal
type
  TChartSeries = class
  public
    constructor Create(const Name: string);
    property Name: string read ... write ...;
    property Color: TAlphaColor read ... write ...;   // 0 = auto from palette
    property Values: TArray<Double> read ... write ...;
    property XValues: TArray<Double> read ... write ...;   // Line/Area/Scatter only
    property EndValues: TArray<Double> read ... write ...; // Dumbbell/Range/Arrow/range bands
    property Sizes: TArray<Double> read ... write ...;     // Scatter only; empty = uniform radius
    property IsRangeBand: Boolean read ... write ...;      // Line/Area only; default False
  end;
```

`XValues` covers `Scatter` (4.19) as well, which reuses the same continuous-X point
shape as `Line`. `EndValues` covers `Range` (4.21) and `Arrow` (4.22) as well, which
reuse the same low/high pair shape as `Dumbbell`; a range-band series (4.17) also reads
it as its high bound. `Sizes`, when non-empty, must have the
same length as `Values`; it turns a `Scatter` series into a bubble series (4.19).
`IsRangeBand`, when `True` on a series of a `Line`/`Area` plot, marks it as an uncertainty
band: `Values` is the low bound and `EndValues` the high bound at each point, drawn as a
shaded region rather than a line (4.17). The defaults (`nil`/`False`) leave a plain
series untouched by either capability.

### 4.5 Chart4D.Axis.pas

```pascal
type
  TAxisOptions = record
    MinValue: Double;              // NaN = automatic
    MaxValue: Double;              // NaN = automatic
    MinOffset: Double;             // default 0; added to an automatic minimum; see 4.34
    MaxOffset: Double;             // default 0; added to an automatic maximum; see 4.34
    StartOnTick: Boolean;          // default False; automatic minimum down to a break; see 4.34
    EndOnTick: Boolean;            // default False; automatic maximum up to a break; see 4.34
    Breaks: TArray<Double>;        // empty = automatic (NiceBreaks)
    BreakLabels: TArray<string>;   // empty = automatic (BuildLabels)
    UseThousandSeparator: Boolean; // default False
    Decimals: Integer;             // default AutomaticDecimals; see 4.27
    CategoryLabelLayout: TCategoryLabelLayout; // default SingleRow; see 4.28
    LabelSuffix: string;           // e.g. '%' or ' years'
    SuffixOnLastOnly: Boolean;     // default True ("90 years" on the last break only)
    Visible: Boolean;              // default True (axis text)
    Scale: TAxisScaleKind;         // default Linear; see 4.15
    LogBase: Double;               // default 10; see 4.15
    DateMode: TAxisDateMode;       // default None; see 4.16
    LocaleName: string;            // default ''; '' = invariant; see 4.14
    class function Default: TAxisOptions; static;
  end;

  TNiceAxisRange = record
    Range: TValueRange;            // the plotted range, widened per StartOnTick/EndOnTick
    Breaks: TArray<Double>;        // the nice breaks inside Range
  end;

  TAxisScale = class
  public
    class function NiceBreaks(const MinValue, MaxValue: Double;
                              const TargetCount: Integer = DefaultBreakTargetCount): TArray<Double>; static;
    class function NiceAxisRange(const Range: TValueRange; const Options: TAxisOptions;
                                 const TargetCount: Integer = DefaultBreakTargetCount): TNiceAxisRange; static;
    class function FittingTargetCount(const Range: TValueRange; const Options: TAxisOptions;
                                      const AxisLength, LabelPitch: Single): Integer; static;
    class function FormatValue(const Value: Double;
                               const UseThousandSeparator: Boolean): string; overload; static;
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const Decimals: Integer): string; overload; static;
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const LocaleName: string): string; overload; static;
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const LocaleName: string; const Decimals: Integer): string; overload; static;
    class function FormatPercentage(const Proportion: Double;
                                    const Options: TAxisOptions): string; static;
    class function FormatPercentageNumber(const Percentage: Double;
                                          const Options: TAxisOptions): string; static;
    class function BuildLabels(const Breaks: TArray<Double>;
                               const Options: TAxisOptions): TArray<string>; static;
    class function LogBreaks(const MinValue, MaxValue: Double;
                             const LogBase: Double = 10): TArray<Double>; static;
    class function ResolveDateMode(const MinValue, MaxValue: Double;
                                   const Mode: TAxisDateMode): TAxisDateMode; static;
    class function DateBreaks(const MinValue, MaxValue: Double;
                              const Mode: TAxisDateMode): TArray<Double>; static;
    class function FormatDateValue(const Value: Double; const Mode: TAxisDateMode;
                                   const LocaleName: string = ''): string; static;
    class function PointDateMode(const XValues: TArray<Double>;
                                 const AxisMode: TAxisDateMode): TAxisDateMode; static;
    class function FormatDatePoint(const Value: Double; const Mode: TAxisDateMode;
                                   const LocaleName: string = ''): string; static;
  end;

  TLinearMapper = record
    DataMin: Double;
    DataMax: Double;
    PixelMin: Single;
    PixelMax: Single;
    Inverted: Boolean;
    class function Create(const DataMin, DataMax: Double;
                          const PixelMin, PixelMax: Single;
                          const Inverted: Boolean): TLinearMapper; static;
    function Map(const Value: Double): Single;
  end;
```

`Chart4D.Axis.pas` uses `Chart4D.Types` for `TAxisScaleKind` (4.15) and
`TAxisDateMode` (4.16); both are declared in `Chart4D.Types.pas` alongside the other
`{$SCOPEDENUMS ON}` enums, not in this unit. Setting both `Scale = Logarithmic` and
`DateMode <> None` on the same axis is not supported; behavior in that combination is
undefined, and callers must treat the two as mutually exclusive per axis.

`NiceBreaks` algorithm (nice numbers, inclusive-inside breaks):

1. Guard: if `MinValue = MaxValue`, treat range as `[MinValue - 1, MaxValue + 1]`.
2. `RawStep := (MaxValue - MinValue) / (TargetCount - 1)`.
3. `Magnitude := Power(10, Floor(Log10(RawStep)))`; `Normalized := RawStep / Magnitude`.
4. `NiceFactor`: `< 1.5 → 1`, `< 3 → 2`, `< 7 → 5`, otherwise `10`. `Step := NiceFactor * Magnitude`.
5. Breaks run from `Ceil(MinValue / Step) * Step` up to `Floor(MaxValue / Step) * Step`
   inclusive, stepping by `Step` (all breaks lie inside `[MinValue, MaxValue]`).

Examples (used in tests): `NiceBreaks(0, 85)` = `[0, 20, 40, 60, 80]`;
`NiceBreaks(1952, 2007)` = `[1960, 1970, 1980, 1990, 2000]`; `NiceBreaks(0, 1, 5)` =
`[0, 0.2, 0.4, 0.6, 0.8, 1.0]`.

`FittingTargetCount` picks the `TargetCount` for an axis `AxisLength` pixels long whose
neighbouring breaks need `LabelPitch` pixels between them (the renderer passes the largest
label extent along the axis plus the 5 px axis label gap, 4.8):

1. `LabelPitch <= 0` asks for no spacing: return `DefaultBreakTargetCount` (5).
2. Otherwise try `TargetCount` from 5 down to 2. A count whose `NiceAxisRange(Range,
   Options, TargetCount)` holds fewer than two breaks stops the search, since one break
   leaves the axis without a scale; the previous count is returned.
3. Return the first count whose breaks lie at least `LabelPitch` apart: `(Breaks[1] -
   Breaks[0]) * AxisLength / Range.Span` of that `NiceAxisRange`, so a range widened by
   `StartOnTick`/`EndOnTick` (4.34) is measured as plotted.
4. When none fits, return the last count tried that still keeps two breaks.

The count never exceeds 5, so an axis with room for the default breaks keeps exactly the
breaks it always had. The search runs on the nice step, not on a pixel count alone,
because the step is rounded to 1, 2 or 5 times a power of ten: a count of 4 often gives the
same step as 5. Examples (used in tests): `0..88.4` on 300 px with a pitch of 26.6 gives 5;
on 80 px it gives 3 (a step of 20 puts the breaks 18 px apart, a step of 50 puts them 45 px
apart); on 10 px it also gives 3, since 2 would leave the single break 0.

`FormatValue`: invariant decimal separator `.`; thousand separator `,` (fixed English
convention, not locale dependent, so output is reproducible). Trailing decimal zeros
removed (`5.0 → '5'`). The overloads taking a `Decimals` count fix the number of decimals
instead (4.27).

`BuildLabels`: when `Options.DateMode <> TAxisDateMode.None` (4.16), every break is
formatted with `FormatDateValue(Break, Mode, Options.LocaleName)` instead of the rules
below, where `Mode` is the concrete date mode resolved once from the data range before
the breaks were placed (4.16), never a second resolution from the break span; and
`LabelSuffix`/`UseThousandSeparator`/`Decimals` are ignored. Otherwise: format every break with `FormatValue`
at `Options.Decimals` decimals (4.27), through `Options.LocaleName` when it is non-empty
and the invariant convention otherwise; when `LabelSuffix <> ''` append it to the last break only when
`SuffixOnLastOnly`, otherwise to every break. When `BreakLabels` is non-empty it wins
entirely, before either of the above.

`FormatValue(Value, UseThousandSeparator, LocaleName)`: identical to the 2-argument
overload except it formats with `TFormatSettings.Create(LocaleName)` instead of
`TFormatSettings.Invariant`, and trims trailing decimal zeros using that locale's own
`DecimalSeparator`/`ThousandSeparator` rather than the fixed `.`/`,`. The 2-argument
overload's behavior, and its use as the default everywhere `LocaleName` is `''`, is
unchanged, so every existing caller and test keeps its exact invariant output; locale
formatting is strictly opt-in per axis (4.14).

`TLinearMapper.Map`: linear interpolation of `Value` from `[DataMin, DataMax]` to
`[PixelMin, PixelMax]`; when `Inverted`, to `[PixelMax, PixelMin]` (screen Y axis).
`TLinearMapper` itself is unchanged by the logarithmic axis (4.15): the renderer feeds it
`LogN(LogBase, Value)` instead of `Value`, and log-space bounds instead of data-space
bounds, when the axis is logarithmic; the mapper does not know it is operating in log
space.

### 4.6 Chart4D.Canvas.Interfaces.pas

```pascal
type
  TChartTextStyle = record
    FontName: string;
    Size: Single;
    Bold: Boolean;
    Color: TAlphaColor;
    class function Create(const FontName: string; const Size: Single;
                          const Bold: Boolean; const Color: TAlphaColor): TChartTextStyle; static;
  end;

  IChartCanvas = interface
    ['{...new GUID...}']
    procedure FillBackground(const Width, Height: Single; const Color: TAlphaColor);
    procedure DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                       const StrokeWidth: Single; const Dashed: Boolean);
    procedure DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor;
                           const StrokeWidth: Single);
    procedure FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
    procedure DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor;
                          const StrokeWidth: Single);
    procedure FillRect(const Bounds: TRectF; const Color: TAlphaColor);
    procedure FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
    procedure DrawText(const X, Y: Single; const Text: string;
                       const TextStyle: TChartTextStyle;
                       const AlignH: TTextAlignH; const AlignV: TTextAlignV);
    function MeasureText(const Text: string;
                         const TextStyle: TChartTextStyle): TSizeF;
    procedure DrawImage(const FilePath: string; const Bounds: TRectF);
  end;
```

`DrawPolygon` strokes the closed outline of a polygon, centred on it, with beveled corners
so the sharp corner of a thin wedge never grows a miter spike (4.35).

`DrawText` anchors at `(X, Y)` according to the alignment (e.g. `AlignH = Left`,
`AlignV = Top` means `(X, Y)` is the top-left of the text box). `DrawImage` scales the
image uniformly (aspect fit) inside `Bounds`, right-aligned within it.

```pascal
type
  IChartTextInkMeasurer = interface
    ['{00D6CC5F-9801-4ADF-A59B-AECE6A8C90E1}']
    function MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
  end;
```

An optional companion of `IChartCanvas`: the height from the top of the highest glyph of
`Text` to the bottom of the lowest, without the line spacing `MeasureText` includes, or 0
when the text has no ink. The VCL canvas measures the bounds of the GDI+ path of the text
(`TGPGraphicsPath.AddString`), the FMX canvas those of `TTextLayout.ConvertToPath`, both in
the font they draw with. The renderer asks for it with `Supports` and uses the
`MeasureText` height on a canvas without it, or when it returns 0, so an existing
`IChartCanvas` implementation keeps working unchanged (4.8 uses it for the value axis).

```pascal
type
  TChartPart = (Background, Title, Subtitle, Legend, AxisX, AxisY, RangeOverlays, Grid, Baseline, Plot,
                SegmentLabels, DonutCenter, ValueLabels, Annotations, Source);   // Chart4D.Types

  IChartPartCanvas = interface
    ['{6C1F2A7E-4B8D-4E3A-9A51-2D7C0B8E5F14}']
    procedure BeginPart(const Part: TChartPart);
    procedure EndPart;
  end;
```

A second optional companion, for a canvas that keeps the structure of a chart, as the SVG
canvas does (4.36). The renderer asks for it with `Supports` once per render and brackets
every part it draws, in this order: `Background`; `Title` and `Subtitle`; `Legend`; the value
axis labels and the category axis labels, as `AxisY` and `AxisX` on a vertical chart and the
other way round on a horizontal one (the parts name the screen axes); `RangeOverlays`; `Grid`
(the gridlines) and `Baseline`; `Plot` (the series, which on a `Pie` or `Donut` holds
`SegmentLabels` and `DonutCenter` as nested parts); `ValueLabels`; `Annotations`; and `Source`
(the footer: separator, source text and logo). A plot without series draws only `Background`.
A part that draws nothing is still bracketed. The pixel canvases do not implement it.

### 4.7 Chart4D.Plot.pas

```pascal
type
  TChartPlot = class
  public
    constructor Create;
    destructor Destroy; override;

    function AddSeries(const Name: string): TChartSeries; overload;
    function AddSeries(const Name: string; const Values: TArray<Double>): TChartSeries; overload;
    function AddLineSeries(const Name: string;
                           const XValues, YValues: TArray<Double>): TChartSeries;
    function AddRangeBandSeries(const Name: string;
                                const XValues, LowValues, HighValues: TArray<Double>): TChartSeries;
    function AddDumbbellSeries(const StartValues, EndValues: TArray<Double>): TChartSeries;
    function AddRangeSeries(const Name: string;
                            const LowValues, HighValues: TArray<Double>): TChartSeries;
    function AddArrowSeries(const Name: string;
                            const StartValues, EndValues: TArray<Double>): TChartSeries;
    procedure SetHistogramData(const Values: TArray<Double>; const BinWidth: Double);
    procedure ClearSeries;

    procedure AddTextAnnotation(const X, Y: Double; const Text: string;
                                const Color: TAlphaColor; const AlignH: TTextAlignH = TTextAlignH.Left);
    procedure AddSegment(const X1, Y1, X2, Y2: Double);
    procedure AddArrow(const X1, Y1, X2, Y2: Double);
    procedure AddHorizontalLine(const Y: Double; const Color: TAlphaColor;
                                const Dashed: Boolean = False);
    procedure AddVerticalLine(const X: Double; const Color: TAlphaColor;
                              const Dashed: Boolean = False);
    procedure AddHorizontalRangeOverlay(const Y1, Y2: Double; const Color: TAlphaColor);
    procedure AddVerticalRangeOverlay(const X1, X2: Double; const Color: TAlphaColor);
    procedure ClearAnnotations;

    function SeriesColor(const Index: Integer): TAlphaColor;
    function CategoryColor(const Index: Integer): TAlphaColor;

    property Kind: TChartKind ...;
    property Title: string ...;
    property Subtitle: string ...;
    property TitleAlignment: TTextAlignH ...;     // default Left
    property SubtitleAlignment: TTextAlignH ...;  // default Left
    property Source: string ...;            // footer text, e.g. 'Source: World Bank'
    property LogoFilePath: string ...;      // optional footer logo (PNG)
    property Categories: TArray<string> ...;
    property Series: TObjectList<TChartSeries> read ...;   // owned
    property Style: TChartStyle ...;
    property XAxis: TAxisOptions ...;
    property YAxis: TAxisOptions ...;
    property Orientation: TChartOrientation ...;  // default Vertical
    property StackMode: TStackMode ...;           // default Values
    property LegendPosition: TLegendPosition ...; // default Top
    property LegendReversed: Boolean ...;
    property LegendForSingleItem: Boolean ...;    // default False
    property LegendLabels: TLegendLabelMode ...;       // default Name; see 4.32
    property LegendLabelDecimals: Integer ...;         // default AutomaticDecimals; see 4.32
    property Annotations: TArray<TChartAnnotation> read ...;
    property ValueLabels: TValueLabelMode ...;         // default None; see 4.12
    property ValueLabelOverlap: TValueLabelOverlap ...; // default Hide; see 4.12
    property ValueLabelSpacing: Integer ...;           // default 0; see 4.12
    property ValueLabelColor: TValueLabelColor ...;    // default Text; see 4.12
    property ValueLabelDistance: Integer ...;          // default DefaultValueLabelDistance (4); see 4.12
    property BarValueLabelPosition: TBarValueLabelPosition ...; // default Auto; see 4.12
    property SegmentLabels: TSegmentLabelMode ...;     // default CategoryAndPercentage; see 4.29
    property SegmentLabelDecimals: Integer ...;        // default AutomaticDecimals; see 4.29
    property SegmentLabelPosition: TSegmentLabelPosition ...; // default Inside; see 4.29
    property HighlightedSeriesIndex: Integer ...;      // default -1; see 4.13
    property DonutCenterText: string ...;              // default ''; Donut only, see 4.24
    property OnChanged: TNotifyEvent ...;
  end;
```

Behavior:

- `SeriesColor(Index)`: when `HighlightedSeriesIndex` is `-1` (default) or out of range,
  the series' own `Color` when non-zero, otherwise palette color `Index`: the plot's
  `Style.Palette` when it is non-empty, `DefaultPalette` when it is empty, wrapping past its
  length (4.30). When `HighlightedSeriesIndex` is a
  valid series index, `SeriesColor(HighlightedSeriesIndex)` still resolves as above, and
  `SeriesColor` of every other index returns `ChartLightGrey` instead; see 4.13.
- `CategoryColor(Index)`: palette color `Index`, exactly as for a series without its own
  color (4.30); categories have no per-category color override. Used by `Pie`/`Donut` (4.23, 4.24),
  which color by category rather than by series.
- `AddDumbbellSeries` sets `Kind := Dumbbell` and `Orientation := Horizontal` and fills
  `Values`/`EndValues` of a single series. `AddRangeSeries` and `AddArrowSeries` do the
  same for `Kind := Range` (4.21) and `Kind := Arrow` (4.22) respectively, and additionally
  take a `Name`, since (unlike `Dumbbell`) a named single series is useful and does not
  conflict with anything existing.
- `AddRangeBandSeries` appends (does not clear) a series with `XValues`, `Values :=
  LowValues`, `EndValues := HighValues`, and `IsRangeBand := True`, exactly like
  `AddLineSeries` otherwise. It does not set `Kind`; the band renders as a shaded region
  only when the plot's `Kind` is `Line` or `Area` (4.17), matching the existing convention
  that `AddLineSeries` does not set `Kind` either.
- `AddHorizontalRangeOverlay`/`AddVerticalRangeOverlay` append a
  `HorizontalRangeOverlay`/`VerticalRangeOverlay` annotation using `Y`/`Y2` or `X`/`X2`
  respectively (4.18); `Color` is drawn exactly as given, with no alpha adjustment, so a
  translucent wash requires the caller to pass a `TAlphaColor` with a non-`$FF` alpha
  channel, the same as every other `Color` parameter in this unit.
- `SetHistogramData` sets `Kind := Histogram`, bins values (bin `k` covers
  `[k*BinWidth, (k+1)*BinWidth)`, `k = Floor(Value / BinWidth)`; empty bins between the
  first and last used bin get count 0), fills `Categories` with the lower bin bounds
  formatted with `TAxisScale.FormatValue`, and one series with the counts.
- `DotPlot` (4.20) and `Pie`/`Donut` (4.23, 4.24) need no new `TChartPlot` method: a dot
  plot is `Categories` plus one or more ordinary `AddSeries` calls, exactly like `Bar`/
  `GroupedBar`, distinguished only by `Kind`; a pie/donut is `Categories` plus exactly one
  `AddSeries` call.
- Every mutator fires `OnChanged` (controls repaint on it).
- Guard clauses raise `EChart4DException` on invalid input (e.g. `BinWidth <= 0`,
  empty histogram data, mismatching array lengths at render time).

### 4.8 Chart4D.Renderer.pas

```pascal
type
  TChartRenderer = class
  public
    class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                           const Width, Height: Single);
  end;
```

Layout (top to bottom; all sizes scaled by `Style.ScaleFactor`; the outer margin on each
side is that side of `Style.Padding`, 16 by default, and 0 lets the content run up to the
edge):

1. Background fill.
2. Title (bold, at the left outer margin, or centred or at the right outer margin as
   `TitleAlignment` says), when non-empty. Wrapped onto as many lines
   as needed when wider than the space between the outer margins: `WrapTextLines` measures
   each candidate line with `IChartCanvas.MeasureText` and breaks on word boundaries, adding
   one word at a time until the next word would not fit, at which point that word starts a
   new line. A single word wider than the available width is not split and is left to overflow,
   since breaking a word gives an unreadable result and this is a caller-content problem
   not a layout defect. Each line advances by the same line
   height, `IChartCanvas.MeasureText('Xg', TextStyle).Height`, a fixed per-font-size value
   rather than each line's own measured height, so a wrapped block has even line spacing
   regardless of which lines happen to contain descenders (the same fixed-sample precedent
   `Chart4D.Tooltip.pas` already uses for its own multi-line text). This is a pure layout
   change: the plot area top is pushed down by the extra line height whenever a title or
   subtitle wraps, since `PerformLayout` already threads the returned bottom of the title/
   subtitle block into the content rect it hands to the plot area.
3. Subtitle with 9 px margin above and below, when non-empty, wrapped exactly like the title
   and sharing the same `WrapTextLines`/line-height rule, using its own font size and
   aligned by `SubtitleAlignment`.
4. Legend when `LegendPosition = Top` and more than one named series, or exactly one
   when `LegendForSingleItem` is set: a horizontal
   left-aligned row of items (14x14 color swatch, 6 px gap, series name, 24 px between
   items), wrapping to extra rows when needed. `LegendReversed` reverses item order.
   Positions Right/Bottom/Left: vertical or bottom variants (simple implementations
   acceptable); `None` hides the legend. Legend items come from `BuildSeriesLegendItems`,
   one item per named series; for `Pie`/`Donut`, `BuildCategoryLegendItems` builds one
   item per category (`Categories[i]`/`CategoryColor(i)`) instead, since those kinds
   always have exactly one series (4.23); the "more than one item"
   condition to show the legend still applies, there counting categories. What an item's
   text holds besides the name, its value and its share, follows `LegendLabels` (4.32).
5. Plot area: from below the legend (12 px gap) down to the category/axis labels and
   the footer. Left inset = widest value-axis label + 8 px. Right inset = half the
   width of the last horizontal-axis label, so that label is never clipped at the
   right edge. For `Pie`/`Donut` (4.23, 4.24), which have no axes at all, both insets and
   the bottom axis label height are always 0: `ComputeLeftInset`, `ComputeRightInset`,
   and `ComputeBottomAxisLabelHeight` return 0 when `Kind in [Pie, Donut]`, before their
   normal axis-visibility checks. With a footer, the plot area also stops at least
   `BottomLabelMarginBelow` (10 px) above the separator, the space the bottom axis labels
   keep there, so a chart without them, such as a pie or a chart with a hidden bottom
   axis, never runs into the separator. This is the plot frame; a `Line` or `Area` chart with
   value labels draws its data in a narrower area inside it, so the labels at the ends of
   the lines have room (4.12).
6. Footer, only when `Source <> ''` or `LogoFilePath <> ''`: at the very bottom, height
   `2.2 * CaptionFontSize`, a full-width separator line ($FF222222, width 1) at its top,
   source text left (CaptionFontSize, MutedTextColor, vertically centered), logo
   right (aspect fit into the footer height).

Value axis: compute data min/max over all series appropriate for the kind. For `Bar`,
`GroupedBar`, `StackedBar`, `Histogram` and `Area` the range always includes 0
(`TChartKindTraits.IncludesZeroBaseline`, 4.1). `Line`,
`Scatter`, `DotPlot`, `Range`, `Arrow` and `Dumbbell` never force 0 into range
(4.19, 4.20, 4.21, 4.22); `Range` and `Arrow` compute their range the same
way as `Dumbbell`, as the min/max across both `Values` and `EndValues` of the
single series. Stacked uses per-category sums, with separate positive and negative sums
per category so a mixed-sign stack reserves room on both sides of the baseline;
`StackMode.Proportions` normalizes each
category to 1.0 with fixed breaks `[0, 0.25, 0.5, 0.75, 1]` labelled `0%..100%` through
`TAxisScale.FormatPercentage(Break, YAxis)`, so `YAxis.Decimals` controls their decimals
(4.27). Add 4%
headroom above the data maximum; for the kinds that mark a position rather than a length
from a zero baseline, `Line`, `Dumbbell`, `Range`, `Arrow`, `Scatter` and `DotPlot`
(`TChartKindTraits.MarksPositionNotBaseline`, 4.1), also
add 4% headroom below the data minimum whenever `YAxis.MinValue` is automatic, regardless
of sign. `Bar`, `GroupedBar`, `StackedBar`, `Histogram`
and `Area` keep their zero baseline and stay out of this rule. Manual
`MinValue`/`MaxValue`/`Breaks` in the axis options override all of this,
as does a logarithmic scale, which replaces headroom entirely (4.15).
`MinOffset`/`MaxOffset` and `StartOnTick`/`EndOnTick` adjust the result (4.34).

How many automatic breaks the value axis gets depends on the room it has. The axis is first
computed for the default 5 (`TAxisScale.NiceAxisRange`), since the layout needs its labels
to size the insets. Once the plot frame is laid out, `PerformLayout` computes the axis again
with `TAxisScale.FittingTargetCount` (4.5) for the frame's height, or its width when
`Orientation = Horizontal`, and a label pitch of the largest label extent along the axis
plus
`AxisLabelGapAtReferenceScale` = 5 px (scaled by `ScaleFactor`), then lays the frame out
again for the new labels. A label's extent beside a vertical axis is the height of its
ink (`IChartTextInkMeasurer`, 4.6, falling back to the `MeasureText` height), since the
line spacing above and below the digits keeps neighbouring labels readable; under a
horizontal axis it is the measured width. A frame with room for 5 breaks gets the same breaks and the same
frame as before. The refit is skipped for `Pie`/`Donut` and when `YAxis.Visible` is False,
and it has no effect on manual, logarithmic or `StackMode.Proportions` breaks, which do not
take a target count.

Labels then keep their distance through a regular pattern. `DrawValueAxisLabels` takes the
smallest stride (1, 2, 3, ...) that draws at least two labels and keeps every two drawn
labels next to each other at least the average of their measured extents plus that 5 px gap
apart (a stride that leaves one label gives no scale and is passed over), and draws the label of
every stride-th break: counted from the first break when the stride steps from the first
exactly onto the last break (`LastIndex mod Stride = 0`), so both ends keep their label;
otherwise on the breaks a whole number of strides from zero (`(Round(Breaks[0] / Step) +
Index) mod Stride = 0`, with `Step = Breaks[1] - Breaks[0]`), so the labels stay on round
values (multiples of 40 for breaks 20 apart and a stride of 2) and a zero break keeps its
label. When not even the first and last label fit, only the first break is labelled. Stride
1 draws every label, so a chart whose labels already fit draws exactly what it always did.
This applies to every value axis, manual and logarithmic breaks included.

Gridlines are drawn per break across the plot area on the value axis, whether the break's
label is drawn or not; the baseline at value 0 on top of them
(never drawn for a logarithmic axis, since 0 cannot be in its range; see 4.15). `Pie`/
`Donut` have no value axis and skip this whole computation, and skip `DrawAxisLabels`,
`DrawGrid` and `DrawValueLabels` (4.12) entirely: see 4.23. Category axis: a label is
centered under (or left of, when `Orientation = Horizontal`) its band, but is drawn only
when it fits beside its neighbours: `TChartRenderJob.CategoryLabelPlacements` walks
categories left to right (top to bottom when horizontal) and gives each label the first
axis row it fits on, where a label fits an empty row, or one whose last label is at least
the average of the two labels' measured extents plus `AxisLabelGapAtReferenceScale` =
5 px (scaled by `ScaleFactor`) away, so two labels on a row never touch (`(Index -
LastInRow) * CategoryBand` against `IChartCanvas.
MeasureText` on the actual label text and the actual `AxisTextStyle`; width for a vertical
chart, height for a horizontal one, since a horizontal chart stacks its category labels one
per row down the left edge, where height, not width, is the scarce dimension). A label that
fits no row is dropped. The default axis has one row, which makes this exactly the
walk it has always been: index 0 is always kept, since nothing has been placed when it is
offered the only row, and every later label is kept only when it clears the last one kept.
`XAxis.CategoryLabelLayout = Staggered` gives the axis of a vertical chart a second row
instead of dropping a crowded label straight away (4.28). This
is deterministic (the same categories, band, rows and font always select the same
placements) and
applies to every kind that draws a discrete category axis, including `Histogram`; there is
no separate fixed-count thinning rule anywhere, since a measured fit is strictly more
accurate than a fixed count and a second thinning rule alongside it would just be
duplicate logic that could drift out of
sync. For `Line`, `Area` and `Scatter` the X axis uses `NiceBreaks` over the X range
(`TChartKindTraits.UsesContinuousX`, 4.1), or, when `XAxis.DateMode <>
None`, a date-aware axis instead (4.16); a continuous X axis draws every break's label
unthinned, since `NiceBreaks`/`DateBreaks` already keep to roughly 5-8 breaks by
construction.

`Orientation = Horizontal` swaps the roles of the axes: categories run top to bottom,
values run left to right, gridlines become vertical.

Series drawing per kind (band = plot width / category count):

- `Line`: one polyline per series, `SeriesLineWidth`.
- `Area`: polygon from the line down to the baseline, series color; polyline on top.
- `Bar`: one bar per category, width 0.7 * band, centered.
- `GroupedBar`: bars of the series side by side inside 0.7 * band (dodge).
- `StackedBar`: segments stacked in series order, positive segments accumulating away
  from the baseline on one side and negative segments on the other (diverging stacking,
  with separate positive and negative running totals per category); `LegendReversed`
  only affects the legend, not stacking order.
- `Histogram`: like `Bar` but bar width = band minus a 1 px gap on each side; its category
  labels are thinned by the same measured-fit rule as every other discrete category axis,
  described just above.
- `Dumbbell`: per category a connector line (ChartLightGrey, width 3) from `Values[i]`
  to `EndValues[i]` with a circle (radius 5) at each end: start = ChartOrange,
  end = ChartBlue.
- `Scatter`: see 4.19. One filled circle per point, no connecting line; radius is
  `ScatterPointRadius` when the series' `Sizes` is empty, otherwise area-proportional
  between `MinBubbleRadius` and `MaxBubbleRadius` (a bubble series).
- `DotPlot`: see 4.20. One filled circle per category per series, all series sharing the
  same category position (no dodge offset), radius `ScatterPointRadius`.
- `Range`: see 4.21. One filled rectangle per category from `Values[i]` to `EndValues[i]`,
  width `0.7 * band`, like `Bar`.
- `Arrow`: see 4.22. One line with an arrowhead per category from `Values[i]` to
  `EndValues[i]`, reusing the shared `TChartArrowPainter` helper.
- `Pie`, `Donut`: no category/value axis and no band; see 4.23 and 4.24.

Value labels (4.12) draw next, above the series but below annotations, when
`ValueLabels <> None`; not drawn for `Pie`/`Donut`, which label their segments
unconditionally instead (4.23). Annotations render last, above series and value labels,
mapped through the same mappers, except `HorizontalRangeOverlay`/`VerticalRangeOverlay`
(4.18), which render immediately after axis labels and before gridlines, so they sit
behind the grid and the series rather than on top of them; `DrawAnnotation`'s dispatch
excludes these two kinds (already drawn) when it runs the remaining annotations.
`HorizontalLine`/`VerticalLine`/`HorizontalRangeOverlay`/`VerticalRangeOverlay` span the
full plot area.

The renderer must not mutate the plot. A plot with no series draws just the background
and produces an empty hit map: painting a control before its data arrives is a normal
state and never raises. Once a series is present, the renderer validates the input up
front and raises `EChart4DException` with a clear message for mismatched lengths
(categories vs values), a series without values, a NaN value, a reversed manual axis
range (`MinValue` above `MaxValue`), a `LogBase` not greater than 1, and a manual
`MinValue`/`MaxValue` that is not strictly positive on a logarithmic axis.

### 4.9 Chart4D.VCL.pas (Source\VCL)

```pascal
type
  TGdiPlusChartCanvas = class(TInterfacedObject, IChartCanvas)
  public
    constructor Create(const Graphics: TGPGraphics);
    // implements every IChartCanvas method with antialiasing enabled
  end;

  TChartPainter = class
  public
    constructor Create(const Plot: TChartPlot);   // not owned
    destructor Destroy; override;
    procedure Paint(const TargetCanvas: TCanvas; const Width, Height: Integer); overload;
    procedure Paint(const TargetCanvas: TCanvas; const Bounds: TRect); overload;
    procedure RenderToBackBuffer(const Width, Height: Integer);
    procedure MouseMove(const X, Y: Integer);
    procedure MouseLeave;
    property View: TChartView read ...;           // owned
  end;

  TChart4D = class(TGraphicControl)
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SaveToPng(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);
    procedure SaveToSvg(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);   // see 4.36
    property Plot: TChartPlot read ...;   // owned
  published
    // Every property below mirrors the one of the same name on Plot, so the Object
    // Inspector reaches the settings that are a single value. Series, categories and
    // annotations stay in code: they do not stream to a DFM.
    property Kind: TChartKind default TChartKind.Line;
    property Title: string;
    property Subtitle: string;
    property TitleAlignment: TTextAlignH default TTextAlignH.Left;
    property SubtitleAlignment: TTextAlignH default TTextAlignH.Left;
    property Source: string;
    property Orientation: TChartOrientation default TChartOrientation.Vertical;
    property StackMode: TStackMode default TStackMode.Values;
    property LegendPosition: TLegendPosition default TLegendPosition.Top;
    property LegendReversed: Boolean default False;
    property LegendForSingleItem: Boolean default False;
    property ValueLabels: TValueLabelMode default TValueLabelMode.None;
    property ValueLabelOverlap: TValueLabelOverlap default TValueLabelOverlap.Hide;
    property ValueLabelSpacing: Integer default 0;
    property ValueLabelColor: TValueLabelColor default TValueLabelColor.Text;
    property ValueLabelDistance: Integer default DefaultValueLabelDistance;
    property BarValueLabelPosition: TBarValueLabelPosition default TBarValueLabelPosition.Auto;
    property HighlightedSeriesIndex: Integer default NoHighlightedSeries;
    property DonutCenterText: string;
    property ShowTooltips: Boolean default True;
    property TooltipFormat: string;                // see 4.33
    property Align;
    property Anchors;
    property Constraints;
    property Enabled;
    property Hint;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property Visible;
    property OnDataPointHover: TChartHoverEvent;
    property OnAfterRender: TChartRenderEvent;     // see 4.31
    property OnTooltipText: TChartTooltipTextEvent; // see 4.33
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
  end;
```

Implementation notes: `SmoothingModeAntiAlias`, `TextRenderingHintAntiAliasGridFit`;
fonts created with `UnitPixel` so style sizes are pixels. `TAlphaColor` maps 1:1 to the
GDI+ ARGB color value. `SaveToPng` renders into a `TGPBitmap` through
`View.RenderSnapshot`, so `OnAfterRender` fires for the export too, and saves with the PNG
encoder CLSID; it raises `EChart4DException` when the plot has no series to export,
whereas painting an empty control does not (4.8). Default control size 640x450. GDI+
startup/shutdown is handled by `Winapi.GDIPOBJ`.

`TChartPainter` (4.25) keeps its back buffer in a `pf32bit` `Vcl.Graphics.TBitmap` and renders
into it through a `TGdiPlusChartCanvas` on the bitmap's `HDC`; the tooltip overlay goes
through a second `TGdiPlusChartCanvas` on the target canvas' `HDC`, created only while
`View.HasOverlay` is true. `TChart4D` owns its plot and a painter on that plot, and passes
`Paint`, `Resize`, `MouseMove` and `CM_MOUSELEAVE` on to the painter. It maps the view's
`OnRepaintRequest` to `Invalidate`, so the control repaints on `Plot.OnChanged`, and re-fires
the view's `OnDataPointHover`, `OnAfterRender` and `OnTooltipText` with the control as `Sender`. The protected
`RenderChartToBackBuffer` passes the call on to `TChartPainter.RenderToBackBuffer`.

### 4.10 Chart4D.FMX.pas (Source\FMX)

```pascal
type
  TFmxChartCanvas = class(TInterfacedObject, IChartCanvas)
  public
    constructor Create(const Canvas: FMX.Graphics.TCanvas);
  end;

  TChartPainter = class
  public
    constructor Create(const Plot: TChartPlot);   // not owned
    destructor Destroy; override;
    procedure Paint(const TargetCanvas: FMX.Graphics.TCanvas; const Width, Height: Single); overload;
    procedure Paint(const TargetCanvas: FMX.Graphics.TCanvas; const Bounds: TRectF); overload;
    procedure RenderToBackBuffer(const Width, Height: Single);
    procedure MouseMove(const X, Y: Single);
    procedure MouseLeave;
    property View: TChartView read ...;           // owned
  end;

  TChart4D = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SaveToPng(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);
    procedure SaveToSvg(const FilePath: string;
                        const Width: Integer = DefaultExportWidth;
                        const Height: Integer = DefaultExportHeight);   // see 4.36
    property Plot: TChartPlot read ...;
  published
    // The same mirrored plot settings as the VCL control (4.9), followed by the FMX
    // control properties: Align, Anchors, ClipChildren, Cursor, Enabled, Height, HitTest,
    // Margins, Opacity, Padding, Position, RotationAngle, RotationCenter, Scale, Size,
    // Visible, Width, the mouse events, OnDataPointHover, OnAfterRender (4.31) and
    // OnTooltipText (4.33).
  end;
```

Text via `TTextLayout` (reliable measuring); `SaveToPng` via an offscreen
`FMX.Graphics.TBitmap` (`BeginScene`/`EndScene`, `SaveToFile`) through
`View.RenderSnapshot`, so `OnAfterRender` fires for the export too, raising the same
no-series `EChart4DException` as the VCL control.

`TChartPainter` (4.25) keeps its back buffer in an `FMX.Graphics.TBitmap` of
`Round(Width)` x `Round(Height)` pixels and renders into it between `BeginScene` and
`EndScene` through a `TFmxChartCanvas`, raising `EChart4DException` when the scene cannot
start; `Paint` expects `TargetCanvas` to be inside a scene already, as it is during a
control's `Paint`, and stretches the buffer to `Width` x `Height`. `TChart4D` owns its plot
and a painter on that plot, and passes `Paint`, `Resize`, `MouseMove` and `DoMouseLeave` on
to the painter. It maps the view's `OnRepaintRequest` to `Repaint`, so the control repaints
on `Plot.OnChanged`, and re-fires the view's `OnDataPointHover`, `OnAfterRender` and `OnTooltipText` with the
control as `Sender`. The protected `RenderChartToBackBuffer` passes the call on to
`TChartPainter.RenderToBackBuffer`.

### 4.11 Hover interaction (tooltips)

Hover interaction lives in the core units `Chart4D.Tooltip.pas`, `Chart4D.Hover.pas` and
`Chart4D.View.pas` (4.25) plus the declarations below in existing units.

In `Chart4D.Types.pas`:

```pascal
type
  TChartHitInfo = record
    HasHit: Boolean;
    SeriesIndex: Integer;
    PointIndex: Integer;
    SeriesName: string;
    CategoryLabel: string;   // category label, or formatted X value for Line/Area (a date, 4.16)
    Value: Double;
    HasPercentage: Boolean;  // a share of a total: pie/donut wedge, stack segment (4.33)
    Percentage: Double;      // that share in percent, e.g. 45.5; 0 without one
    AnchorX: Single;         // pixel anchor of the data point / bar
    AnchorY: Single;
    Color: TAlphaColor;      // resolved series color
    Shape: TChartMarkShape;  // Point, Bar or Wedge: the mark the point is drawn as (4.35)
    Bounds: TRectF;          // the bar, when Shape = Bar
    Sector: TChartSector;    // the wedge, when Shape = Wedge
  end;

  TChartMarkShape = (Point, Bar, Wedge);

  TChartSector = record
    Center: TPointF;
    InnerRadius: Single;     // 0 for a Pie wedge
    OuterRadius: Single;
    StartAngle: Single;      // degrees, clockwise from 3 o'clock
    SweepAngle: Single;      // degrees
    class function Create(const Center: TPointF; const InnerRadius, OuterRadius, StartAngle,
                          SweepAngle: Single): TChartSector; static;
    function IsRing: Boolean;        // InnerRadius > 0
    function IsFullCircle: Boolean;  // SweepAngle = 360
  end;

  TChartHitTarget = record
    Bounds: TRectF;          // hit rectangle (bars, stack segments)
    Center: TPointF;         // hit center (line points, dumbbell dots)
    Radius: Single;          // > 0: circular target, Bounds ignored
    Info: TChartHitInfo;
  end;
```

In `Chart4D.Renderer.pas` (the map-less `Render` overload delegates to this one with a
discarded map, and this one takes the data points of the layout overload of 4.31):

```pascal
class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                       const Width, Height: Single;
                       out HitMap: TArray<TChartHitTarget>); overload;
```

The hit map contains one target per data point: circular targets (radius 12) for
`Line`/`Area` points and dumbbell dots, rectangular targets for bars, grouped bars,
stack segments and histogram bins. `Info.CategoryLabel` holds the category text (or
the formatted X value for Line/Area, which is the point's date on a date axis, 4.16);
`Info.Color` the resolved series color. The hit map
sets `Info.Shape` from the kind of target: `Bar` with `Info.Bounds` for every rectangular
target, `Wedge` with `Info.Sector` for every sector target, and `Point` for the circular
ones, so the overlay can outline the hovered mark (4.35).

`Chart4D.Tooltip.pas`:

```pascal
type
  TChartTooltip = class
  public
    class function FindTarget(const HitMap: TArray<TChartHitTarget>;
                              const X, Y: Single; out Info: TChartHitInfo): Boolean; static;
    class function BuildText(const Info: TChartHitInfo; const TooltipFormat: string;
                             const ValueOptions: TAxisOptions;
                             const PercentageDecimals: Integer): string; static;   // see 4.33
    class procedure Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                         const Info: TChartHitInfo;
                         const Width, Height: Single;
                         const LocaleName: string = '';
                         const Decimals: Integer = AutomaticDecimals;
                         const UseThousandSeparator: Boolean = False); overload; static;
    class procedure Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                         const Info: TChartHitInfo; const Text: string;
                         const Width, Height: Single); overload; static;          // see 4.33
  end;
```

The first `Draw` overload draws the default text of `BuildText` (4.33) through the second.
Its trailing `LocaleName` parameter defaults to `''` (invariant). When non-empty it
is used to format `Info.Value` via the locale `TAxisScale.FormatValue` overload (4.14)
instead of the invariant one; callers pass the hovered axis' `LocaleName` (typically `Plot.YAxis
.LocaleName`). `Decimals` follows it and defaults to `AutomaticDecimals`; it fixes how
many decimals `Info.Value` is shown with (4.27). `UseThousandSeparator` follows that and
defaults to `False`; it groups that value's digits. The three are the value axis' own
number formatting, and a caller passes all three from that one axis, so a tooltip reads
the way the axis beside it does: `TChartView.DrawOverlay` passes `Plot.YAxis` to `BuildText`,
which formats the value with its `LocaleName`, `Decimals` and `UseThousandSeparator`. `TChartHitTarget` carries sector fields for `Pie`/`Donut` hit-testing, and
`TChartTooltip`'s private `TargetContainsPoint` has a branch for them; both are
specified in 4.23, the section that introduces sectors, rather than here.

`FindTarget` returns the target whose center/rect is closest to `(X, Y)` among those
containing the point (circular: distance <= radius; rect: point inside). `Draw`
renders a highlight circle (radius 5, `Info.Color`) at the anchor, or, when the style's
`HoverBorderWidth` is above 0 and `Info.Shape` is `Bar` or `Wedge`, the hover border
along that mark's outline instead (4.35), and then a tooltip box on top of it
per the section 3 style: text `'<SeriesName>'` on the first line (omitted when the
series has no name) and `'<CategoryLabel>: <formatted Value>'` on the second. When the
category label is empty or only whitespace the box has one line,
`'<SeriesName>: <formatted Value>'`, or the formatted value alone when the series has
no name either. The box is positioned 12 px above the anchor, clamped inside the chart
bounds, background white, border $FFCBCBCB. The white is the constant `ChartLabelBackground`, never the style's
`LabelBackgroundColor`: the tooltip floats over whatever ink is under the pointer, with no
single color behind it to contrast against, so it keeps an opaque box whatever the labels
do (4.29). The text is drawn in the style's `TooltipFontSize`, or in its `CaptionFontSize`
when `TooltipFontSize` is 0, the default, and like the box it scales with `ScaleFactor`.

Both controls (`Chart4D.VCL.pas`, `Chart4D.FMX.pas`):

- Public property `ShowTooltips: Boolean` (default True) and event
  `OnDataPointHover: TChartHoverEvent` (`procedure(Sender: TObject; const Info: TChartHitInfo) of object`,
  declared in `Chart4D.Types.pas`; fired when the hovered target changes, also with
  `HasHit = False` when the pointer leaves all targets).
- The control stores the hit map produced during `Paint` and hit-tests it on mouse
  move (no re-layout per move). When the hovered target changes it repaints; the
  paint pass draws the tooltip last via `TChartTooltip.Draw`.
- Mouse leave clears the hover state and repaints.
- `SaveToPng` never draws tooltips.
- Both controls delegate all of this to a `TChartView` (`Chart4D.View.pas`, 4.25) through
  their framework's `TChartPainter`. The view holds a `TChartHoverState`
  (`Chart4D.Hover.pas`), which owns the hit map, the hovered point, and the rule for whether
  a pointer move changed it. `MoveTo` and `Leave` return whether anything changed, which is
  the only moment the view fires `OnDataPointHover` and requests a repaint. The rule and
  its use live in the RTL-only core so the VCL and FMX controls cannot drift apart on it;
  only the back buffer, the canvas adapter, and `Invalidate` versus `Repaint` differ.
- `ShowTooltips` reads and writes `View.ShowTooltips`; the control's `OnDataPointHover` is
  fired with the control, not the view, as `Sender`.
- `TooltipFormat` reads and writes `View.TooltipFormat`, and `OnTooltipText` is fired with
  the control as `Sender` (4.33).
- The three core units are part of `Chart4D_R.dpk`/`.dproj`.

### 4.12 Value labels

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TValueLabelMode = (None, All, FirstAndLast, Extremes);
  TValueLabelOverlap = (None, Hide, Move);
  TValueLabelColor = (Text, Series);
  TBarValueLabelPosition = (Auto, Inside, Outside);
{$SCOPEDENUMS OFF}
```

`TChartPlot` carries `property ValueLabels: TValueLabelMode` (4.7),
default `None`. `None` draws no value labels, so the capability is
purely opt-in per plot.

Value labels are drawn from the same anchor points as the hit map (built during
`DrawSeries`), as a `DrawValueLabels` step that runs after `DrawSeries` and before
`DrawAnnotations` (4.8), skipped entirely when `ValueLabels = None` or `Kind in [Pie,
Donut]` (which label their segments unconditionally instead, 4.23).

**Grouping.** A "group" is the unit `FirstAndLast`/`Extremes` select within: one group per
series for `Line`, `Area`, `Scatter`/bubble, `GroupedBar`, `StackedBar`, `DotPlot`; one
group (the single series) for `Bar`, `Histogram`; two groups, "Start" and "End", for
`Dumbbell`/`Range` (all start-of-connector points across categories, and all
end-of-connector points across categories); one group, "End", for `Arrow` (only the
arrowhead points are ever candidates, never the start points; see placement below). A
range-band series (4.17) is not a group at all and never receives value labels: a band
draws a shaded region, not marks, so it has no points to label. This
grouping exists only to decide which points are candidates; it does not read or change
`TChartHitInfo.SeriesIndex`.

**Selection**, within each group, ordered by the group's own point/category index:

- `All`: every point in the group.
- `FirstAndLast`: the first and last point in the group.
- `Extremes`: the point with the minimum `Value` and the point with the maximum `Value`
  in the group; when several points tie for a minimum or maximum, the first one in index
  order is kept and the later ties are dropped, so the result is always exactly zero, one,
  or two points per group, deterministically.

**Placement**, at the reference scale (distances scaled by `ScaleFactor`), text formatted
as `TAxisScale.FormatAxisValue(Value, YAxis) + YAxis.LabelSuffix` (the suffix always
appended, unlike axis break labels, since each value label stands alone; `YAxis.Decimals`
per 4.27, `YAxis.LocaleName` per 4.14). A label's box sits beside the point it labels,
never on it: its near edge lies `ValueLabelDistance` px from the point, in a
direction along one of the axes. `TChartPlot` carries `property ValueLabelDistance:
Integer`, default `DefaultValueLabelDistance` (4, in `Chart4D.Consts`), in pixels at the
reference scale; the name follows DevExpress' `LineLength`, TeeChart's `ArrowLength` and
Chart.js' `offset`. Each candidate lists its directions in order of preference. The first
direction wins whose box, clamped into the value label bounds (below), is not moved back
towards the point; a shift across the direction keeps the box beside the point and is
allowed. When every direction would move back, the one that moves back least is used.

- `Line`, `Area`: across the series (up when `Vertical`, right when `Horizontal`), then the
  opposite side. A valley, a point whose two neighbours both lie across the series from it,
  prefers the opposite side, out of the dip. The first point of a series prefers to sit
  before the line and the last point after it (left and right when `Vertical`, above and
  below when `Horizontal`), so neither label covers an end of the line.
- `Scatter`/bubble, `DotPlot`: across the series, then the opposite side.
- `Bar`, `GroupedBar`, `Histogram`, and each `StackedBar` segment: at the value edge
  opposite the baseline (the bar/segment top when `Vertical`, its right edge when
  `Horizontal`), with "past" meaning away from the baseline pixel (`FValueMapper.Map(0)`)
  along the value axis. `TChartPlot` carries `property BarValueLabelPosition:
  TBarValueLabelPosition`, default `Auto`, modelled on `SegmentLabelPosition` (4.29):
  - `Auto`: past that edge; just inside it when there is no room past it.
  - `Inside`: just inside that edge, `ValueLabelDistance` px from it; past it when the box
    plus that distance is longer, along the value axis, than the bar or, for `StackedBar`,
    than the segment itself, and also when the box, padding included, is wider across the
    bar than the bar is thick (its height on a `Horizontal` chart, its width on a
    `Vertical` one). A label that sticks out of the sides of a thin bar would cover the
    bars next to it.
  - `Outside`: past that edge only. Without room past it the box is clamped into the value
    label bounds like any other, which can push it back over the end of the bar.

  `StackedBar` uses the segment's own `RawValue` (matching `Info.Value` for that segment's
  hit target), not the cumulative total.
- `Dumbbell`, `Range`: one label per end, on the side away from the other end along the
  value axis (i.e. the "Start" label sits further from "End", and vice versa).
- `Arrow`: one label at the end (arrowhead) point only, beyond the arrowhead along the
  arrow's own direction.

**Room at the ends of a line.** With `ValueLabels <> None`, a `Vertical` `Line` or `Area`
chart pulls its data area in from the plot frame by the room its first and last labels
need: the widest first (or last) label of any series, plus its box padding and
`ValueLabelDistance`. On the right, the room already kept for half of the last X axis label
counts towards it. Gridlines, the baseline and the value axis labels keep to the frame; only the marks and
the X axis positions move.

Every label is drawn with the same background rectangle and 3 px padding as a
`TextLabel` annotation (4.1), in the style's `LabelBackgroundColor` (opaque white by
default, 4.29), text in `AxisFontSize`/`TextColor`. A fully transparent
`LabelBackgroundColor` draws no rectangle, but the rectangle still counts for the overlap
rule below. A `ValueLabelBorderWidth` above 0 draws a border inside the rectangle (4.35).

**Label color.** `TChartPlot` carries `property ValueLabelColor: TValueLabelColor`, default
`Text`, which draws the text in the style's `TextColor` as above. `Series` draws it in the
color of the mark the label belongs to, so a label at the end of a line reads as part of
that line: `SeriesColor(i)` of its series (muted grey for a series that
`HighlightedSeriesIndex` mutes, as its mark is), the segment's series color on `StackedBar`,
and on `Dumbbell` the color of its own dot, orange for the start and blue for the end. The
box keeps `LabelBackgroundColor` either way, and the color changes neither the size nor the
place of a label. Datawrapper colors line labels the same way. A series color too light to
read as text is darkened in the same hue until it reaches the style's
`ValueLabelMinimumContrast` against the box composited over the chart background,
`TChartColors.DarkenedForContrast(Color, Blend(LabelBackgroundColor, BackgroundColor),
ValueLabelMinimumContrast)` (4.3); a color that already reaches it is drawn exactly.
`ValueLabelMinimumContrast` defaults to 3, the WCAG minimum for large text and graphical
objects, rather than the 4.5 of `MinimumTextContrast` (4.29), so a label stays close to the
color of its line; 1 or less, including the 0 of a zeroed record, never darkens. On the
default white box at 3 that darkens the palette orange, `#FAAB18`, to `#C68713` (about 3.05
to 1), and leaves blue, dark red and green as they are. Like `ValueLabelOverlap`,
`ValueLabelColor` does not apply to the segment labels of `Pie` and `Donut`.

**Deterministic overlap avoidance.** `TChartPlot` carries `property ValueLabelOverlap:
TValueLabelOverlap`, default `Hide`, and `property ValueLabelSpacing: Integer`, default 0:
the smallest gap, in pixels at the reference scale (scaled by `ScaleFactor`), that `Hide`
and `Move` keep between two value label boxes. Two boxes collide when one, grown by the
spacing on every side, intersects the other (`TRectF.IntersectsWith`, so at spacing 0 boxes
may touch). The names follow DevExpress' `ResolveOverlappingMode` (`None`,
`HideOverlapped`, `JustifyAroundPoint`) and `ResolveOverlappingIndent`. Candidates across
every group are generated in a single fixed order: outer loop over series index as stored in `Plot.Series` (or, for
`Dumbbell`/`Range`, "Start" group before "End" group), inner loop over category/point
index, exactly the order `DrawSeries` already iterates in. For each candidate in that
order: compute its background rectangle at the placement above and clamp it into the value
label bounds defined below. Then, per `ValueLabelOverlap`:

- `Hide`: if the clamped rectangle collides with the rectangle of any label already drawn
  earlier in this pass, skip this candidate entirely (it is not drawn, and not shifted
  further); otherwise draw it and add its clamped rectangle to the "already drawn" list for
  the rest of the pass. This is a first-come-first-served rule over a fixed order, so it
  needs no randomization or iteration and always yields the same result for the same
  input; it is also exactly the rule `Pie`/`Donut` reuse for segment labels (4.23), over
  the segments largest first.
- `None`: draw every candidate at its clamped rectangle, overlaps and all.
- `Move`: compute every clamped rectangle first, then push colliding ones apart along the
  value axis (vertically when `Vertical`, horizontally when `Horizontal`); the other axis
  is left alone. Every label starts in a cluster of its own. While two labels of different
  clusters collide, their clusters are joined and stacked as one column between the ends
  of the value label bounds on the value axis, the way outside pie labels are (4.23,
  `TLabelColumn`): in the order of where the labels want to be, each label stays where it
  wants to be unless it comes closer than the spacing to its neighbour, in which case the
  neighbours are pushed apart just far enough. When a column is longer than the bounds,
  labels are left out latest in the fixed order first, the same labels `Hide` leaves out
  first. Labels that collide with nothing stay exactly where `Hide` draws them. Each round
  joins two clusters, so the result is reached in at most one round per label and is the
  same for the same input. On a kind that draws bars (`Bar`, `GroupedBar`, `StackedBar`,
  `Histogram`, `TChartKindTraits.DrawsBars`) `Move` acts as `Hide`: a label moved along the
  value axis would cover the end of its bar and make the bar look shorter. DevExpress makes
  the same exception for its `JustifyAroundPoint`.

It only considers other value labels drawn in the same pass, not pre-existing manual
annotations, which are drawn afterward and are the caller's own responsibility to place.
`ValueLabelOverlap` and `ValueLabelSpacing` do not apply to the segment labels of `Pie` and
`Donut`, which keep their own rules (4.23).

**Value label bounds.** The margin-adjusted chart bounds used by
`TChartLabelPlacer.ClampShift` for
`TextLabel` annotations, narrowed to the top of the plot frame, so a label never runs into
the title, subtitle or legend, and to the plot frame on each edge that carries axis labels: the left edge when the left-edge axis is visible, the bottom edge when the
bottom-edge axis is visible (which edge that is follows `Orientation`, exactly as
`ComputeLeftInset` and `ComputeBottomAxisLabelHeight` already determine it). A value label
therefore never covers an axis break or category label; it is moved inside the plot area
instead. It is never dropped for overlapping an axis label, because an axis label is
secondary furniture and a value label is the subject of the chart. When zero lies inside
the value range and every value of the chart lies on one side of it (the data range of
4.8, before headroom), the bounds are also narrowed to the zero line on the other side:
with no value below zero the bottom edge moves up to it (the left edge moves right to it
when `Horizontal`), with no value above zero the top edge moves down to it (the right edge
moves left to it). The headroom below or above the data then holds marks only, so a label,
under `Hide`, `None` and `Move` alike, never sits across the zero line from all of the data,
next to the axis labels, where it would read as one of them. `Pie` and `Donut` have
no axis labels, so no narrowing applies to their segment labels and the plain
margin-adjusted bounds are used.

### 4.13 Series highlighting

No dedicated type. `TChartPlot` carries `property HighlightedSeriesIndex: Integer`,
default `-1` (declared in 4.7), and `SeriesColor` behaves as specified in 4.7: at `-1`
(default) or an out-of-range index, the plain palette resolution applies. Setting
`HighlightedSeriesIndex` fires `OnChanged` like every other mutator.

Because the legend (`BuildSeriesLegendItems`, 4.8) and every series-drawing routine
resolve their color through `SeriesColor`, highlighting needs no other renderer logic:
the muted `ChartLightGrey` and the still-resolved highlighted color both flow through
automatically, to the series' own ink and to its legend swatch alike.

Has no visible effect on `Bar`, `Histogram`, `Dumbbell`, `Range`, `Arrow` (single series
per plot, nothing to contrast against) or `Pie`/`Donut` (exactly one series, many
categories; highlighting one wedge is not part of this capability). Meaningful for `Line`,
`Area`, `GroupedBar`, `StackedBar`, `Scatter`/bubble, `DotPlot`.

### 4.14 Locale-aware number formatting

No dedicated type. `TAxisOptions` carries `LocaleName: string`, default `''` (declared
in 4.5);
`TAxisScale` has the `FormatValue` overload taking a `LocaleName`, and `BuildLabels`
dispatches to it automatically per axis (4.5); `TChartTooltip.Draw` takes a trailing
`LocaleName` parameter, default `''` (4.11).

`LocaleName` is empty by default, so a chart keeps
the fixed English invariant formatting (`.` decimal, `,` thousands) until a caller opts
in; this is deliberate, so test output stays reproducible.
A caller who wants Dutch or German output sets, for example, `Plot.YAxis.LocaleName :=
'nl-NL'`, which affects axis break labels (`BuildLabels`) and, when the hosting control
threads it through to `TChartTooltip.Draw`, the tooltip's value text too, and value labels
(4.12). `XAxis.LocaleName` also formats the continuous-X point label in a tooltip's
category line. The two axes' locales are independent; a chart may show an invariant value
axis and a localized date axis (4.16), or vice versa. `LocaleName` picks the separators, `Decimals`
(4.27) picks how many decimals follow them; the two are set and applied independently.

### 4.15 Logarithmic value axis

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TAxisScaleKind = (Linear, Logarithmic);
{$SCOPEDENUMS OFF}
```

`TAxisOptions` carries `Scale: TAxisScaleKind` (default `Linear`) and `LogBase: Double`
(default 10), both declared in 4.5. `Linear` is the plain axis described in 4.5 and 4.8;
a logarithmic scale is opt-in per axis.

**Guard.** Before computing the value axis, when `YAxis.Scale = Logarithmic`, every value
that would feed `ComputeRawValueRange` for the plot's `Kind` (4.8) must be strictly greater
than 0; the first value found that is not raises
`EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Value])` (4.2). This mirrors
the existing guard-clause convention (e.g. `BinWidth <= 0`).

**Range and breaks.** For a logarithmic axis, `ApplyHeadroom` (4.8) is skipped entirely;
instead the data range `[DataMin, DataMax]` (after `ComputeRawValueRange`, before any
headroom) is snapped outward to `[LogBase^MinExponent, LogBase^MaxExponent]` where
`MinExponent := Floor(LogN(LogBase, DataMin))` and `MaxExponent :=
Ceil(LogN(LogBase, DataMax))`. `TAxisScale.LogBreaks(MinValue, MaxValue, LogBase)` (4.5)
returns `Power(LogBase, Exponent)` for every integer `Exponent` from `MinExponent` to
`MaxExponent` inclusive; it raises the same `SLogAxisRequiresPositiveValues` guard when
`MinValue <= 0`. Manual `YAxis.MinValue`/`MaxValue`/`Breaks` still override all of this,
applied after the snap, exactly as manual overrides are applied in the linear case.

**Mapping.** `TLinearMapper` itself is unchanged (4.5). The render job builds
`FValueMapper` with `DataMin`/`DataMax` set to the log-space bounds
(`LogN(LogBase, LogBase^MinExponent) = MinExponent`, and likewise `MaxExponent`), and,
wherever it would otherwise call `FValueMapper.Map(Value)` for an actual data value, calls
`FValueMapper.Map(LogN(LogBase, Value))` instead. This is the only change needed to every
series-drawing routine in 4.8: none of their pixel-geometry descriptions change, because
the transform happens once, at the point where a value enters the mapper.

**Baseline and gridlines.** Gridlines are still drawn once per break (now log-spaced,
visually the classic "1, 10, 100, 1000" ladder). The baseline at value 0 (`DrawBaseline`,
4.8) is never drawn for a logarithmic axis: `DrawBaseline`'s existing `IsZeroInRange`
check (`FValueDataMin <= 0`) is already always false once the guard above has passed
(every value, and hence `DataMin`, is `> 0`), so no extra branch is needed there.

**Scope.** Meaningful for any kind with a value axis: `Line`, `Bar`, `GroupedBar`,
`StackedBar`, `Histogram`, `Area`, `Dumbbell`, `Scatter`/bubble, `DotPlot`, `Range`,
`Arrow`. Meaningless for `Pie`/`Donut`, which have no value axis at all (4.23); `YAxis
.Scale` is ignored for those kinds. Not supported together with `DateMode <> None` on the
same axis (4.5).

### 4.16 Date axis

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TAxisDateMode = (None, Auto, Day, Month, Quarter, Year);
{$SCOPEDENUMS OFF}
```

`TAxisOptions` carries `DateMode: TAxisDateMode` (default `None`), declared in 4.5.
`None` keeps the plain numeric X axis, so a date axis is opt-in per axis. X values
are `TDateTime` (`= type Double`) compatible, so no series-level support is needed: a
`Line`/`Area`/`Scatter` series' `XValues` can hold dates as they are; setting `XAxis
.DateMode` only changes how the render job picks breaks and labels for them. Meaningful
only for a continuous X axis (`Line`, `Area`, `Scatter`, 4.19); has no effect on a
category X axis or on `YAxis`.

**`ResolveDateMode(MinValue, MaxValue, Mode)`.** Returns `Mode` unchanged unless `Mode =
Auto`, in which case it picks a concrete mode from the span in days,
`SpanDays := MaxValue - MinValue`, by fixed thresholds: `SpanDays <= 60` &rarr; `Day`;
`<= 730` (about 2 years) &rarr; `Month`; `<= 2920` (about 8 years) &rarr; `Quarter`;
otherwise `Year`. Fixed thresholds, rather than a dynamic search for a break count, keep
the choice a pure function of the span that two implementations compute identically.

**`DateBreaks(MinValue, MaxValue, Mode)`**, `Mode` already resolved (never `Auto`):
breaks are calendar-aligned, using `System.DateUtils`, and, like `NiceBreaks` (4.5), all
lie inside `[MinValue, MaxValue]`.

- `Day`: candidate steps `[1, 2, 5, 7, 14, 30]` days; pick the smallest candidate `>=
  SpanDays / 5` (target ~5 breaks). Breaks start at `Ceil(MinValue)` (the first whole day
  `>= MinValue`) and step forward by the chosen number of days while `<= MaxValue`.
- `Month`: candidate steps `[1, 2, 3, 6, 12]` months; pick the smallest candidate `>=
  MonthsBetween(MaxValue, MinValue) / 5`. Breaks start at the first day of the first
  month whose start is `>= MinValue`, stepping forward with `IncMonth` by the chosen
  number of months while `<= MaxValue`.
- `Quarter`: candidate steps `[1, 2, 4, 8]` quarters (1 quarter = 3 months); pick the
  smallest candidate `>= (MonthsBetween(MaxValue, MinValue) / 3) / 5`. Breaks start at the
  first day of the first calendar quarter (`Month in [1, 4, 7, 10]`) whose start is `>=
  MinValue`, stepping by `3 * chosen-quarters` months while `<= MaxValue`.
- `Year`: step chosen the same way `NiceStep` (4.5) picks a linear step, applied to the
  year count instead of a raw value (`RawStep := YearsBetween(MaxValue, MinValue) / 4`,
  rounded up to the nearest of `1, 2, 5, 10, 20, 50, 100` using the same `< 1.5 &rarr; 1`,
  `< 3 &rarr; 2`, `< 7 &rarr; 5`, else `&rarr; 10`-times-magnitude table). Breaks start at
  `EncodeDate(FirstYear, 1, 1)` for the first year `>= MinValue`, stepping by the chosen
  number of years while `<= MaxValue`.

**`FormatDateValue(Value, Mode, LocaleName = '')`**, `Mode` already resolved: `Day` &rarr;
`'d MMM'`; `Month` &rarr; `'MMM yyyy'`; `Quarter` &rarr; `'Q' + IntToStr(Quarter) + ' ' +
IntToStr(Year)` (no native `FormatDateTime` quarter token); `Year` &rarr; `'yyyy'`; all via
`FormatDateTime` with `TFormatSettings.Invariant` when `LocaleName = ''`, otherwise
`TFormatSettings.Create(LocaleName)` (4.14).

**Integration.** In `ComputeContinuousXAxis` (4.8), when `XAxis.Breaks` is empty and
`XAxis.DateMode <> None`: resolve the mode once, from the data range, with
`ResolveDateMode`, then use
`DateBreaks`/`FormatDateValue` in place of `NiceBreaks`/`BuildLabels` for `FXBreaks`/
`FXBreakLabels`. That one resolved mode drives both break placement and label
formatting (4.5); the mode is never re-resolved from the break span, so labels always
match the granularity the breaks were placed at.
`UseThousandSeparator`/`LabelSuffix` are ignored. Manual `XAxis.Breaks`/
`BreakLabels` still win entirely, exactly as they do for the numeric case.

**Point labels.** The label of a single point, the `CategoryLabel` its hit target reports
(4.11) and so the category line of the tooltip and its `{Category}` (4.33), is the point's
own date on a date axis, never the number behind it. It goes through the same formatting
and `XAxis.LocaleName` as the break labels, at the mode `PointDateMode(XValues, Mode)`
returns for `Mode`, the axis' resolved mode, and `XValues`, the X values of every series:
the finer of `Mode` and the coarsest calendar boundary every X value lies on (`Year` for
1 January, `Quarter` for the first day of April, July or October, `Month` for the first
day of any other month, and `Day` for any other day or a value with a time of day). So a
point label is never coarser than the axis beside it, and never coarser than the data:
daily data on a month axis reads `15 Mar 2024`, not `Mar 2024` for every day of March, and
monthly data on a year axis reads `Mar 2024`. Highcharts picks its tooltip date format the
same way, from the interval between the points rather than from the axis' tick unit.
`FormatDatePoint(Value, Mode, LocaleName = '')` formats it exactly like `FormatDateValue`,
except that `Day` is `'d MMM yyyy'`: a tooltip is read on its own, and an axis of months or
longer does not say which year a day is in. Manual `BreakLabels` leave point labels alone.

### 4.17 Uncertainty and range bands

No dedicated type. `TChartSeries` carries `IsRangeBand: Boolean`, default `False` (4.4);
`TChartPlot` has `AddRangeBandSeries` (4.7). `False` keeps the plain `Line`/`Area`
rendering, so a band is opt-in per series.

A band series is meaningful only when the plot's `Kind` is `Line` or `Area`; on any other
kind `IsRangeBand` has no rendering effect (its rendering path never reads it), the same
scoping convention `EndValues` already uses for `Dumbbell`.

**Drawing.** Within `TLineSeriesRenderer`/`TAreaSeriesRenderer` (4.8), series are partitioned and
drawn in two passes, in series-list order within each pass: first every series with
`IsRangeBand = True`, then every series with `IsRangeBand = False`.
This partition, not raw list order, guarantees a band always renders behind any ordinary
line/area series, regardless of the order the caller added them in. For a band series: no
polyline and no hit targets are added the way an ordinary series' points are; instead, a
single filled polygon is drawn from the "low" points (`SeriesLinePoints` using `Values`)
forward and the "high" points (`SeriesLinePoints` using `EndValues`) backward, closing the
loop, filled with `SeriesColor(Index)` exactly as resolved, with no forced alpha (a
translucent band requires the caller to give the series a `Color` with a non-`$FF` alpha
channel, e.g. `$30107090`, the same convention as 4.18's overlay). No polyline is drawn on
top; a caller wanting a visible central line adds an ordinary `Line` series over the band.

**Hit targets.** Two circular targets per point (radius 12, matching `Line`'s own target
radius), at the low and high pixel positions, each reporting its own bound as `Value`,
and the same `SeriesName` and `CategoryLabel` (the formatted X value, or date label per
4.16) for both, so hovering the low edge of the band shows the low bound and hovering the
high edge shows the high bound.

**Validation.** When a band series' `EndValues` length does not match its `Values`
length, `EChart4DException.CreateFmt(SBandValueCountMismatch, [Series.Name, Length
(Values), Length(EndValues)])` (4.2), checked alongside the existing X/Y length guard for
`Line`/`Area` series (`ValidateLineSeriesLength`, 4.8).

### 4.18 Shaded range overlay

No dedicated type. `TAnnotationKind` has `HorizontalRangeOverlay`/`VerticalRangeOverlay`
(4.1); `TChartPlot` has `AddHorizontalRangeOverlay`/`AddVerticalRangeOverlay` (4.7).

**Geometry.** `HorizontalRangeOverlay` uses `Y` (low bound) and `Y2` (high bound), `X`/
`X2` unused; it is a filled rectangle between `FValueMapper.Map(Y)` and
`FValueMapper.Map(Y2)`, spanning `FPlotBounds.Left` to `.Right` when `Orientation =
Vertical`, or `.Top` to `.Bottom` when `Horizontal` (the same axis-swap `DrawHorizontal
LineAnnotation` already applies to a single value). `VerticalRangeOverlay` uses `X`/`X2`
(low/high bound on the category or continuous-X axis, via `CategoryAxisPixel`,
4.8) the same way `DrawVerticalLineAnnotation` maps a single `X`, spanning the full
perpendicular plot dimension. Both fill with `Annotation.Color` exactly as given (no
forced alpha; see 4.7's behavior note on these two methods).

**Draw order.** Both kinds are drawn as part of a `DrawRangeOverlays` step that runs
immediately after `DrawAxisLabels` and before `DrawGrid` (4.8), so the overlay sits behind
the gridlines, the baseline, and every series, matching the "zone marking behind the
series" intent of the kind. `DrawAnnotation`'s kind dispatch (4.8) excludes
these two kinds when the main annotation pass runs later, since they are already drawn.

**No hit map.** Unlike every other drawing path in this document, a range overlay
adds nothing to the hit map: it is background decoration, not a data point, so there is
nothing meaningful to report on hover; a tooltip on a background wash would be surprising
rather than useful. This is a deliberate, explicit exception to the general "every new
drawing path needs hit-map targets" rule.

### 4.19 Scatter and bubble

`TChartKind` includes `Scatter` (4.1). `TChartSeries` carries `Sizes: TArray<Double>`,
default empty (4.4). `TChartStyle` carries `ScatterPointRadius` (4), `MinBubbleRadius` (4),
and `MaxBubbleRadius` (24) (4.3). No dedicated `TChartPlot` method: a scatter series is an ordinary
`AddLineSeries` call (`Plot.Kind := TChartKind.Scatter;` set by the caller first, matching
the existing convention that `AddLineSeries` never sets `Kind` itself), with `Sizes`
optionally set afterward on the returned series to turn it into a bubble series.

A `Scatter` series reuses `SeriesLinePoints`/`EffectiveXValues` exactly as `Line` does
(4.8): `TChartKindTraits.UsesContinuousX` includes `Scatter` (4.1), and
`ComputeRawValueRange` gives it the
`Line`-like `ComputeSimpleValueRange(False)` branch (no forced 0),
since `Scatter` is not among the kinds that force 0. It also gets headroom below the
data minimum whenever `YAxis.MinValue` is automatic, exactly like `Line` (4.8), since a
scatter point marks a position rather than a length from a baseline the same way a line
point does. Drawing: for each point, one `FillCircle` at `XYPoint(XValues[i], Values[i])`;
no `DrawPolyline`.

**Bubble radius.** When a series' `Sizes` is empty, every point of that series draws at
the fixed `ScatterPointRadius`. When non-empty, radius is area-proportional (`Sqrt`
scaling, the perceptually correct convention for a size encoding), over a domain shared
across the whole plot for a fair comparison between series:
`MinSize`/`MaxSize` are the minimum/maximum of every value in every series' `Sizes` in the
plot (series without `Sizes` do not participate in this domain). For a point with size
`S`: `Radius := MinBubbleRadius + (MaxBubbleRadius - MinBubbleRadius) * Sqrt((S - MinSize)
/ (MaxSize - MinSize))`; when `MaxSize = MinSize` (degenerate, every sized point equal),
`Radius := (MinBubbleRadius + MaxBubbleRadius) / 2` for all of them, avoiding division by
zero, the same guard style `NiceBreaks` already uses for a degenerate value range (4.5).

**Hit targets.** One circular target per point, matching `Line`'s continuous-X
convention (`CategoryLabel` = formatted X value, or date label per 4.16) exactly,
except the radius is `Max(DrawnRadius, 12 * ScaleFactor)`, so a small or plain scatter
point still has at least the usual hoverable radius, while a large bubble is hoverable
across its full visible extent.

**Validation.** When a series' `Sizes` is non-empty and its length does not match
`Values`, `EChart4DException.CreateFmt(SSeriesSizeCountMismatch, [Series.Name, Length
(Values), Length(Sizes)])` (4.2), checked alongside the existing X/Y length guard.

### 4.20 Dot plot

`TChartKind` includes `DotPlot` (4.1). No dedicated `TChartSeries` or `TChartPlot` member: a dot
plot is `Categories` plus one or more ordinary `AddSeries`/`AddSeries(Name, Values)`
calls, exactly like `Bar`/`GroupedBar`, distinguished only by `Kind`; validated the same
way (`ValidateCategorySeries`, the same bucket `Bar`/`GroupedBar`/`StackedBar`/`Histogram`
fall into, 4.8).

Honors whichever `Orientation` is set (default `Vertical`), unlike `Dumbbell`, which
forces `Horizontal`; a dot plot does not need a fixed orientation to be readable.

Like `Scatter` (4.19) and `Dumbbell`, `DotPlot` never forces 0 into the value range (not
listed among the kinds that do, 4.8), which is the classic advantage of a dot plot over a bar
chart is exactly that its axis need not start at 0. It also gets headroom below the data
minimum whenever `YAxis.MinValue` is automatic (4.8), so the lowest dot does not land on the
plot boundary and collide with its own category label.

**Drawing.** For each series `j` and category `i`, one `FillCircle` at
`CategoryValuePoint(CategoryCenter(i), Values[j][i])`, radius `ScatterPointRadius` (the
same style field as 4.19, reused rather than duplicated). Multiple series at the same
category draw at the exact same category-center pixel, with no per-series dodge offset
(unlike `GroupedBar`), so they land "on the same row"; they are
distinguished only by color, and may visually overlap when their values coincide.

**Hit targets.** One circular target per series/category, matching `Bar`'s
`TChartHitMap.BuildInfo` fields (`SeriesIndex`, `SeriesName`, `CategoryLabel`, `Value`, `Color`)
exactly, radius `Max(ScatterPointRadius, 12 * ScaleFactor)` (the same minimum-hoverable-
size rule as 4.19).

Legend: `BuildSeriesLegendItems` (one item per named series) covers a
multi-series dot plot with no dot-plot-specific logic.

### 4.21 Range plot

`TChartKind` includes `Range` (4.1). `TChartPlot.AddRangeSeries(Name, LowValues, HighValues)`
(4.7): replaces all series with one named series, `Values := LowValues`, `EndValues :=
HighValues`, sets `Kind := Range` and `Orientation := Horizontal`, exactly like
`AddDumbbellSeries` except it also takes a `Name` and sets a different `Kind`.

Value range and headroom: computed exactly like `Dumbbell` (min/max across `Values` and
`EndValues`, no forced 0, headroom below the minimum when `YAxis.MinValue` is automatic;
4.8). Validated exactly like `Dumbbell`
(`Length(Values) = Length(EndValues)`, both matching `Categories` length), except the
count mismatch raises `EChart4DException.CreateFmt(SPairedValueCountMismatch,
['Range', Length(Values), Length(EndValues)])` (4.2). Every kind that reads `EndValues`
shares that one message, with its own name as the first format argument, which matches
`Dumbbell`'s wording exactly.

**Drawing.** One filled rectangle per category, from `Values[i]` to `EndValues[i]`, width
`0.7 * band` (the same width factor as `Bar`), in `SeriesColor(0)`, giving a solid "range
bar" rather than `Dumbbell`'s dots-and-connector.

**Hit targets.** One rectangular target per category (like `Bar`'s own target, not
`Dumbbell`'s two circles), spanning the same rectangle that was filled; `Info.Value :=
EndValues[i]` (the high bound), the same convention `StackedBar` already uses of reporting
a segment's own raw value rather than a derived one. `Info.SeriesName` is the series'
`Name` (may be non-empty, unlike `Dumbbell`'s hardcoded `''`).

### 4.22 Arrow plot

`TChartKind` includes `Arrow` (4.1). `TChartPlot.AddArrowSeries(Name, StartValues,
EndValues)` (4.7): replaces all series with one named series, `Values := StartValues`,
`EndValues := EndValues`, sets `Kind := Arrow` and `Orientation := Horizontal`, the same
shape as `AddRangeSeries` (4.21).

Value range, headroom, and validation: identical to `Range` (4.21), including reusing
`SPairedValueCountMismatch` with `'Arrow'` as the first format argument instead of
`'Range'`.

**Drawing.** One line with an arrowhead per category, from
`CategoryValuePoint(CategoryCenter(i), Values[i])` to
`CategoryValuePoint(CategoryCenter(i), EndValues[i])`, stroke width `SeriesLineWidth`,
color `SeriesColor(0)`, arrowhead drawn with the shared `TChartArrowPainter` helper
(4.8, already used for `Arrow`-kind annotations) unchanged.

The shaft stops where the two wings meet the line, at `ArrowHeadLength * Cos(25°)` back
from the tip, and not at the tip itself: a stroke drawn all the way to the apex sticks out
past the point by half its width, so the arrow appears to overshoot its own value. The
same applies to `Arrow` annotations (4.1), which share the helper. When the whole arrow is
shorter than that distance only the head is drawn.

**Hit targets.** Two circular targets per category (radius 12, matching `Dumbbell`'s
convention), at the start and end pixel positions, `Info.Color := SeriesColor(0)` for
both (unlike `Dumbbell`'s two fixed distinct colors, since visually this is one directional
arrow, not two independently colored ends), `Info.Value` the respective bound,
`Info.SeriesName` the series' `Name` for both.

### 4.23 Pie chart

`TChartKind` includes `Pie` (4.1). No dedicated `TChartSeries`/`TChartPlot` method: a pie chart is
`Categories` plus exactly one `AddSeries`/`AddSeries(Name, Values)` call.

**Validation.** `Plot.Series.Count <> 1` raises `EChart4DException.CreateFmt
(SPieRequiresSingleSeries, [Plot.Series.Count])` (4.2). Any value `< 0` raises
`EChart4DException.CreateFmt(SPieValuesMustBeNonNegative, [Value])`. When every value is
0 (including an empty series), every wedge has a sweep angle of 0 and nothing is drawn (no
exception), the same degenerate-total handling `SegmentValue` applies to a
zero-total stacked category (4.8): a data edge case, not a programming error, is not an
exception.

**Layout.** `Execute` (4.8) branches on `Kind in [Pie, Donut]` before its usual sequence:
`ValidateInput`, then a pie-specific layout (title/subtitle/legend exactly as in
`PerformLayout`, 4.8, but with insets always 0, per 4.8), then wedges and
segment labels, then `DrawAnnotations` (still supported: a caller may still add e.g. a
`TextLabel`), then `DrawFooter`. `ComputeValueAxis`, `ComputeCategoryAxis`,
`DrawAxisLabels`, `DrawGrid`, and `DrawValueLabels` (4.12) are not called at all for these
two kinds: there is no value axis, no category axis, no gridlines, and no baseline to
compute or draw for a shape with no axes. With no axes to define a data space,
`ComputeCircularAnnotationSpace` gives annotations a coordinate space of their own (4.1):
X is the 0-based category index, exactly as on a category chart, and Y is a fraction of
the plot height, 0 at the bottom edge and 1 at the top, so `(1, 0.5)` on a three-category
pie is the center of the plot rectangle.

**Geometry.** Center is the center of the plot rectangle (the content rect after title/
subtitle/legend/footer layout, with 0 insets). Outer radius is
`Min(PlotBounds.Width, PlotBounds.Height) / 2`. Wedges are drawn in category order,
starting at 12 o'clock and proceeding clockwise (screen-angle convention, 0&deg; at 3
o'clock, increasing clockwise, matching the existing `ArcTan2`-based convention already
used by `TChartArrowPainter`, 4.8): category `i`'s sweep angle is `360 * Values[i] / Total`
degrees; its start angle is `-90 + 360 * (sum of Values[0..i-1]) / Total` degrees, where
`Total` is the sum of every value.

Each wedge is drawn as a `FillPolygon` (`IChartCanvas` has no arc/sector primitive, and
none is added; a polygon approximation needs none, the same reasoning that already lets
`TChartArrowPainter` uses a plain triangle): the point list is `[Center] + ArcPoints(OuterRadius,
StartAngle, SweepAngle, SegmentCount)`, where `ArcPoints` samples the arc at `SegmentCount
+ 1` evenly spaced angles from `StartAngle` to `StartAngle + SweepAngle` inclusive, and
`SegmentCount := Max(2, Ceil(SweepAngle / 6))` (one segment per 6 degrees of sweep,
minimum 2, so even a very thin wedge is still a closed polygon). `FillPolygon` closes the
last point back to the first, back to `Center`.

**Segment labels**, drawn unconditionally (not gated by `ValueLabels`, 4.12, which has no
effect on `Pie`/`Donut`): for each wedge with a non-zero sweep angle, at the wedge's
mid-angle (`StartAngle + SweepAngle / 2`) and `0.65 * OuterRadius` from center, text
`Format('%s (%s)', [Categories[i], TAxisScale.FormatPercentage(Values[i] / Total, Options)])`,
where `Options` is `YAxis` with `Decimals` replaced by `SegmentLabelDecimals`, so a whole
percent unless `SegmentLabelDecimals` asks for decimals (4.27, 4.29), or the share or
the category alone, or no label at all, as `SegmentLabels` selects (4.29), with the same
background box as a value label (4.12), in `LabelBackgroundColor`, and text in whichever of
`TextColor` and white reads better over that box on its own wedge (4.29), and the exact same deterministic
overlap-avoidance rule from 4.12 (skip a candidate whose clamped box intersects an
already-drawn one), with its fixed order being the segments by value, largest first, and
equal values in category order. The largest segments are the ones a reader looks for, so
when two labels collide it is the smaller segment's that goes; a tiny segment early in the
category list no longer pushes out the label of a much larger one after it. The tie-break
makes the order total, so the same data always keeps the same labels. The order decides
only which labels survive; every label still sits on its own wedge's mid-angle, and the
wedges, legend and hit targets stay in category order. Labels are drawn in a second pass, after
every wedge: a label drawn right after its own wedge would be painted over by the next
one, and would still hold its place against the labels after it, so a visible label could
be dropped for colliding with one nobody can see.

With `SegmentLabelPosition = Outside` (4.29) a label leaves its wedge, and the circle makes
room for it. The text stays exactly as above. What changes is where the label goes, how
labels that would overlap are handled, what joins a label to its wedge, its alignment and
its text color:

- **Radius.** Before the wedges are drawn, every label is measured. `OuterRadius` becomes
  `Min(PlotBounds.Width / 2 - RoomX, PlotBounds.Height / 2 - RoomY)`, where `RoomX` is
  `Distance + WidestText + 2 * Padding` and `RoomY` is `Distance + TallestText / 2 +
  Padding`, with `Distance` 30 px and `Padding` the 3 px of the label box (4.12), both at
  the reference scale. It never drops
  below half of `Min(PlotBounds.Width, PlotBounds.Height) / 2`; labels too wide for that
  are clamped into the chart like any other label. With `SegmentLabels = None` there is
  nothing to make room for, and the radius is the full one.
- **Sides.** A label belongs to the right half when `Cos(MidAngle) >= 0` (12 and 6
  o'clock included) and to the left half otherwise. Each half is one column of labels.
- **Spreading.** Each label wants to sit at its natural point, `Distance` beyond the outer
  edge along the wedge's mid-angle, on what is here called the label circle, of radius
  `OuterRadius + Distance`. Where labels in a column would
  overlap, they are pushed apart instead of dropped, as ECharts' `avoidLabelOverlap` and
  Highcharts do: walking down from `PlotBounds.Top`, every box that overlaps the one above
  moves down until it clears, then walking up from `PlotBounds.Bottom`, every box that
  overlaps the one below moves up until it clears. Only when the boxes of a column
  together are taller than `PlotBounds` are labels left out, smallest segment first, equal
  values in category order, so the larger segments keep their labels as they do inside the
  circle (`TOutsideLabelColumn`, over the same `TLabelColumn` that value labels use for
  `ValueLabelOverlap = Move`, 4.12).
- **Label.** At the height the column gave it, on the label circle, or at the distance
  of its natural point from the vertical center line when it was moved above or below
  that circle. Where its box would touch the circle at that point, it moves further out
  until the box is `Padding` clear of it. The label is anchored `Padding` beyond the end
  of the connector, vertically centred on it, left-aligned on the right half and
  right-aligned on the left half, so the box starts where the connector ends. It is drawn
  through the label placer like every other label, and if the placer drops it, its
  connector is left out too.
- **Connector.** A polyline, 1.5 px wide at the reference scale, built like Highcharts'
  `crookedLine` connector. It starts on the outer edge at
  the wedge's mid-angle and ends at the label. Where the wedge's radial line reaches the
  label's height beyond the outer edge and at least half a pixel short of the label, the
  connector bends there and runs level to the label; otherwise it is one straight line.
  A label at its natural point is therefore joined by one straight radial line, and a
  label moved too far for a bend by one straight slanted line. A wedge whose mid-angle is
  level (its sine below 0.001) never bends. The connector is in `CategoryColor(i)` unless
  that color's `ContrastRatio` against `BackgroundColor` is below 1.5, where a thin line
  all but disappears, as the default palette's light grey does on white; such a connector
  is drawn in `TextColor`.
- **Text color.** The box sits on the chart background rather than on a wedge, so the
  text is `ReadableTextColor(TextColor, Blend(LabelBackgroundColor, BackgroundColor),
  MinimumTextContrast)`.

The hit targets keep their anchor on the wedge, at the point the inside label would use,
so the tooltip highlight stays on the segment.

**Legend.** One item per category (`BuildCategoryLegendItems`, 4.8):
`Categories[i]`/`CategoryColor(i)` (4.7), since wedge color comes from the category
index, not a series index (there is exactly one series).

**Hit targets.** Circular sectors do not fit the existing `Bounds`-rectangle or `Center`+
`Radius`-circle shapes, so `TChartHitTarget` (4.11) carries sector fields:

```pascal
TChartHitTarget = record
  Bounds: TRectF;
  Center: TPointF;
  Radius: Single;
  Info: TChartHitInfo;
  IsSector: Boolean;      // when True, hit-testing uses the four fields below
  InnerRadius: Single;
  OuterRadius: Single;
  StartAngle: Single;     // degrees, same clockwise convention as above
  SweepAngle: Single;     // degrees
end;
```

These fields default to `False`/`0` via the `Default(TChartHitTarget)` pattern
used everywhere a target is built, so a plain `Bounds`/`Center`/`Radius`
target never carries stray sector data. One sector target per wedge: `Center`, `InnerRadius := 0`,
`OuterRadius`, `StartAngle`, `SweepAngle` as computed above; `Info.SeriesName := ''`,
`Info.CategoryLabel := Categories[i]`, `Info.Value := Values[i]`, `Info.Percentage :=
(Values[i] / Total) * 100` with `Info.HasPercentage := True` (4.33), `Info.Color :=
CategoryColor(i)`, and `Info.AnchorX`/`AnchorY` set to the same mid-angle,
`(InnerRadius + OuterRadius) / 2`-from-center point used for the segment label, so
`TChartTooltip.Draw`'s existing highlight-circle code (4.11) needs no change. The hit map
also hands the wedge to `Info.Sector`, with `Info.Shape = Wedge`, for the hover border of
4.35.

`TChartTooltip`'s private `TargetContainsPoint` (4.11) has a sector branch, checked
before the circular/rectangular ones: when `Target.IsSector`, compute `Distance
:= Point.Distance(Target.Center)`; the point is inside when `Distance` is between
`InnerRadius` and `OuterRadius` inclusive, and the point's own angle from `Center`
(`RadToDeg(ArcTan2(...))`, normalized to `[0, 360)`, same convention as above) falls
within `[StartAngle, StartAngle + SweepAngle)`, also normalized to handle the 0/360
wraparound. `Distance` is still reported as `Point.Distance(Target.Center)`, the same
convention the existing rectangular branch already uses (distance to the target's center,
not to its nearest edge), so `FindTarget`'s closest-wins tie-break is unaffected.

### 4.24 Donut chart

`TChartKind` includes `Donut` (4.1). `TChartStyle` carries `DonutInnerRadiusFactor: Single`,
default 0.6 (4.3). `TChartPlot` carries `DonutCenterText: string`, default `''` (4.7),
meaningful only when `Kind = Donut`.

Identical to `Pie` (4.23) in every respect (validation, layout branch, wedge angles,
legend, hit-testing) except:

- `InnerRadius := OuterRadius * DonutInnerRadiusFactor`, both in the wedge's `FillPolygon`
  geometry and in its `TChartHitTarget`. The wedge polygon becomes an annular sector: the
  point list is the forward outer arc followed by the reverse inner arc
  (`ArcPoints(OuterRadius, StartAngle, SweepAngle, SegmentCount) + ReverseArcPoints
  (InnerRadius, StartAngle, SweepAngle, SegmentCount)`), with no `Center` point, since the
  hole means the wedge never reaches the center.
- Segment labels (4.23) sit at `(InnerRadius + OuterRadius) / 2` from center instead of
  `0.65 * OuterRadius`, so they stay centered within the visible ring rather than falling
  inside the hole.
- When `DonutCenterText <> ''`, it is drawn centered (horizontally and vertically) in the
  hole, in `TitleFontSize`/`TitleColor`, not bold (unlike the chart `Title`, so it reads as
  a secondary annotation inside the ring rather than competing with the chart's own title),
  after the wedges and their labels and before `DrawAnnotations`; the caller is responsible
  for formatting it (e.g. `'Total: 1,234'`), the same plain-string convention
  `Source`/`Title`/`Subtitle` already use elsewhere in this library.

### 4.25 Chart view and painters

Showing a plot on screen, with a cached render, hover tracking and a tooltip, is split into a
framework-neutral view in the core and one painter per framework. `TChart4D` is built on
them, and an application can use a painter directly to paint a plot on a canvas it already
owns (a `TPaintBox`, a custom control) without a `TChart4D`.

`Chart4D.View.pas`:

```pascal
type
  TChartView = class
  public
    constructor Create(const Plot: TChartPlot);   // not owned; assigns Plot.OnChanged
    destructor Destroy; override;
    function NeedsRender(const Width, Height: Single): Boolean;
    procedure Render(const Canvas: IChartCanvas; const Width, Height: Single);
    procedure RenderSnapshot(const Canvas: IChartCanvas; const Width, Height: Single);
    procedure DrawOverlay(const Canvas: IChartCanvas; const Width, Height: Single);
    procedure Invalidate;
    procedure MouseMove(const X, Y: Single);
    procedure MouseLeave;
    property Plot: TChartPlot read ...;
    property ShowTooltips: Boolean read ... write ...;     // default True
    property TooltipFormat: string read ... write ...;     // default ''; see 4.33
    property HasOverlay: Boolean read ...;
    property OnDataPointHover: TChartHoverEvent read ... write ...;
    property OnRepaintRequest: TNotifyEvent read ... write ...;
    property OnAfterRender: TChartRenderEvent read ... write ...;   // see 4.31
    property OnTooltipText: TChartTooltipTextEvent read ... write ...;   // see 4.33
  end;
```

- The view references its plot without owning it; the plot must outlive the view. The
  constructor assigns `Plot.OnChanged`; the destructor clears it again only while it still
  points at this view, so a handler assigned later survives.
- A render stays valid until the plot changes, `Invalidate` is called, or `Render` is asked
  for a different `Width`/`Height` than the last render. `NeedsRender` answers exactly that,
  so a painter can skip preparing its surface. `Render` draws through
  `TChartRenderer.Render` (4.8), stores the hit map in the view's `TChartHoverState`
  (4.11) and fires `OnAfterRender` (4.31) only when `NeedsRender` is true, and draws
  nothing otherwise. `RenderSnapshot` draws and fires `OnAfterRender` whatever the state of
  the last render, and leaves that render and the hit map alone, for an export at any size.
- `DrawOverlay` draws `TChartTooltip.Draw` (4.11) with `Plot.Style`, the hovered point and
  the tooltip text of 4.33 when `HasOverlay` is true (`ShowTooltips` and a hovered point), and
  nothing otherwise. It is meant for the screen canvas after the cached render has been
  copied there, so the tooltip never ends up in the cache.
- `MouseMove` and `MouseLeave` pass the pointer on to the hover state. When that reports a
  change, the view fires `OnDataPointHover` (with the view as `Sender`) and then
  `OnRepaintRequest`. A plot change marks the render stale and fires `OnRepaintRequest`
  only. `Invalidate` fires nothing, for a caller that repaints anyway.
- The view holds no pixels. The RTL has no bitmap class and `IChartCanvas` has no bitmap
  drawing, so the back buffer and the copy to screen stay in the painters.

`TChartPainter` (declared in `Chart4D.VCL.pas`, 4.9, and in `Chart4D.FMX.pas`, 4.10, with the
same shape) owns a `TChartView` on a caller-supplied plot and the framework's back buffer.
`Paint(TargetCanvas, Bounds)` lays the chart out for the size of `Bounds` (`TRect` in the
VCL, `TRectF` in FMX) and runs four steps in order: resize the back buffer (which
invalidates the view when the size actually changed), render into it through the view when
`View.NeedsRender` is true, copy it to `TargetCanvas` at `Bounds`, and let the view draw its
overlay on `TargetCanvas`, translated to `Bounds.TopLeft` and clipped to `Bounds`. The clip
matters because a tooltip pushed against the chart edge strokes its border across that
edge. `Paint(TargetCanvas, Width, Height)` is `Paint` with bounds `(0, 0, Width, Height)`,
which is what `TChart4D` calls. Both raise `EChart4DException` (`SPaintBoundsNegativeSize`)
for a negative width or height. `RenderToBackBuffer` renders into the back buffer
unconditionally.

`Paint` remembers `Bounds`, so `MouseMove(X, Y)` takes coordinates on the canvas last painted
on. Inside those bounds it passes the position, relative to `Bounds.TopLeft`, on to the view;
outside them (including before the first `Paint`) it calls `View.MouseLeave` instead,
because a hit target with a radius could otherwise be hit from just outside the chart.
`MouseLeave` passes the call on to the view. The caller
maps `View.OnRepaintRequest` to its framework's repaint and frees the painter before the
plot.

### 4.26 Design-time preview and palette registration

```pascal
type
  TChartPreview = class
  public
    class procedure FillFrom(const Settings, Preview: TChartPlot); static;
  end;
```

A chart control dropped on a form has no series yet, so it would paint nothing and leave
the developer looking at an empty rectangle. `TChartPreview.FillFrom` clears `Preview`,
copies every single-value setting from `Settings` (kind, the three texts, style, both axes,
orientation, stack mode, legend position and direction, value labels, segment labels,
donut centre text)
and fills it with sample data for the kind that was copied: an X value per Y value for
`Scatter`, both ends of every span for `Dumbbell`, `Range` and `Arrow`, and categories with
one series, or two for `GroupedBar` and `StackedBar`, for every other kind.

Both controls keep a second plot and painter for this, created on first use. `Paint` uses
them when `csDesigning` is in `ComponentState` and the developer's own plot has no series,
refilling the preview on every paint so it follows what the Object Inspector changes. The
developer's own plot is never touched.

`VclCheck` covers both halves of this on the real control: an empty chart renders
differently at design time than at run time, and every published property survives being
written to a stream and read back. That round trip is what catches a `default` clause that
does not match the value `TChartPlot` starts out with, which would silently drop the
property from the DFM.

`Chart4D.VCL.Register.pas` and `Chart4D.FMX.Register.pas` each hold one `Register`
procedure that calls `RegisterComponents('Chart4D', [TChart4D])` and registers a selection
editor, `TChart4DSelectionEditor`, whose `RequiresUnits` adds `Chart4D.Types` and
`Chart4D.Canvas.Interfaces` to the uses clause of a form that holds a `TChart4D`. The form
designer adds only the units that declare the control and its ancestors, while
`OnDataPointHover`, `OnAfterRender` and `OnTooltipText` take `TChartHitInfo`,
`IChartCanvas`, `TChartRenderLayout` and `TChartTooltipTextEvent` from those two units, so without the editor a handler created from
the Object Inspector would not compile. Each package declares its own editor: both design
packages load into the IDE together, and a unit can be contained in only one of them. They
are compiled into
the design-only packages `Chart4D_VCL_D` and `Chart4D_FMX_D`, which require `designide`
plus their runtime package and link `packages\Chart4D.Icons.dcr` for the palette bitmaps.
The IDE can run as a 64-bit process, and a 64-bit IDE loads Win64x design-time packages,
so under `RAD Studio 13.0` every package targets Win64x next to its existing platforms.
The design packages write their Win64x BPL to `$(BDSCOMMONDIR)\Bpl\$(Platform)`, because
the file name is the same on both. Under `RAD Studio 12.0` they target Win32 only: that
release has no Win64x platform.

### 4.27 Decimal control

No dedicated type. `Chart4D.Consts` declares `AutomaticDecimals = -1` (4.2) and
`TAxisOptions` carries `Decimals: Integer`, default `AutomaticDecimals` (4.5).
`TAxisScale` has a `FormatValue` overload taking a `Decimals` count after
`UseThousandSeparator`, and a second one taking it after `LocaleName`, so a caller can fix
the decimals with or without locale formatting (4.14). The two are independent per axis.

`Decimals` selects the `FormatFloat` pattern `FormatValue` builds, and nothing else about
it changes:

- `AutomaticDecimals` (any negative count): `0.##########` or `#,##0.##########`, the
  historical pattern. Up to ten decimals, trailing zeros removed (`5.0 → '5'`).
- `0`: `0` or `#,##0`. The value is rounded to a whole number and no decimal separator is
  drawn (`1234.56 → '1235'`).
- `n > 0`: `0.` followed by `n` zeros. Exactly `n` decimals, padded where the value has
  fewer (`5.0` at 2 → `'5.00'`), rounded where it has more. Counts above 15 are treated as
  15, since a `Double` carries no more significant digits than that and the rest would be
  noise.

`XAxis.Decimals` and `YAxis.Decimals` reach every number the library formats from a value:

- Axis break labels, through `BuildLabels` (4.5), per axis.
- Value labels, through `YAxis.Decimals` (4.12).
- Tooltip values, through the `Decimals` parameter of `TChartTooltip.Draw`, which
  `TChartView.DrawOverlay` fills from `Plot.YAxis.Decimals` (4.11), alongside that axis'
  `LocaleName` and `UseThousandSeparator`, so the tooltip and the value axis format a
  value identically.
- The continuous-X point label in a tooltip's category line, through `XAxis.Decimals`,
  alongside that axis' `LocaleName` and `UseThousandSeparator`.

Percentages are the one exception, since a percentage carries its own precision rather
than the value's. `TAxisScale.FormatPercentage(Proportion, Options)` multiplies
`Proportion` by 100, formats it with `Options` exactly as above except that
`AutomaticDecimals` means 0 decimals there, and appends `'%'`. It is what the
`StackMode.Proportions` value axis (4.8) and the `Pie`/`Donut` segment labels (4.23, 4.24)
use, so both show whole percents until asked for decimals: the axis through
`YAxis.Decimals`, the segment labels through `TChartPlot.SegmentLabelDecimals` (4.29),
since a pie has no value axis to set them on. A whole percent is rounded like any other
`FormatFloat` output, half away from zero, so a share of exactly 12.5% reads `'13%'`.

Manual `BreakLabels` still win over all of it, and a date axis ignores `Decimals` entirely
(4.16), exactly as it ignores `UseThousandSeparator`.

### 4.28 Staggered category axis labels

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TCategoryLabelLayout = (SingleRow, Staggered);
{$SCOPEDENUMS OFF}
```

`TAxisOptions` carries `CategoryLabelLayout: TCategoryLabelLayout` (default `SingleRow`),
declared in 4.5 and read from `XAxis`. It applies only to a discrete category axis along
the bottom of a `Vertical` chart. Everything else ignores it:

- A continuous or date X axis (4.16) spaces its breaks to fit by construction
  (`NiceBreaks`/`DateBreaks`).
- `Pie`/`Donut` (4.23) have no category axis at all.
- A `Horizontal` chart stacks its category labels one per bar down the left edge, where a
  label only collides with its neighbours once the bars are thinner than a line of text. A
  second row there would be a second column, costing the plot a whole label width for a
  zig-zag that reads worse than the single column it replaces; a chart with that many
  categories is better served by more height. So a horizontal chart keeps the single-row
  rule, and draws exactly what `SingleRow` draws.

`SingleRow` is the thinning rule of 4.8 unchanged: one row, and a label that does not fit
beside the last one kept is dropped. `Staggered` gives the axis
`StaggeredCategoryLabelRowCount` = 2 rows, and offers each label the rows in order, so a
label crowded out of the first row moves to the second instead of disappearing.

Worked example, the ten countries the demo catalogue charts
(`Examples\Common\Chart4DDemo.Catalog.pas`) on a 640 px axis. The band there is 55.7 px
while the narrowest pair of neighbours needs 64.4 px, its half widths plus the 5 px gap, so
*every* adjacent pair collides and `SingleRow` can only keep every other name, dropping
`Belgium`, `Germany`, `Poland`, `Romania` and `Sweden`. Two bands apart the widest pair
needs 96.8 px against 111.4 available, so the ones it dropped all fit a second row and
`Staggered` keeps all ten.

The left end of that axis, drawn to scale at one character per 11 px. `SingleRow`,
with nothing where the dropped names were:

```
Netherlands  France     Italy
```

and `Staggered`, which saves them on the row below, each still centred on its own band:

```
Netherlands  France     Italy
       Belgium    Germany
```

`Belgium` overlaps both of its neighbours on one row, which is why it is dropped there and
why it is the second row that has to take it.

A label that fits neither row is still dropped, so `Staggered` never draws two labels on
top of each other; it only raises how many fit. The walk is the one in 4.8, over rows
rather than over a single row, so with one row it selects exactly the indices it always
did and `SingleRow` output is untouched.

Rows are numbered from the plot area outward, stacking downward below the plot, and step
by `TChartRenderJob.CategoryLabelRowPitch`: a line of `AxisTextStyle` text plus
`StaggeredCategoryLabelGapAtReferenceScale` = 2 px at the reference scale.

The room for the extra row comes out of the plot area: `ComputeBottomAxisLabelHeight` adds
one `CategoryLabelRowPitch`. It is reserved whenever `Staggered` applies,
whether or not any label actually reaches the second row, so the plot area does not
grow and shrink by a line of text as the data or the window size changes; a caller who
wants the line back leaves the axis at `SingleRow`.

### 4.29 Segment label options

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TSegmentLabelMode = (CategoryAndPercentage, Percentage, Category, None);
  TSegmentLabelPosition = (Inside, Outside);
{$SCOPEDENUMS OFF}
```

`TChartPlot` carries `SegmentLabels: TSegmentLabelMode`, default `CategoryAndPercentage`
(4.7), which picks what each `Pie`/`Donut` segment label (4.23) shows:

- `CategoryAndPercentage`: `'Fossil (70%)'`, the only form before this setting existed.
- `Percentage`: `'70%'`, for a chart whose legend already names the categories, where the
  name in every label only repeats it.
- `Category`: `'Fossil'`.
- `None`: no segment labels at all. The wedges still get their hit targets, anchored where
  the label would have been, so hover and tooltips work as before.

The default is listed first so that a zeroed field already means it.

`TChartPlot` also carries `SegmentLabelDecimals: Integer`, default `AutomaticDecimals`, the
number of decimals of the percentage in every mode that shows one, with the meaning of 4.27
(`AutomaticDecimals` is a whole percent). The percentage takes `YAxis.LocaleName` and
`YAxis.UseThousandSeparator`, as the tooltip does, but never `YAxis.Decimals`: a pie has no
value axis on screen, so its decimals would be set somewhere the reader cannot see.
The `{Percentage}` of a tooltip uses the same decimals (4.33), so a tooltip and the label on
the wedge under it show the same share.

`TChartPlot` also carries `SegmentLabelPosition: TSegmentLabelPosition`, default `Inside`,
where the labels go: `Inside` on their own wedges, or
`Outside`, beside the circle, each joined to its wedge by a connector, with the circle
shrunk to make room (4.23). The default is listed first so that a zeroed field already
means it.

Whatever the mode, a label is placed and dropped by the rule of 4.23: after every wedge,
largest segment first, skipping one that collides with a label already drawn, so a shorter
label only lets more of them fit. Outside the circle colliding labels are spread apart
first, and only a full column drops the smallest segments' labels (4.23).
Other chart kinds ignore the setting.

**Label background.** `TChartStyle` carries `LabelBackgroundColor: TAlphaColor`, default
`ChartLabelBackground` (opaque white), the box behind a label. It is a style property of
its own rather than `BackgroundColor`, so repainting the chart background never makes
labels transparent by accident. `TChartLabelPlacer` fills each label box with it; when its
alpha is 0, such as `TAlphaColors.Null`, no box is drawn, but the box still counts for the
overlap rule, so labels go on avoiding each other with nothing drawn between them. An
alpha between 0 and 255 lets the ink behind show through.

Decision: **value labels (4.12), `TextLabel` annotations (4.1) and segment labels all
follow `LabelBackgroundColor`; the tooltip does not.** The first three are one convention,
with one implementation in `TChartLabelPlacer`, and giving one of them a background of its
own would split that rule in two. The tooltip is a different kind of thing: an overlay with
a border, drawn over whatever ink is under the pointer, so it has no single color behind it
to contrast with, and a transparent tooltip would be unreadable. It keeps
`ChartLabelBackground` (4.11).

**Text color.** A segment label sits on its own wedge, so what is behind its text is known:
`TChartColors.Blend(LabelBackgroundColor, CategoryColor(i))`. Its text color is
`TChartColors.ReadableTextColor(TextColor, Behind, MinimumTextContrast)`: the style's
`TextColor` as long as its WCAG contrast ratio against `Behind` reaches
`MinimumTextContrast`, and below that whichever of `TextColor` and white reads better. With
the default opaque white box, `Behind` is white, so every label keeps `TextColor` exactly
as before; with no box, the text contrasts with the wedge itself. A label clamped partly off
its wedge is still judged against its own wedge. Value labels and annotations keep
`TextColor` (or, for value labels, the series color that `ValueLabelColor = Series` asks
for, darkened to `ValueLabelMinimumContrast` against the label box as 4.12 describes) whatever the background, since 4.12 already places value labels off the ink and an
annotation has its own color.

**Minimum text contrast.** `TChartStyle` carries `MinimumTextContrast: Double`, default
4.5, the WCAG AA minimum for normal text. It lets a chart keep one text color, or switch
only where that color would really be unreadable, rather than wherever white happens to
read better. On the palette with the default dark text (luminance about 0.016) and no box:

- 1 never switches, one text color throughout. A zeroed record's 0 does the same, so a
  `TChartStyle` built without `Default` never switches; that is acceptable, but it is why a
  style should start from `TChartStyle.Default` or `Plot.Style`.
- 3, the WCAG minimum for large text, keeps the dark text on blue and green (about 3.5 to 1
  there, against about 4.5 for white) and turns only dark red and darker wedges white.
- 4.5, the default, turns blue, green and dark red white and keeps orange dark.

The default changes nothing for the default text color. Keeping `TextColor` at the minimum
can only differ from taking the more legible of the two where `TextColor` reaches the
minimum while white reads better still, and that needs one of two things. Either both
`TextColor` and white reach the minimum `T` on a background lighter than the text, which is
possible only when the text's luminance is below `1.05 / T² - 0.05`; or `TextColor` reaches
`T` on a background darker than itself, where white always reads better, which is possible
only when its luminance is at least `0.05 * T - 0.05`. At 4.5 that makes the default exactly
the "more legible" rule for any `TextColor` of luminance from about 0.0019 up to, but not
including, 0.175: the greys from `#070707` to `#747474`, which includes the default
`#222222`. Outside that band the default can keep the text color on a narrow band of
backgrounds where white would have read slightly better: pure black text on greys around
`#757575`, where black and white both reach about 4.6 to 1, and a light text color such as
`#767676` on black. `MaximumContrastRatio` restores the plain "more legible" rule for any
text color.

### 4.30 Palette

`TChartStyle` carries `Palette: TArray<TAlphaColor>` (4.3), default empty. Palette color
`Index` is `Palette[Index mod Length(Palette)]` when `Palette` is non-empty and
`DefaultPalette[Index mod Length(DefaultPalette)]` when it is empty, so a chart keeps the
six editorial colors until a caller supplies more. `TChartPlot.SeriesColor` uses it for a
series without its own `Color`, and `TChartPlot.CategoryColor` for every category (4.7);
`HighlightedSeriesIndex` still mutes every other series to `ChartLightGrey` (4.13).
`DefaultPalette` itself is unchanged: picking more or different colors is the caller's
choice, and the six stay the editorial default.

Everything that takes its color from those two functions follows the palette with them:
bars, lines, points and wedges, the legend swatches, the color a hover target reports
(4.11), and the wedge color a segment label's text contrast is judged against (4.29).

A caller sets it through the property copy, like every style field:

```pascal
var Style := Plot.Style;
Style.Palette := [ChartBlue, ChartOrange, ChartDarkRed, ChartGreen, ...];
Plot.Style := Style;
```

The plot keeps its own copy of the array: `TChartPlot.Style` stores a copy of `Palette` when
it is written and returns a copy when it is read. A dynamic array in a record is shared by
reference, so without those copies a write to an element of any copy of the style, or to
the array a caller passed in, would recolor the chart in place without `OnChanged`, and so
without the chart repainting. Assigning the style back is the only way to change the
colors.

Empty is also what a zeroed `TChartStyle` holds, so a style built without `Default` still
gets `DefaultPalette`.

### 4.31 Drawing on top of a render

An application can draw its own additions on a chart, in the chart's own pixels, without
changing Chart4D. Other chart libraries offer the same through a hook after drawing plus the
positions of what was drawn: TeeChart's `OnAfterDraw` with `CalcXPos`, Highcharts' `render`
event with its renderer, Chart.js' `afterDraw` plugin hook with `chartArea` and the element
positions.

In `Chart4D.Types.pas`:

```pascal
type
  IChartCoordinates = interface
    function XToPixel(const X: Double): Single;
    function YToPixel(const Y: Double): Single;
    function PointAt(const X, Y: Double): TPointF;
  end;

  TChartRenderLayout = record
    Width: Single;                          // the size the chart was rendered at
    Height: Single;
    PlotBounds: TRectF;                     // where the series are drawn, inside the axes
    DataPoints: TArray<TChartHitTarget>;    // one per data point, the same as the hit map
    Coordinates: IChartCoordinates;         // any data coordinate to a pixel
  end;
```

In `Chart4D.Renderer.pas`, a third `Render` overload returns it; the hit-map overload
delegates to it and returns `Layout.DataPoints`:

```pascal
class procedure Render(const Plot: TChartPlot; const Canvas: IChartCanvas;
                       const Width, Height: Single;
                       out Layout: TChartRenderLayout); overload;
```

In `Chart4D.View.pas`:

```pascal
type
  TChartRenderEvent = procedure(Sender: TObject; const Canvas: IChartCanvas;
                                const Layout: TChartRenderLayout) of object;
```

- `TChartView.OnAfterRender` fires after every render that draws: from `Render` once the
  hit map is stored and the render marked valid, and from `RenderSnapshot`. It gets the
  canvas the chart was drawn on, so what the handler draws lands on top of the chart in
  the same image. On screen that image is the painter's back buffer, so the additions are
  drawn once per render, not on every repaint, and the hover tooltip still goes over them.
- `TChart4D` (VCL and FMX) publishes `OnAfterRender` and fires it with the control as
  `Sender`. `SaveToPng` renders through `View.RenderSnapshot`, so an export holds the
  additions too.
- A plot with no series fires the event as well, with an empty `PlotBounds` and no data
  points, so a handler can draw a message of its own on the empty chart.
- The handler must not change the plot. A change marks the render stale and requests a
  repaint, which renders again and fires the handler again, without end. TeeChart and
  Highcharts warn about the same loop.

**Coordinates.** `Coordinates` maps any data coordinate to a pixel exactly as the render
did, the way TeeChart's `CalcXPosValue`/`CalcYPosValue`, Chart.js' `getPixelForValue` and
Highcharts' `toPixels` do. Its X and Y are those of annotations (4.1): X is the 0-based
category index on a category axis or the X value on a continuous one, Y the value on the
value axis, through the logarithm on a logarithmic axis; on a `Pie` or `Donut`, X is the
category index and Y a fraction of the plot height (4.23). `XToPixel` returns the pixel
along the X axis, which runs down the screen on a horizontal chart, `YToPixel` the pixel
along the value axis, and `PointAt` the screen point. A plot with no series lays nothing
out; its coordinates are not nil, but every call raises `EChart4DException`
(`SCoordinatesNotLaidOut`).

There is one rule for both: the renderer's `TChartGeometry` keeps the orientation, the
value-axis mapping with its logarithm, and the continuous X mapping or category bands in a
`TChartCoordinateMapping` record and draws through it, and `Coordinates` is a copy of that
record behind the interface, so a coordinate an application maps lands on the pixel the
chart drew it at.

### 4.32 Legend label options

A legend entry can show the value and the share it stands for, not only its name. TeeChart
offers the same through `Legend.TextStyle` (`ltsLeftValue`, `ltsLeftPercent`,
`ltsXAndPercent` and so on), with the values formatted by the series and the percentages
by a separate format.

In `Chart4D.Types.pas`:

```pascal
{$SCOPEDENUMS ON}
type
  TLegendLabelMode = (Name, Value, Percentage, NameAndValue, ValueAndName, NameAndPercentage,
                      PercentageAndName, NameValueAndPercentage);
{$SCOPEDENUMS OFF}
```

`TChartPlot` carries `LegendLabels: TLegendLabelMode`, default `Name`, which picks the text
of every legend item (4.8). For an entry named `'Wind'` with a value of 30 out of 100:

- `Name`: `'Wind'`.
- `Value`: `'30'`.
- `Percentage`: `'30%'`.
- `NameAndValue`: `'Wind (30)'`.
- `ValueAndName`: `'30 Wind'`.
- `NameAndPercentage`: `'Wind (30%)'`, the form of a pie's segment labels (4.29).
- `PercentageAndName`: `'30% Wind'`.
- `NameValueAndPercentage`: `'Wind (30, 30%)'`.

The default is listed first so that a zeroed field already means it.

The value of a `Pie` or `Donut` entry is the value of its category in the single series. The
value of a series entry is the sum of the series' values, so a stacked bar with one category
gives every segment of the bar its own value, and a chart with more categories gives each
series its total. The share is that value divided by the total of all entries of the
chart: all categories of a pie, all series otherwise, including a series without a name and
so without an entry. Negative values count with their sign. A chart whose total is zero
shows a share of 0% for every entry rather than dividing by zero.

The value is formatted by `TAxisScale.FormatAxisValue` with `YAxis`, as the tooltip does:
its locale, thousand separator and decimals. `TChartPlot` also carries
`LegendLabelDecimals: Integer`, default `AutomaticDecimals`, the number of decimals of the
share, with the meaning of 4.27 (`AutomaticDecimals` is a whole percent). The share takes
`YAxis.LocaleName` and `YAxis.UseThousandSeparator`, like the segment labels, but not
`YAxis.Decimals`.

`TChart4D` (VCL and FMX) publishes both as `LegendLabels` and `LegendLabelDecimals`, and the
design-time preview (4.26) copies them.

### 4.33 Tooltip text

The tooltip text can be set with a format string or replaced in code. Highcharts offers the
same pair: `tooltip.pointFormat` with placeholders such as `{series.name}` and
`{point.percentage}`, and a `formatter` callback that returns the text.

`TChartView` carries `TooltipFormat: string`, default `''`, and `TChart4D` (VCL and FMX)
publishes it as `TooltipFormat`, reading and writing `View.TooltipFormat`. An empty format
keeps the default text of 4.11 exactly, including the single line for a blank category. A
non-empty format is the tooltip text with four placeholders filled in:

- `{Series}`: `Info.SeriesName`.
- `{Category}`: `Info.CategoryLabel`.
- `{Value}`: `Info.Value`, formatted by `TAxisScale.FormatAxisValue` with `Plot.YAxis`, as the
  default text and the value axis do.
- `{Percentage}`: `Info.Percentage`, formatted by `TAxisScale.FormatPercentageNumber` with
  `Plot.YAxis` and `SegmentLabelDecimals` (4.29): the number only, so the format writes its
  own `%`. Empty for a point without a share.

The two characters `\n` start a new line, since the Object Inspector cannot hold a line
break. Placeholders match in any letter case, as Delphi identifiers do. Anything else stays
as typed, an unknown placeholder such as `{Country}` included, so a typing error shows up in
the tooltip. An empty value leaves its placeholder empty and the rest of the line as it is.
`TChartTooltip.BuildText(Info, TooltipFormat, ValueOptions, PercentageDecimals)` makes the
text, its lines separated by `sLineBreak`.

`TChartHitInfo.HasPercentage` and `Percentage` (4.11) carry the share. The renderer sets them
where a point is a share of a total: a `Pie` or `Donut` wedge, of the total of the series
(4.23), and a `StackedBar` segment, of the sum of its category's values over all series, in
either `StackMode`. A zero total has no shares. Every other kind leaves `HasPercentage`
`False`.

In `Chart4D.Types.pas`:

```pascal
type
  TChartTooltipTextEvent = procedure(Sender: TObject; const Info: TChartHitInfo;
                                     var Text: string) of object;
```

`TChartView.OnTooltipText` fires each time `DrawOverlay` draws the tooltip, with the hovered
point and the text from `TooltipFormat` or the default, and the view as `Sender`. What the
handler leaves in `Text` is drawn; lines are separated by `sLineBreak` or a line feed.
`TChart4D` publishes it as `OnTooltipText` and fires it with the control as `Sender`. An
empty `Text` keeps the highlight circle on the point and draws no box, so a handler can turn
the tooltip off for some points and still show which one is hovered.

The second `TChartTooltip.Draw` overload (4.11) draws a given text, one line per line of the
text, and only the highlight when the text is empty.

### 4.34 Axis range offsets and ticks at the ends

By default an axis ends where its automatic range ends, and the breaks `NiceBreaks` places
inside it, so the last break can fall short of the last data point. Other chart libraries
offer the same two controls: Highcharts has `startOnTick`/`endOnTick` on an axis, and
TeeChart moves the axis ends by `MinimumOffset`/`MaximumOffset` (in pixels there).

`TAxisOptions` (4.5) carries four fields for this, each a no-op at its default:

- `MinOffset: Double` and `MaxOffset: Double`, default 0: an amount in data units added to
  the automatic minimum and maximum. A negative offset lowers the end, so an automatic
  range of 0..100 with `MinOffset = -10` and `MaxOffset = 10` becomes -10..110.
- `StartOnTick: Boolean` and `EndOnTick: Boolean`, default `False`: move the automatic
  minimum down, and the automatic maximum up, to the nearest automatic break, so the first
  and last break lie at or beyond the first and last data point.

The automatic range is the end result of 4.8: the zero baseline of `Bar`, `GroupedBar`,
`StackedBar`, `Histogram` and `Area` and the 4% headroom are already in it, so the offsets
move the baseline and come on top of the headroom. The order is: automatic range, offsets
(`TValueRange.WithOffsets`), manual `MinValue`/`MaxValue` (`WithOverrides`, which still
raises on a reversed range, including one the offsets reversed), the opening up of a
degenerate range (`ExpandedIfDegenerate`, so offsets that open a collapsed range replace
the plus and minus one), and then the ticks. An end set with `MinValue` or `MaxValue` ignores
both its offset and its tick option.

The ticks come from `TAxisScale.NiceAxisRange(Range, Options, TargetCount)`, with the
target count the value axis picks for its length (4.8): it picks the nice step for
`Range` exactly as `NiceBreaks` does, moves each end the options ask for out to the next
multiple of that step (`TValueRange.ExtendedToTicks`), and places the breaks at that same
step. Picking the step again from the widened range could choose a larger one (0..104 picks
20, 0..120 would pick 50), and leave the outer break short of the end it was moved to. With
both tick options off, `NiceAxisRange` gives `Range` and `NiceBreaks(Range.Min, Range.Max)`
unchanged.

The fields apply where `MinValue`/`MaxValue` apply: the value axis (`YAxis`) of every
chart kind with one, and a continuous X axis (`XAxis` of `Line`, `Area` and `Scatter`). A
discrete category axis has no range and ignores them. The ticks need automatic breaks, so
`StartOnTick`/`EndOnTick` do nothing with manual `Breaks`, on a date axis (4.16), whose
breaks follow the calendar, on the `StackMode.Proportions` axis, whose breaks are fixed, and
on a logarithmic axis, whose automatic range already starts and ends on a break (4.15). The
offsets do apply to those axes. On a logarithmic axis they are added to the snapped range,
and a range whose minimum ends up at 0 or below raises
`EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Min])`, whether or not the
breaks are manual.

The fields live on the axis options record only, like `MinValue` and `MaxValue`; the
controls reach them through `Plot.YAxis` and `Plot.XAxis`.

### 4.35 Borders

`TChartStyle` carries two borders that the render draws, each a color and a width in pixels
at the reference size, multiplied by `ScaleFactor` like `GridLineWidth`, and a third that
only the hover overlay draws (**Hover border** below):

- `ValueLabelBorderColor` (default `ChartTextDark`) and `ValueLabelBorderWidth` (default 0),
  around the box behind every value label (4.12) and every pie or donut segment label (4.29),
  the labels a chart puts on its own data. `TextLabel` annotations share the box but not the
  border: they are placed by the caller.
- `MarkBorderColor` (default `ChartMarkBorder`, opaque white, the separator other chart
  libraries draw between bars and wedges) and `MarkBorderWidth` (default 0), around every
  bar-shaped mark (`Bar`, `GroupedBar`, every `StackedBar` segment, `Histogram` bins and
  `Range` bars) and every `Pie` and `Donut` wedge.

A width of 0 draws nothing at all, so a style that leaves both widths alone renders exactly
what it rendered before the fields existed. The fields live on the style only, like
`TooltipFontSize`; the controls reach them through `Plot.Style`.

**Rectangles.** A label box and a bar take their border inside, as up to four filled strips
along the edges, so a border never changes the size of a bar or of the room a label takes,
and the overlap rule of 4.12 is unaffected. Strips rather than a stroke, because a stroke is
centred on its path on every back end. When the strips along two opposite edges would meet,
the whole rectangle is filled with the border color. A label box keeps its border when
`LabelBackgroundColor` is transparent.

**Stacked segments.** Along an edge where two segments of a column meet, neither segment
draws a strip. After the column, one strip of the full border width is drawn centred on
every such seam, between the strips along the sides of the column: the seam is one border
wide, not two, and half a border wide inside each segment. One strip rather than half a
border inside each segment, because two half strips meeting off the pixel grid each blend
with their own segment and turn a thin seam into a tint. Where a column has segments on both
sides of zero, the seam at zero is drawn the same way; the ends of the column take a full
strip inside.

**Wedges.** After every wedge is filled, each wedge's outline is stroked with
`DrawPolygon`, through the same points the wedge was filled with, so the stroke is centred
on the outline: adjacent wedges share the stroke along their common edge, and the rim of
the circle grows by half the border width. The strokes come after all the fills, so the
next wedge cannot cover the half of a stroke that lies over it. A single wedge that covers
the whole circle has no radial edge to stroke; only its outer circle is stroked, and on a
donut its inner circle as well.

**Shared outlines.** `Chart4D.Borders.pas` holds `TChartBorderEdges`, `TChartBorderPainter`
(`DrawInside` for a rectangle, `DrawSectorOutline` for a wedge) and `TChartSectorOutline`,
which turns a `TChartSector` (4.11) into the vertices a wedge is filled and stroked through.
The renderer draws the mark border with them and the hover overlay the hover border, so both
follow one outline. The unit is part of `Chart4D_R.dpk`/`.dproj`.

**Hover border.** `HoverBorderColor` (default `ChartTextDark`) and `HoverBorderWidth`
(default 0), scaled like the other widths, are drawn by `TChartTooltip.Draw` (4.11) on the
overlay, never into the render. With a width of 0 every hovered point gets the highlight
circle, exactly as before the fields existed. Above 0, a hovered point whose `Info.Shape` is
`Bar` (a `Bar`, `GroupedBar` or `Range` bar, a `StackedBar` segment, a `Histogram` bin) or
`Wedge` (a `Pie` or `Donut` wedge) gets a border along its own outline instead of the circle;
every other kind keeps the circle. The fill keeps its color. A bar takes the border inside
`Info.Bounds` as four strips, a stacked segment along all four of its own edges, so on a
seam it covers the segment's half of the shared strip and a full border more; a wedge takes
it as a stroke centred on the outline of `Info.Sector`, with the full-circle rule above. The
hover border lies over the mark border of that mark and covers it when it is at least as
wide. A bar whose `MarkBorderWidth` is wider first has that border painted in `Info.Color`,
so only the hover border shows; a wedge's wider mark border keeps showing on both sides of
the thinner hover stroke, since painting it away would paint over the neighbouring wedges.
The tooltip box is drawn after the border, on top of it. Moving to another point or leaving
the chart repaints the cached render, which brings the mark border back.

### 4.36 SVG export

A chart can be written as SVG: sharp at any size, with selectable text, for a Delphi web
application that puts charts in HTML. matplotlib and ECharts both offer the same next to their
raster output, from one drawing back end with an SVG implementation of their canvas; Chart4D
does it the same way, so every chart kind renders to SVG through the shared renderer.

`Chart4D.Svg.pas`:

```pascal
type
  TChartSvgExport = class
  public
    constructor Create(const Plot: TChartPlot);   // not owned; raises for nil
    function ToSvg(const Width: Integer = DefaultExportWidth;
                   const Height: Integer = DefaultExportHeight): string;
    procedure SaveToStream(const Stream: TStream;
                           const Width: Integer = DefaultExportWidth;
                           const Height: Integer = DefaultExportHeight);
    procedure SaveToFile(const FilePath: string;
                         const Width: Integer = DefaultExportWidth;
                         const Height: Integer = DefaultExportHeight);
    property Description: string read ... write ...;      // '' = generated
    property IdPrefix: string read ... write ...;         // '' = unique per export
    property ShowTooltips: Boolean read ... write ...;    // default True
    property TooltipFormat: string read ... write ...;    // see 4.33
    property OnTooltipText: TChartTooltipTextEvent read ... write ...;   // see 4.33
    property OnAfterRender: TChartRenderEvent read ... write ...;        // see 4.31
    property TextMeasurer: ISvgTextMeasurer read ... write ...;          // nil = built-in Arial
  end;
```

`Chart4D.Svg.TextMeasurer.Interfaces.pas` and `Chart4D.Svg.TextMetrics.pas`:

```pascal
type
  ISvgTextMeasurer = interface
    function Measure(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    function Ascent(const TextStyle: TChartTextStyle): Single;
    function MeasureInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
  end;

  TSvgGlyphTable = record
    Advances: TArray<Word>;
    InkTops, InkBottoms: TArray<SmallInt>;   // down from the top of the line
  end;

  TSvgFontMetrics = record
    FontName: string;
    UnitsPerEm, Ascent, Descent, FirstCharacter, LastCharacter: Integer;
    ExtraCharacters: TArray<Char>;
    Regular, Bold: TSvgGlyphTable;           // FirstCharacter..LastCharacter, then the extras
  end;

  TSvgTableTextMeasurer = class(TInterfacedObject, ISvgTextMeasurer)
  public
    constructor Create(const Metrics: TSvgFontMetrics);   // raises on a table that does not fit
  end;
```

Both `TChart4D` controls carry `SaveToSvg(FilePath, Width, Height)` next to `SaveToPng` (4.9,
4.10). It passes the control's `ShowTooltips` and `TooltipFormat` to a `TChartSvgExport` and
fires the control's `OnTooltipText` and `OnAfterRender` with the control as `Sender`.

**Units.** All RTL-only and part of `Chart4D_R`:

- `Chart4D.Svg.Canvas.pas`: `TSvgChartCanvas`, the `IChartCanvas`, `IChartTextInkMeasurer`
  and `IChartPartCanvas` that writes SVG elements; `Markup` returns them in one `<g>`.
- `Chart4D.Svg.Element.pas`: `TSvgElement`, the element tree the canvas builds and the rule by
  which a group takes over its children's shared attributes.
- `Chart4D.Svg.TextMeasurer.Interfaces.pas`: `ISvgTextMeasurer`.
- `Chart4D.Svg.TextMetrics.pas`: `TSvgFontMetrics` and `TSvgTableTextMeasurer`, text
  measuring from a font table.
- `Chart4D.Svg.FontMetrics.pas`: `TSvgArialFontMetrics`, the built-in table, generated (see
  below).
- `Chart4D.Svg.Markup.pas`: `TSvgMarkup`, number, colour and escaping rules.
- `Chart4D.Svg.Description.pas`: `TChartSvgDescription`, the accessible title and description.
- `Chart4D.Svg.pas`: `TChartSvgExport`, the document around them.

**Document.** `ToSvg` returns one `<svg>` element with `xmlns`, `xmlns:xlink`,
`version="1.1"`, `width` and `height` in pixels and a `viewBox` of `0 0 Width Height`, for an
HTML page; `SaveToStream` and `SaveToFile` write an XML declaration, that element and a line
feed, as UTF-8 without a byte order mark. Children in order: `<title>`, `<desc>` and the drawing
in one `<g class="chart4d-chart">` that sets the font family, `fill-rule="evenodd"` (the GDI+
fill mode) and `xml:space="preserve"`. Both a plot without series and a width or
height that is not positive raise `EChart4DException`.

**Drawing.** `FillRect` and `FillBackground` become `<rect>` (normalised, so never a negative
size), `FillCircle` `<circle>`, `FillPolygon` `<polygon>`, `DrawPolygon` an unfilled `<polygon>`
with `stroke-linejoin="bevel"`, `DrawPolyline` an unfilled `<polyline>` with
`stroke-miterlimit="10"` (the GDI+ default), `DrawLine` `<line>`, dashed as GDI+ dashes, 3 stroke
widths on and 1 off. A colour is `#rrggbb` with `fill-opacity` or `stroke-opacity` when its alpha
is below 255; a fully transparent colour writes no element. Numbers use the invariant
convention, a dot and at most two decimals with trailing zeros removed (opacity three), and
never `-0`. `DrawImage` embeds a PNG file as a `data:image/png;base64` URI in an `<image>`,
placed by `TChartImageFit`; a missing file or one that is not a PNG draws nothing, as an image
GDI+ cannot load draws nothing on the PNG path.

**Text.** `DrawText` writes a `<text>` element. The horizontal alignment becomes `text-anchor`
(`start`, `middle`, `end`), so centred and right-aligned text stays on its anchor in a browser
font of another width. The vertical position is the baseline: the top of the box that
`TChartTextAlign.ResolveOrigin` gives for the measured size, plus the font's ascent. That puts
the text where GDI+ draws it; `dominant-baseline` would centre on a different line and is not
honoured by every SVG renderer. `IChartCanvas` has no rotated text, so no label needs a
`transform`. Trailing spaces are left out, as GDI+ leaves them out of the measured width.
`font-size` and `font-weight="bold"` per element; `font-family` once on the drawing's group,
from `Style.FontName`, and on an element only when its font differs. The family list is that
font, then Arial and Helvetica, whose widths the built-in measurer uses, then `sans-serif`;
a name with anything but letters, digits and hyphens is quoted.

**Text measuring.** A server has no VCL or FMX to measure with, so the canvas measures through
an `ISvgTextMeasurer`: `TextMeasurer` when the export has one, otherwise a
`TSvgTableTextMeasurer` over `TSvgArialFontMetrics.Metrics`. A host implements the interface on
a real font engine, or plugs in a table generated for its own font. `Measure` returns the box
`IChartCanvas.MeasureText` returns, from the top of the line and one line high; `Ascent` places
the baseline inside it; `MeasureInkHeight` returns the height of the glyphs, which the canvas
hands on as `IChartTextInkMeasurer.MeasureTextInkHeight`, so the value axis of a low chart is
spaced by ink as on the GDI+ and FMX canvases and labels the same breaks as the PNG (4.8); 0
makes the renderer fall back to the line height. The measurer measures every text, whatever
font name its style carries, so a host that plugs in another font sets `Style.FontName` to it
as well.

`TSvgTableTextMeasurer` reads, per weight and in font design units, the advance width and the
top and bottom of the ink of every character from `FirstCharacter` to `LastCharacter` and of
the extra characters. It follows the GDI+ canvas exactly: the width is the sum of the advances
without trailing spaces, the height is ascent plus descent (without the line gap), an empty
text measures 0 by 0, and GDI+ applies no kerning there either; the ink height runs from the
highest glyph top to the lowest glyph bottom, 0 for a text without ink. A character before the
table measures 0 and has no ink; one past it measures as an `n` (half an em, with the ink of a
whole line, when the table has no `n`), an East Asian character and a surrogate pair as one em
with the ink of a whole line. The constructor raises `EChart4DException` for a table without
units per em or a range, or with a table whose length is not the number of characters it
covers. The built-in Arial table (2048 units per em) holds the
characters 32 to 383 (ASCII, Latin-1 and Latin Extended-A) and twelve more that charts often
hold (en and em dash, curly quotes, bullet, ellipsis, per mille, euro sign, trade mark, minus
sign); Helvetica, Liberation Sans and Arimo have the same widths. A browser that draws another
font than the measured one can come out a little wider or narrower than the layout assumed.

`Tools\SvgMetrics` generates such a table as a unit with one class whose `Metrics` returns a
`TSvgFontMetrics`. It measures the font the way the PNG export does, at a pixel size equal to the
em height so every value comes out in design units: the advances through `TGdiPlusChartCanvas`,
taking the width of a character between two bars minus that of the two bars, since a lone space
would measure as a trailing one, and the ink as the bounds of the glyph outlines GDI+ adds to a
path, as `TGdiPlusChartCanvas.MeasureTextInkHeight` does for a whole text. The ascent, descent and units per em come from GDI+'s font
family. Without parameters it regenerates `Chart4D.Svg.FontMetrics.pas`, which is committed; for
another installed font it takes `-font`, `-unit`, `-class` and `-output`, for example
`SvgMetrics -font "Segoe UI" -unit MyApp.SegoeUIMetrics -class TSegoeUIMetrics -output
MyApp.SegoeUIMetrics.pas`.

**Parts.** The canvas implements `IChartPartCanvas` (4.6): every part becomes a `<g>` whose
class is `chart4d-` and the part's name in lower case with hyphens, `TSvgChartCanvas.PartClass`:
`chart4d-background`, `chart4d-title`, `chart4d-subtitle`, `chart4d-legend`, `chart4d-axis-x`,
`chart4d-axis-y`, `chart4d-range-overlays`, `chart4d-grid`, `chart4d-baseline`, `chart4d-plot`
(with `chart4d-segment-labels` and `chart4d-donut-center` inside it on a pie or donut),
`chart4d-value-labels`, `chart4d-annotations` and `chart4d-source`, in drawing order. A part that
drew nothing is left out. What `OnAfterRender` draws follows the parts, outside them. When a
part ends, its group takes over every presentation attribute that all its elements it applies
to carry with one value, and those elements drop it, so one CSS rule or one attribute edit on
the group changes them all: `fill`, `fill-opacity`, the `stroke` attributes and the font
attributes (`font-family`, `font-size`, `font-weight`, `text-anchor`). An attribute that does not
apply to an element is left out of the comparison: a fill to a `<line>`, a font to a shape,
either to an `<image>`. A stroke does apply to text, as an outline, so a line beside text keeps
its own stroke. A group with a nested part gives up nothing, so the nested part keeps its own.
The axis labels thus carry their size, colour and anchor on their group, the gridlines their
colour and width, and the series their colours on each element, where they differ.

**Tooltips.** Every data point of the render's layout (4.31) gets a hit area in the data point
layer, `<g class="chart4d-data-points">`, at the end of `chart4d-plot`, after the series, with
`fill-opacity="0"` and `stroke="none"`, since it inherits what the plot group took over:
invisible, but painted, so a browser hit-tests it and shows its `<title>`. Value labels and
annotations come later in the drawing and take the hover where they lie over a point. A circular target becomes a
`<circle>` of its radius, a rectangular one a `<rect>`, a wedge a `<path>` with arcs (a full pie
a `<circle>`, a full ring two circles under the even-odd rule). Each carries
`class="chart4d-data-point"` and `data-point` with its point index, and its `<title>` holds the
text the screen tooltip shows: `TChartTooltip.BuildText` with `TooltipFormat`, `Plot.YAxis` and
`SegmentLabelDecimals`, then `OnTooltipText`. An empty text leaves the point out. The areas sit
in one `<g class="chart4d-series" data-series="n">` per series, with `data-series-name` when the
series has a name. Overlapping circles of nearby points are hit-tested by the browser, topmost
first, not nearest first as `TChartTooltip.FindTarget` does. `ShowTooltips = False` writes no
layer.

**Accessibility.** The pattern of the W3C and TPGi for an SVG that is an image: `role="img"`
on `<svg>`, `<title>` and `<desc>` as its first children, and `aria-labelledby` naming both ids.
The ids are `IdPrefix-title` and `IdPrefix-desc`; with an empty `IdPrefix` every export takes
`chart4d-` and eight hex digits of a new GUID, so two charts on one page, also from separate
requests, do not clash. An `IdPrefix` that does not start with a letter or underscore, or holds
anything but letters, digits, hyphens, underscores and dots, raises on assignment. The title is
`Plot.Title`, or the name of the kind (`'Bar chart'`, `'Stacked bar chart of proportions'`, ...)
without one. The description is `Description` when set, and otherwise built by
`TChartSvgDescription.Describe` from sentences that are left out when empty: the subtitle; the
kind with its series count and names (`'Line chart with 2 series: Netherlands and Belgium.'`),
or for `Pie`/`Donut` its segments; the categories (`'4 categories, from 1960 to 2020.'`) or the
range of a continuous X axis, through the X axis' format or date format; the range of the
values, end values included, through `TAxisScale.FormatAxisValue` with `YAxis`; and the
source. Subtitle and source get a full stop when they lack one. The phrases are
`resourcestring`s. The `data-*`, `role` and `aria-labelledby` attributes are not in the SVG 1.1
DTD; they are valid in HTML, where the SVG is meant to be embedded, and SVG 2 has them too.
All text and attribute values are XML-escaped (`&`, `<`, `>`, and `"` in
attributes; tab and line breaks in attributes as character references; CR LF as LF); control
characters XML 1.0 does not allow, and U+FFFE and U+FFFF, are left out.

## 5. Tests (Tests\, DUnitX)

Console project `Chart4D.Tests.dpr` + `build.bat` (dcc32; the RAD Studio location is
read from the `BDS` environment variable, defaulting to
`c:\program files (x86)\embarcadero\studio\37.0` when unset). Fixtures:

- `Chart4D.Axis.Tests.pas`: the three NiceBreaks examples from 4.5, plus degenerate
  range and negative ranges; FormatValue (thousand separators, decimals, `5.0 → '5'`);
  BuildLabels (suffix on last only, suffix on all, manual BreakLabels win).
- `Chart4D.Mapper.Tests.pas`: Map endpoints, midpoint, inverted mapping.
- `Chart4D.Plot.Tests.pas`: auto palette via SeriesColor (wraps after 6), owned series
  lifecycle, OnChanged fired, guard exceptions (BinWidth <= 0).
- `Chart4D.Histogram.Tests.pas`: binning per 4.7 including empty middle bins and
  category labels.
- `Chart4D.Renderer.Tests.pas`: a `TRecordingCanvas` (records every call) verifying: a
  line chart renders without exception and produces background + title text + one
  polyline per series + gridlines; a bar chart produces one FillRect per category; a
  stacked proportions chart maps the top of each stack to the same pixel; legend drawn
  only when more than one named series; footer separator/source drawn only when Source
  is set; mismatched category/value lengths raise `EChart4DException`; a value axis at a
  fixed decimal count labels every break with it, and `YAxis.Decimals` reaches the
  proportions axis and the pie segment percentages while the default leaves both at whole
  percents (4.27); a `TextLabel` annotation's box takes the style's `LabelBackgroundColor`
  (4.29); a custom `Palette` colors a pie's wedges, their legend swatches and the colors their
  hover targets report, and every bar of each series of a grouped bar, with no
  `DefaultPalette` color left (4.30).
- `Chart4D.Style.Tests.pas`: `TChartStyle.Default` values per section 3, `LabelBackgroundColor`,
  the border widths of 0 with their colors, the hover border included (4.35) and an empty `Palette` among them; and `TChartColors` (4.3): an opaque color blends to itself and a transparent
  one to what is under it, half-transparent white over black is mid grey, black against
  white contrasts 21 to 1 either way round, and `ReadableTextColor` gives white on dark red
  and keeps the dark text on orange; with a minimum text contrast, 1 never switches on any
  palette color or black, 3 keeps the dark text on blue and green but not on dark red, and
  4.5 turns blue and green white; the default minimum `MinimumTextContrast` is 4.5 and the
  default `ValueLabelMinimumContrast` is 3, and for
  the default dark text it matches the plain "more legible" rule on every grey and on an
  RGB grid in steps of 15; and the two limits of that band are pinned, black text keeping
  black on `#757575` and `#767676` text keeping itself on black, where white reads better;
  `DarkenedForContrast` leaves blue, dark red, green and the dark text exactly as they are on
  white, darkens orange on white to at least 4.5 to 1 within 0.01 of its hue and at its own
  alpha, leaves orange alone at a minimum of 0, stops white on white at the first readable grey,
  `#757575`, and ends at black when only black, or nothing, reaches the minimum.
- `Chart4D.Invariants.Tests.pas`: boundary and ink invariants for `TChartRenderer`,
  reasoning geometrically over a `TRecordingCanvas` for every chart kind: no recorded
  call may draw outside the bitmap, none may land inside the outer margin (other than
  the footer separator, which spans it by design), and every resolved series color must
  actually appear in the output.
- `Chart4D.Tooltip.Tests.pas`: the hit map contains one target per data point for a
  line chart and one per bar for a bar chart; `FindTarget` picks the nearest circular
  target within its radius and returns False outside every target; `Draw` produces a
  FillRect (box), a FillCircle (highlight) and text calls on a recording canvas; the
  tooltip box stays inside the chart bounds for anchors near every edge; the
  `LocaleName` overload of `Draw` formats `Info.Value` with that locale (4.14), its
  `Decimals` parameter fixes that value's decimals and its `UseThousandSeparator`
  parameter groups that value's digits while the default leaves it ungrouped (4.27); the
  tooltip box stays `ChartLabelBackground` even under a style whose `LabelBackgroundColor`
  is transparent (4.29); a
  sector target (4.23) is found by `FindTarget` when the point falls between its inner
  and outer radius and within its angular span, including a case straddling the 0/360
  wraparound, and misses when outside either bound. A pie wedge carries its share of the total
  and a stacked segment its share of its own stack, while a line point has none; `BuildText`
  (4.33) with an empty format gives the default text, also for a blank category, fills every
  placeholder in any letter case, keeps an unknown placeholder and plain text as typed, turns
  `\n` into a line break, leaves `{Percentage}` empty without a share, formats the value
  through the value options and the percentage with its own decimals, and fills the stacked
  bar of 4.11 with an empty category; the text overload of `Draw` draws one line per line and
  only the highlight for an empty text.
- `Chart4D.Preview.Tests.pas`: `TChartPreview.FillFrom` (4.26) carries the text and layout
  settings over, `SegmentLabels`, `SegmentLabelDecimals` and `SegmentLabelPosition` among them (4.29), as well as `LegendLabels` and `LegendLabelDecimals` (4.32), gives a scatter series its X values and a range series its end values,
  adds a second series for `GroupedBar`, and refilling replaces the sample instead of
  adding to it.
- `Chart4D.View.Tests.pas`: against a `TRecordingCanvas`, `TChartView.Render` (4.25) draws on
  the first call, draws nothing while the last render is still valid, and draws again after
  a plot change, a size change or `Invalidate`; a plot change requests a repaint without a
  hover event, and `Invalidate` requests nothing; `MouseMove` onto a data point fires
  `OnDataPointHover` (with the view as `Sender`) and one repaint request, and fires nothing
  when moving within that point, before the first render, or with `ShowTooltips` off;
  `MouseLeave` fires a miss and a repaint request only when something was hovered;
  `DrawOverlay` draws nothing when nothing is hovered or `ShowTooltips` is off, and the
  highlight, box and series name when a point is hovered, and formats that value with the
  value axis' `Decimals` and `UseThousandSeparator` rather than its own defaults (4.27);
  destroying the view clears
  `Plot.OnChanged`, but leaves a handler assigned after the view alone. `OnAfterRender`
  (4.31) fires once per render that draws, with the view as `Sender`, and what its handler
  draws is the last call on the canvas; a render that draws nothing does not fire it; its
  layout reports the render's size, one data point per bar, and the first bar where an
  independent render puts it. `RenderSnapshot` draws and fires while the last render is
  still valid, leaves that render valid, and a snapshot at half the size leaves hover
  tracking on the bars at their size on screen. `DrawOverlay` follows `TooltipFormat`, also
  with a percentage on a pie, and `OnTooltipText` (4.33) fires once per drawn tooltip with the
  view as `Sender`, the hovered point's index, series and category, and the default or
  formatted text; the text it assigns replaces the tooltip, and an empty text leaves the
  highlight without a box.
- `Chart4D.Axis.Tests.pas` also covers: the `LocaleName` overload of `FormatValue` against at
  least one non-invariant locale, and that the 2-argument overload's output is unchanged
  (4.14); `LogBreaks` against a known span (e.g. `LogBreaks(5, 3000, 10) =
  [1, 10, 100, 1000, 10000]` snapped to bounding powers) and its guard exception for
  `MinValue <= 0` (4.15); `ResolveDateMode` at each threshold boundary and `DateBreaks`/
  `FormatDateValue` for one fixture span per mode (`Day`, `Month`, `Quarter`, `Year`)
  (4.16); the `Decimals` overloads of `FormatValue` (padding, zero decimals, thousand
  separator, the 15-decimal cap, the locale overload) and that `AutomaticDecimals` matches
  the 2-argument overload, `BuildLabels` at a fixed decimal count, and `FormatPercentage`
  at its automatic whole percent, at one decimal and through a locale (4.27), and
  `FormatPercentageNumber` at automatic and one decimal, without the '%' (4.33).
- `Chart4D.Plot.Tests.pas` also covers: `SeriesColor` returns `ChartLightGrey` for every
  index except `HighlightedSeriesIndex`, and is unchanged at `-1` (4.13); `AddRangeSeries`/
  `AddArrowSeries` set `Kind`/`Orientation`/`Values`/`EndValues` like `AddDumbbellSeries`;
  `AddRangeBandSeries` appends (does not clear) and sets `IsRangeBand`; `CategoryColor`
  cycles the palette by category index (4.7); `SegmentLabels` defaults to
  `CategoryAndPercentage`, `SegmentLabelDecimals` to `AutomaticDecimals`,
  `SegmentLabelPosition` to `Inside`, and setting any of them fires `OnChanged` (4.29);
  `LegendLabels` defaults to `Name` and `LegendLabelDecimals` to `AutomaticDecimals`, and
  setting either fires `OnChanged` (4.32); and for `Palette` (4.30),
  an empty one gives `DefaultPalette` over two full cycles, a custom one colors categories in
  its own order and wraps by its own length, colors a series without its own color while a
  series' own color still wins and the highlight still mutes the others, and neither a write
  to an element of a style copy nor to the array the plot was given changes the plot's colors.
- `Chart4D.Renderer.Tests.pas` also covers the layout overload of `Render` (4.31): a bar
  chart with a title reports its size, a plot area inside the canvas and below the title,
  and one data point per bar anchored inside that area; a donut reports the same data
  points as the hit-map overload; a plot with no series reports its size, an empty plot
  area and no data points. Its `Coordinates` put every point of a line chart, also on a
  logarithmic value axis, where the line drew it; map a category index to the middle of
  its bar and a value to the top of the bar on a bar chart; on a horizontal bar chart map
  the category index to a vertical pixel while `PointAt` returns the end of the bar; on a
  pie map `(1, 0.5)` of three categories to the centre of the plot area; and on a plot with
  no series are not nil but raise when used.
- `Chart4D.Renderer.Tests.pas` also covers, each against a `TRecordingCanvas`: a logarithmic
  axis renders breaks at powers of the base and raises `EChart4DException` for a
  non-positive value (4.15); a date axis with `DateMode = Auto` picks the expected
  granularity for a known span (4.16); a range-band series draws its shaded polygon
  before an ordinary series added earlier, and produces two circular hit targets per
  point (4.17); a `HorizontalRangeOverlay`/`VerticalRangeOverlay` annotation draws before
  the first gridline and adds nothing to the hit map (4.18); a `Scatter` series with
  `Sizes` produces circles whose radii follow the `Sqrt`-scaling formula between
  `MinBubbleRadius` and `MaxBubbleRadius`, and raises `EChart4DException` on a `Sizes`/
  `Values` length mismatch (4.19); a `DotPlot` with two series draws both series' dots at
  the same category-center pixel (4.20); a `Range` chart produces one rectangular hit
  target per category reporting the high bound (4.21); an `Arrow` chart draws a line and
  reuses `TChartArrowPainter`'s triangle shape, with two circular hit targets per
  category (4.22); a `Pie` chart's wedge sweep angles sum to 360 degrees and each wedge's
  polygon points lie within `[0, OuterRadius]` of the computed center, a wedge is
  findable by `TChartTooltip.FindTarget` via its sector target, and a negative value or a
  second series raises `EChart4DException` (4.23); a `Donut` chart's wedge points all lie
  within `[InnerRadius, OuterRadius]` of the center and `DonutCenterText` produces a text
  call at the center (4.24); this fixture follows the same "reason geometrically over
  recorded calls" style as `Chart4D.Invariants.Tests.pas`, needing no rasterisation
  or baseline image.
- `Chart4D.ValueLabels.Tests.pas`: for each of `All`/`FirstAndLast`/`Extremes`, the
  expected candidate set per chart kind and group (4.12), including the tie-break rule for
  `Extremes`; two labels whose clamped boxes would intersect are drawn in the fixed
  series-then-index order, with only the first one actually drawn; a label placement per
  kind (`Line`, `Bar`, `Dumbbell`, `Arrow`) matches the placement specified in 4.12,
  including a line's first and last label beside its ends and a bar's label inside its
  end when there is no room past it; and
  `YAxis.Decimals` reaches the label text (4.27); and the style's `LabelBackgroundColor`
  fills every value label box in place of the white one (4.29).
- `Chart4D.ValueLabelOverlap.Tests.pas`: `ValueLabelOverlap`, `ValueLabelSpacing` and
  `ValueLabelColor` (4.12). `Hide` keeps the first of two colliding labels and leaves out a label closer
  than the spacing; `None` draws both; `Move` pushes colliding labels apart by exactly the
  spacing, scaled, along the value axis of a `Vertical` and a `Horizontal` chart, keeps
  them in the order of their values, leaves out the last labels in the fixed order when a
  column does not fit, places grouped bar labels exactly where `Hide` does, and leaves
  labels that collide with nothing where `Hide` draws them. Lines that start at zero keep
  every moved label above the zero line rather than in the headroom below it, a valley at
  zero in data without negative values keeps its label on the side of the data under each
  of the three rules and in both orientations, and a peak at zero in data without positive
  values keeps its label below the zero line. `ValueLabelColor = Text` draws
  every label in `TextColor` and `Series` each label in `SeriesColor` of its series, under
  each of the three overlap rules; on `StackedBar` in the color of its segment's series and
  on `Dumbbell` in the color of its own dot; the white box stays behind the colored text.
  The orange series label is darkened to 3 to 1 against the white box, less than to the 4.5
  to 1 of `MinimumTextContrast`, while the blue one keeps its exact color; a
  `ValueLabelMinimumContrast` of 4.5 darkens it to 4.5 to 1 even with `MinimumTextContrast`
  at 0, and a `ValueLabelMinimumContrast` of 0 draws the exact orange.
- `Chart4D.ValueLabelPlacement.Tests.pas`: `ValueLabelDistance` and `BarValueLabelPosition`
  (4.12). The default distance keeps a label 4 px past a bar end in both orientations, and
  a set distance is scaled and moves line labels as well; `Inside` and `Outside` put a bar
  label inside or past the end of a bar, grouped bar, stacked segment and histogram bin in
  both orientations, `Inside` falls back past the end of a bar too short to hold it and of
  a bar, grouped bar, stacked segment or histogram bin thinner than its label, `Auto`
  puts it past the end or inside without room there, and every stacked segment keeps its
  `Inside` label.

- `Chart4D.CategoryLabels.Tests.pas`: the category axis label layout of 4.28, against a
  `TRecordingCanvas` with labels of a known measured width so the expected row of each one
  follows from the band arithmetic. `SingleRow` drops the labels that do not fit and keeps
  the rest on one row; `Staggered` on the same data draws all of them across exactly two
  rows, one text line apart, and leaves labels that all fit on the first row alone;
  a band too narrow for either row drops labels again, but fewer than `SingleRow` does;
  on the worked ten-country example of 4.28, `SingleRow` keeps exactly the five names that
  section names and drops the other five, while `Staggered` labels all ten and alternates
  their rows, each second-row label still centred on its own band, exactly midway between
  the first-row labels either side of it; at every axis length from 300 to 900 px, two
  labels next to each other on a row keep at least the 5 px gap of 4.8, on one row and on
  two, and down the side of a horizontal chart; the
  second row stays inside the chart and is paid for by a shorter plot area; a horizontal
  chart crowded enough to drop labels draws exactly the same calls under `Staggered` as
  under `SingleRow`; and a continuous X axis ignores the setting.

- `Chart4D.ValueAxisLabels.Tests.pas`: the value axis break count and label thinning of 4.5
  and 4.8. `FittingTargetCount` keeps 5 on a long axis and without a label pitch, gives 3
  for 0..88.4 on 80 px, keeps two breaks when nothing fits, measures a range widened by
  `EndOnTick`, and fits the opened range of a single value. Against a `TRecordingCanvas`: an
  80 px bar chart labels 0 and 50 with two gridlines; a 260 px wide horizontal bar chart of
  values in the millions labels 0 and 2,000,000; a 640x450 chart keeps its default labels in
  both orientations; four breaks too close for their labels draw 40 and 80 and keep all four
  gridlines; five manual breaks label the first and the last; six manual breaks from -60 to
  40 label -40, 0 and 40; five manual breaks from 20 to 100 whose every third label would be
  60 alone label 20 and 100 instead; on a 31 px line chart a canvas that measures ink
  labels 20 and 80 where one that only measures text lines labels 20; and at every plot height from 20 to 160 px and every horizontal
  chart width from 200 to 420 px, for ordinary, single, all-zero and negative values, the
  drawn value labels keep the 5 px axis label gap.

- `Chart4D.SegmentLabels.Tests.pas`: the `Pie`/`Donut` segment labels of 4.23, against a
  `TRecordingCanvas`. In the recorded call order every segment label of a pie and of a
  donut comes after the last wedge, so no wedge can be drawn over a label. On a pie whose
  1% and 8% segments sit side by side ahead of a 91% one, the 8% label is kept and the
  colliding 1% label is the one dropped; of two equal, colliding segments the earlier
  category keeps its label. On a pie of three equal segments with no legend, each
  `SegmentLabels` mode of 4.29 draws exactly its own text: `'A (33%)'`, `'33%'` alone or
  `'A'` alone, and `None` draws no text and no label box while the hit map still holds all
  three segments. On the same pie a `SegmentLabelDecimals` of 1 draws `'33.3%'`, and
  `'33,3%'` under a Dutch `YAxis.LocaleName`, while a `YAxis.Decimals` of 2 leaves the
  labels at `'33%'`. By default every label sits on a white box in the dark text color; a custom
  opaque `LabelBackgroundColor` replaces the white box; a transparent one draws the text with
  no box at all, turns it white on the blue and dark red wedges and keeps it dark on the
  orange one, and still drops the colliding 1% label. With no box, a `MinimumTextContrast` of
  3 keeps the dark text on the blue wedge and turns only the dark red one white, and 1 keeps
  the dark text on every wedge. With a custom `Palette` of pale yellow, navy and pale cyan
  the contrast is judged against those wedges, dark, white and dark, the other way round from
  the default palette (4.30). On a pie of four equal segments with `SegmentLabelPosition =
  Outside`, every label is anchored beyond the outer radius, the radius is smaller than with
  `Inside`, the labels of the two right-hand quarters are left-aligned and those of the two
  left-hand quarters right-aligned, and each label gets one connector in its segment's color
  that starts on the edge of the circle. On a pie of 1%, 2% and 97% both small labels are
  kept, their boxes do not overlap, and every connector ends at the height its label was
  moved to and bends at most once, on its wedge's radial line, to run level to the label.
  On the four equal segments, where no label moves, every connector is one straight line
  along its wedge's mid-angle. On a pie of 18, 27, 0.5, 1, 9, 43.5 and 1 the 0.5% label is moved up beside the
  circle and every box stays off the circle. On a pie of eighty segments with values 1 to
  80, not every label fits, every drawn label has exactly one connector, the largest
  segment keeps its label and the smallest loses it. On a pie of six equal segments the
  light grey sixth gets a connector in the dark text color, the other five in their own.
  With `SegmentLabels = None` the radius stays the full one and
  no connector is drawn. A donut's labels sit outside the ring and its hole shrinks with it,
  and with no label box the text keeps the dark style color, since it sits on the white
  chart background rather than on the blue wedge.

- `Chart4D.LegendLabels.Tests.pas`: the legend entries of 4.32, against a
  `TRecordingCanvas`. On a stacked bar with one category and a `'Wind'` series of 30 next
  to a `'Solar'` series of 70, each `LegendLabels` mode draws the Wind entry exactly as
  4.32 lists it, from `'Wind'` to `'Wind (30, 30%)'`. With two categories, Wind at 10 and 20
  and Solar at 30 and 40, the entries read `'Wind (30, 30%)'` and `'Solar (70, 70%)'`.
  With every value 0 both entries read 0%. On a pie of three equal segments without
  segment labels, each category entry reads `'A (33%)'`; a `LegendLabelDecimals` of 1 draws
  `'33.3%'`, and `'33,3%'` under a Dutch `YAxis.LocaleName`.

- `Chart4D.AxisRange.Tests.pas`: the axis range options of 4.34. `WithOffsets` turns 0..100
  with offsets of -10 and 10 into -10..110 and leaves manual ends to `WithOverrides`;
  `ExtendedToTicks` moves each end to the next multiple only when asked, and leaves an end
  already on a multiple or set manually; `NiceAxisRange` matches `NiceBreaks` by default and
  keeps the step of the unwidened range. Against a `TRecordingCanvas` and the layout of the
  render (4.31): a bar chart of 20, 50 and 100 keeps 0..104 by default, and offsets of -10
  and 10 give -10..114; a negative `MaxOffset` lowers the maximum; manual `MinValue` and
  `MaxValue` ignore their offsets; offsets that reverse the range raise; a flat line with
  offsets of -2 and 2 spans 3..7; `EndOnTick` gives that bar chart 0..120 with a break every
  20; `StartOnTick` starts a line chart at its first break; offsets with both tick options
  give -50..150; a manual maximum or manual breaks keep the range; on a logarithmic axis an
  offset to 0 or below raises, also with manual breaks, and a positive `MaxOffset` raises
  the maximum. On a continuous X axis over 0..33 the label 40 appears only with `EndOnTick`
  or a `MaxOffset` of 10, and a `MinOffset` of -10 adds a break at -10.

- `Chart4D.Borders.Tests.pas`: the borders of 4.35, against a `TRecordingCanvas`. With
  both widths 0 a line chart with value labels, a bar, grouped bar, stacked bar, histogram,
  range, pie and donut chart draw no border in either border color and stroke no polygon.
  A value label border of 1.5 at `ScaleFactor` 2 puts four strips of 3 pixels inside every
  value label box, also when the box is transparent. A mark border puts four strips inside
  every bar of a bar, grouped bar, histogram and range chart and strokes no polygon; a
  border wider than half a short bar fills that bar in the border color. Two stacked
  segments, vertical or horizontal, share one strip of the border width centred on their
  seam and take a full strip at the ends of the column; segments on both sides of zero share
  one strip at zero. Every pie and donut wedge is outlined with the border color at the
  scaled width through its own vertices, after the last wedge is filled; a single full pie
  wedge strokes only its circle, and a single full donut wedge both rings.

- `Chart4D.HoverBorders.Tests.pas`: the hover border of 4.35, through a `TChartView` and a
  `TRecordingCanvas` for the overlay. With `HoverBorderWidth` 0 a hovered bar or wedge gets
  the highlight circle and no border. Above 0, a hovered bar of a bar, grouped bar, histogram
  and range chart takes four strips of the scaled width inside its bounds and no circle, and
  the tooltip box is drawn after them; a hovered stacked segment takes four strips inside
  its own bounds, none in the other segment; a hovered pie or donut wedge is stroked once in
  the hover color at the scaled width through the vertices it was filled with, and a full
  donut wedge on both rings, without a circle. A hover border thinner than the mark border
  first paints that bar's mark border in the bar's color, inside that bar only; one at least
  as wide draws only itself. A hovered line point keeps the circle. The render is the same
  call for call with and without a hover border, and the hit map gives a bar, a wedge and a
  line point the shape, bounds and sector they were drawn with.

- `Chart4D.Svg.Tests.pas`: `TChartSvgExport` (4.36), parsing every result with the OmniXML
  parser of `Xml.omnixmldom`, which needs no COM and raises on markup that is not well-formed
  (a test pins that). Every chart kind gives well-formed SVG with text, shapes besides the
  background and data points; the root is SVG 1.1 in the SVG namespace with the asked size and
  `viewBox`; it has `role="img"` and `aria-labelledby` naming the ids of the `<title>` and
  `<desc>` that are its first two children; two charts get four different ids, an `IdPrefix`
  names them, and a prefix that starts with a digit or holds a space or quote raises. The title
  is the plot title or, without one, the kind name; the description of a line chart and of a
  pie reads exactly as 4.36 builds it, and `Description` replaces it. Markup characters in the
  title and the category labels survive escaped, control characters are left out, and under a
  locale with a decimal comma every number, point list and path holds dots and at most two
  decimals. A bar chart has one `<rect>` hit area with a `<title>` per bar, a line chart groups
  its eight points per series with `data-series` and `data-series-name`, a point's title is the
  default tooltip text, `TooltipFormat` and `OnTooltipText` change it and an empty text leaves
  the point out, `ShowTooltips = False` writes no layer, and a pie and a donut have a `<path>`
  per wedge. `OnAfterRender` draws into the SVG with the export as `Sender`; a translucent
  overlay writes `#ff0000` with `fill-opacity="0.502"`; the logo is a PNG data URI; no series,
  a zero width and a nil plot raise; `SaveToStream` writes UTF-8 without a byte order mark after
  an XML declaration. A line chart with value labels and an annotation groups its parts in
  drawing order, from `chart4d-background` to `chart4d-source`, each holding its own elements
  (the title text, the legend swatches and names, the axis labels, the gridlines with their
  stroke on the group, the two polylines and the data point layer in the plot, the value
  labels, the annotation, the footer's separator and source); the axis labels carry no size or
  fill of their own; a horizontal bar chart puts the category names in `chart4d-axis-y` and the
  values in `chart4d-axis-x`; a donut nests its segment labels and centre text in the plot. An
  injected `TextMeasurer` is asked, and its wider and taller text moves
  the plot area right and down and the title's baseline to its own ascent.
- `Chart4D.Svg.Canvas.Tests.pas`: `TSvgMarkup` formats numbers with a dot and at most two
  decimals also under a comma locale, never `-0`, opacity to three decimals, colours as
  lower-case `#rrggbb` with `fill-opacity` only when translucent, and escapes text and
  attributes; `TSvgChartCanvas.PartClass` names `Background`, `AxisY`, `ValueLabels` and
  `DonutCenter` `chart4d-background`, `chart4d-axis-y`, `chart4d-value-labels` and
  `chart4d-donut-center`; a part's group takes over the fill, size and anchor its texts share,
  keeps the stroke of lines of different colours on the lines while taking over their shared
  width, takes over a text's fill beside a line but not the line's stroke, is left out when it
  drew nothing, keeps its own attributes when it holds a nested part, and gets appended markup
  at its end; `TSvgTableTextMeasurer` measures `abc` regular and bold as the sum of Arial's advances,
  leaves trailing spaces out but counts leading ones, measures an empty text as 0 by 0, the euro
  sign from the extra table and a Chinese character as one em, measures with the units per em,
  advances, ascent and ink of a table of its own, gives a space no ink, falls back to half an em without an `n`, and raises
  for tables of different lengths; `TSvgChartCanvas` raises without a measurer, puts the
  baseline one ascent below a top-aligned anchor, writes `text-anchor` for centred and
  right-aligned text, `font-weight` for bold, a `font-family` only for another font, no
  trailing spaces, a dash pattern of 3 and 1 stroke widths, a beveled unfilled polygon, nothing
  for a transparent fill, a normalised rect, and names the font family once on its group.
- `Chart4D.Svg.Gdi.Tests.pas` (Windows): against `TGdiPlusChartCanvas` on an offscreen GDI+
  bitmap, the SVG canvas measures six texts, regular and bold, from 16 to 28 pixels with
  accents and punctuation, and the ink height of five value labels (digits, a thousand
  separator, a minus, a descender, a percent sign), within 0.05 pixel of GDI+; every chart kind
  laid out through both canvases at 640x450 has the same plot area and the same data point
  centres, bounds and radii within half a pixel; and a low line chart, 640 wide and 95, 130 and
  145 high, and a horizontal bar chart 260x300 with values in the millions draw exactly the same
  texts through both canvases, so the value axis labels the same breaks. At 95 and 145 pixels
  high the line chart labels other breaks when the SVG canvas reports no ink. It is the one fixture that uses the VCL adapter, which is why
  `Tests\build.bat` has `Source\VCL` on its search path.
- `Chart4D.Catalog.Tests.pas`: for the shared demo catalogue
  (`Examples\Common\Chart4DDemo.Catalog.pas`, 7), the numbers and names parsed back out of
  an example's displayed `Code` fragment match the data its `Build` procedure hands to the
  plot (`Line`, `GroupedBar`, `RangePlot`, `Pie`), and every example's heading matches its
  build data. The code shown beside a chart in the demos therefore cannot drift from the
  chart it claims to produce.

Tests use no `initialization` sections: fixtures carry the `[TestFixture]` attribute and
are discovered through RTTI. Test names are underscore-separated and read as the subject
under test, the condition it is put under, and the expected outcome
(`NiceBreaks_DegenerateRange_TreatsRangeAsPlusMinusOne`), with the middle part left out
where there is no distinct condition (`SetHistogramData_SetsChartKindToHistogram`).

## 6. Build

`Build.bat` at the repo root: `call rsvars.bat` from the RAD Studio installation named
by the `BDS` environment variable (defaulting to
`c:\program files (x86)\embarcadero\studio\37.0` when unset, so another installation is
a matter of setting `BDS` before the call), then `msbuild` each
package dproj (Release/Win32), first the three runtime packages and then the two
design-time ones, then all five again for Win64x when the Delphi in use has that platform,
then build and run the tests via `Tests\build.bat` for Win32 and Win64, then build both
demos with dcc32, then the two C++Builder examples with msbuild (Release/Win64x) when the
Delphi in use has Win64x and C++Builder is installed. Everything must compile with zero
hints and warnings.

The palette bitmaps are generated, not hand-drawn: `packages\icons\make-icons.ps1` scales
`assets\chart4d-mark-256.png` down to 24 and 32 pixels on the magenta key colour, and
`brcc32 -foChart4D.Icons.dcr Chart4D.Icons.rc` in `packages\` compiles them into the `.dcr`
the design packages link. Both outputs are committed, so a normal build needs neither step.

## 7. Demos (Examples\)

Each demo's main form lives in its form resource, the VCL one in a DFM and the FMX one in
an FMX file, with the `TChart4D` on it as a design-time component. Each demo shows a sample
switcher (a combo box over the shared catalogue in
`Examples\Common\Chart4DDemo.Catalog.pas`) that rebuilds the plot for the selected
sample, displays the explanation and the code fragment that produces the chart beside
it, and has an
"Export PNG" button calling `SaveToPng` with `Source` set to
demonstrate the publication footer, and an "Export SVG" button calling `SaveToSvg` (4.36). A sample can also carry a `Decorate` procedure, which
the form calls from the control's `OnAfterRender` (4.31), and the code of that handler
after its build code; "Donut, one segment emphasised" uses it to draw a band beside the
largest segment from the layout's sector data. A sample can also carry a `TooltipFormat`,
which the form assigns to the control (4.33) and whose assignment the fragment shows after
its build code; "Tooltip format" uses it. Before each build the form resets the plot,
its `Style` included, so a sample that sets borders or value label options leaves nothing
behind for the next one. Demo data: published real-world figures, World Bank
World Development Indicators for most samples, the electricity mix from Ember via Our
World in Data, and the temperature series from Met Office Hadley Centre HadCRUT5, each
credited in its chart's `Source` footer.

## 8. Source conventions

**Dependencies.** Chart4D is zero-dependency: the RTL, plus VCL or FMX for the adapter
units, and nothing else. `System.Generics.Collections` (`TObjectList<T>`, `TList<T>`) and
dynamic arrays (`TArray<T>`) are the collection types of this project. The framework
layering rules are in section 2.

**File header.** Every source file starts with the Embarcadero-style header:

```pascal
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
```

**Documentation comments.** Every public member carries an XML documentation comment
(`/// <summary>`), and every unit carries a unit-level `/// <summary>` describing what it
is for. Test methods are not public API and are exempt; a test unit still carries the file
header and a unit-level summary describing what it tests.

**Comments in implementation code.** These should be rare: code is expected to explain
itself through naming and structure. What a comment is for is recording a reason the code
cannot show on its own, for example why a constant has this value, why steps run in this
order, or why a test fixture deliberately avoids a particular value. A comment that
restates what the next line does, or that narrates what changed or used to be there, has
no place; if you can delete a comment and lose no reason, delete it.

**Language.** All public API, identifiers, error messages, and documentation are in
English.

**Enumerations.** `{$SCOPEDENUMS ON}` in every unit that declares an enum; enum values
carry no prefix.

**C++Builder headers.** The runtime packages write a C++ header per unit. `Chart4D.VCL` and
`Chart4D.FMX` emit a namespace alias for each VCL or FMX namespace their header names, since
inside `Chart4d::Vcl` or `Chart4d::Fmx` the framework's own namespace is hidden, and they
name the package libraries to link with `#pragma link`. A C++ project defines
`NO_USING_NAMESPACE_CHART4D`, because `using namespace Chart4d` would make `Vcl::` and
`Fmx::` ambiguous.

**Compiler output.** The library, the tests, the demos and the tools all compile with zero
hints and zero warnings, and the test suite stays green. `Build.bat` builds and runs all of
it in one go.
