# Chart4D

<img src="assets/logo.png" align="right" width="128" alt="Chart4D logo">

Publication-ready editorial charts for Delphi, VCL and FireMonkey.

Chart4D draws charts the way a newsroom publishes them: a bold left-aligned title, a light
horizontal grid, no chart junk, direct labelling, and a footer with the source. One consistent
style out of the box, every part of it overridable.

<!-- badges -->
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Latest version](https://img.shields.io/github/v/tag/GDKsoftware/Chart4D?label=version&color=blue)](https://github.com/GDKsoftware/Chart4D/tags)
[![Delphi 12+](https://img.shields.io/badge/Delphi-12%2B-e62329.svg)](https://www.embarcadero.com/products/delphi)
[![Tests: DUnitX](https://img.shields.io/badge/tests-DUnitX-1f6feb.svg)](Tests)
![VCL and FMX](https://img.shields.io/badge/frameworks-VCL%20%7C%20FMX-1f6feb.svg)

<p align="center">
  <img src="docs/images/multi-line.png" alt="Life expectancy in three countries, as a multi-line chart" width="49%">
  <img src="docs/images/grouped-bar.png" alt="CO2 emissions per person in ten countries in 1990 and 2020, as a grouped bar chart" width="49%">
</p>

## Why Chart4D

Most charting components give you every option and leave the design to you. The result is
usually a chart that looks like a spreadsheet: a boxed plot area, a heavy grid in both
directions, a legend in a corner, values you have to look up on an axis.

Chart4D starts from the other end. You supply the data and the words. The layout, the label
placement and the colours are already decided. Override any of them when you disagree.

The core is plain Object Pascal on the RTL and does not know about VCL or FMX. The two controls
are thin adapters over one shared renderer, so a chart renders pixel-for-pixel the same on both
frameworks and exports to PNG the same way. The same renderer writes SVG without either
framework, for a chart in a web page served from Windows or Linux.

## Quick start

```pascal
uses
  Chart4D.Types,
  Chart4D.Style,
  Chart4D.VCL;

var Chart := TChart4D.Create(Self);
Chart.Parent := Self;
Chart.Align := alClient;

Chart.Plot.Kind := TChartKind.Bar;
Chart.Plot.Orientation := TChartOrientation.Horizontal;
Chart.Plot.Title := 'Almost everyone is online';
Chart.Plot.Subtitle := 'Share of the population using the internet, 2020';
Chart.Plot.Source := 'Source: World Bank';
Chart.Plot.Categories := ['Sweden', 'Spain', 'Belgium', 'Netherlands'];
Chart.Plot.AddSeries('2020', [94.5, 93.2, 91.5, 91.3]);

Chart.SaveToPng('online.png');
```

The FireMonkey control has the same API. Use `Chart4D.FMX` instead of `Chart4D.VCL` and
nothing else changes.

## Chart kinds

| Kind | What it is for |
|---|---|
| `Line` | A measure over time, one or more series |
| `Area` | A total that accumulates, rather than a level you measure |
| `Bar` | Ranking and comparison, for values with a meaningful zero |
| `GroupedBar` | Two or three measures per category, side by side |
| `StackedBar` | Parts of a whole, absolute or normalised to 100% |
| `Histogram` | The shape of a distribution, binned for you |
| `DotPlot` | Comparison where zero is not informative, so bars would mislead |
| `Dumbbell` | Change between two moments, one row per category |
| `Range` | The span between a low and a high value |
| `Arrow` | Change between two moments, drawn as a direction rather than two points |
| `Scatter` | Two continuous measures against each other, with optional bubble sizing |
| `Pie` | Parts of one whole, for a handful of segments |
| `Donut` | A pie with room for a total in the middle |

<table>
<tr>
<td><img src="docs/images/bar-horizontal.png" alt="Horizontal bar chart"></td>
<td><img src="docs/images/dot-plot.png" alt="Dot plot"></td>
</tr>
<tr>
<td><img src="docs/images/stacked-bar-proportions.png" alt="Stacked bar chart"></td>
<td><img src="docs/images/dumbbell.png" alt="Dumbbell chart"></td>
</tr>
<tr>
<td><img src="docs/images/scatter-bubble.png" alt="Scatter plot with bubble sizing"></td>
<td><img src="docs/images/donut.png" alt="Donut chart"></td>
</tr>
<tr>
<td><img src="docs/images/histogram.png" alt="Histogram"></td>
<td><img src="docs/images/uncertainty-band.png" alt="Line chart with an uncertainty band"></td>
</tr>
</table>

## Labelling and emphasis

Direct labelling is what makes this style readable, so it is built in rather than left to you.

```pascal
Plot.ValueLabels := TValueLabelMode.Extremes;  // None, All, FirstAndLast, Extremes
```

![Value labels](docs/images/value-labels-extremes.png)

Labels are placed automatically beside the point they label: above a point, past the end of
a bar, and before and after the ends of a line, which gets room for them. A label moves
inside the plot when it would cover an axis label, and is skipped when it would collide
with a label already drawn. The result is deterministic, so a chart looks the same on every
run.

Several lines close together can leave points without a label. Let the labels move out of
each other's way instead, along the value axis, or draw them all:

```pascal
Plot.ValueLabelOverlap := TValueLabelOverlap.Move;  // None, Hide (default), Move
Plot.ValueLabelSpacing := 2;                        // smallest gap between two labels, in pixels
```

`Move` leaves a label out only when the plot has no room left for it, and then the same
labels `Hide` would leave out go first. On bar charts `Move` acts as `Hide`, because a label
moved along the value axis would cover the end of its bar.

`ValueLabelColor := TValueLabelColor.Series` draws each label in the color of its series
instead of the text color; the white box stays. A series color too light to read, such as
the palette orange, is darkened in the same hue until it reaches the style's
`ValueLabelMinimumContrast`, 3 to 1 by default. For a line chart with several series,
label the ends of the lines, move them apart and color them like their line, the way
Datawrapper does:

```pascal
Plot.ValueLabels := TValueLabelMode.FirstAndLast;
Plot.ValueLabelOverlap := TValueLabelOverlap.Move;
Plot.ValueLabelColor := TValueLabelColor.Series;
```

Set the gap between a label and its point, and where a bar label sits, in the same place:

```pascal
Plot.ValueLabelDistance := 8;                               // gap to the point, in pixels (default 4)
Plot.BarValueLabelPosition := TBarValueLabelPosition.Inside; // Auto (default), Inside, Outside
```

`Inside` puts a bar label just inside the end of its bar, or past the end when the bar is
too short to hold it.

Pie and donut segments label themselves, "Fossil (70%)" by default. When the legend already
names the categories, show the share alone:

```pascal
Plot.SegmentLabels := TSegmentLabelMode.Percentage;  // CategoryAndPercentage, Percentage, Category, None
Plot.SegmentLabelDecimals := 1;                      // 70.4%; whole percents by default
```

Where two segment labels would collide, the larger segment keeps its label.

To put the labels beside the circle instead, each joined to its segment by a line in the
segment's color:

```pascal
Plot.SegmentLabelPosition := TSegmentLabelPosition.Outside;  // Inside by default
```

The circle shrinks to make room for the labels. Labels that would overlap are moved apart
instead of dropped; only when a side of the circle is full do the smallest segments lose
theirs.

Labels sit on an opaque white box by default. The box color is part of the style, and a
transparent one puts the text straight on the ink:

```pascal
var Style := Plot.Style;
Style.LabelBackgroundColor := TAlphaColors.Null;  // no box; ChartLabelBackground restores it
Plot.Style := Style;
```

A segment label then keeps the style's text color while it reaches `MinimumTextContrast`
against its own wedge (4.5 by default, the WCAG AA level), and only below that takes
whichever of the text color and white reads better. Set it to 3 to keep dark text on
mid-tone wedges, or to 1 to never switch. Value labels and text annotations use the same
box color; the hover tooltip always keeps its white box.

The legend appears once it has two entries. To draw it for a single named series as well,
set `Plot.LegendForSingleItem := True`.

A legend entry shows the series name, or the category of a pie or donut. It can show the
value and the share of the total as well:

```pascal
Plot.LegendLabels := TLegendLabelMode.NameAndPercentage;  // "Wind (30%)"; Name by default
Plot.LegendLabelDecimals := 1;                            // 30.4%; whole percents by default
```

The other modes are `Value`, `Percentage`, `NameAndValue`, `ValueAndName`, `PercentageAndName`
and `NameValueAndPercentage`. A series entry takes the sum of the series' values, a pie or
donut entry the value of its category, and the share is taken of the chart's total. Values
follow the locale, thousand separator and decimals of `YAxis`.

To argue one point while still showing context, mute everything except one series:

```pascal
Plot.HighlightedSeriesIndex := 4;
```

![Series highlighting](docs/images/series-highlighting.png)

A series with an explicitly set colour keeps it, so a deliberate choice always survives.

Series and categories without a colour of their own cycle through six editorial colours. A
pie of eleven transport modes would repeat five of them, so give the style a longer palette:

```pascal
var Style := Plot.Style;
Style.Palette := [ChartBlue, ChartOrange, ChartDarkRed, ChartGreen, ...];  // empty = the six defaults
Plot.Style := Style;
```

The legend, the hover highlight and the segment label contrast all follow it.

## Axes

```pascal
var YAxis := Plot.YAxis;
YAxis.MinValue := 0;                             // NaN for automatic
YAxis.MaxOffset := 10;                           // 10 above the automatic maximum
YAxis.EndOnTick := True;                         // end on a break, past the last value
YAxis.Breaks := [0, 50, 100];                    // empty for automatic
YAxis.BreakLabels := ['none', 'half', 'all'];    // one label per break; empty to format the breaks
YAxis.UseThousandSeparator := True;              // 40,000 instead of 40000
YAxis.Decimals := 1;                             // 40,000.0; AutomaticDecimals to trim
YAxis.LabelSuffix := '%';
YAxis.SuffixOnLastOnly := True;                  // the unit on the last label only
YAxis.LocaleName := 'nl-NL';                     // 40.000 for a Dutch audience
YAxis.Scale := TAxisScaleKind.Logarithmic;
Plot.YAxis := YAxis;

var XAxis := Plot.XAxis;
XAxis.DateMode := TAxisDateMode.Auto;            // days, months, quarters or years
XAxis.CategoryLabelLayout := TCategoryLabelLayout.Staggered;
Plot.XAxis := XAxis;
```

Numbers use the invariant convention unless you set `LocaleName`, so test output is
reproducible.

The automatic range ends where the data ends, plus 4% headroom, and bars always start at
zero. `MinOffset` and `MaxOffset` move those ends by a fixed amount in data units: on a
range of 0 to 100, offsets of -10 and 10 give -10 to 110. `StartOnTick` and `EndOnTick`
move an automatic end out to the next break, so the axis starts and ends on a labelled
gridline instead of just past or before the data. They apply to the value axis and to a
continuous X axis, and an end you set with `MinValue` or `MaxValue` ignores them.

The value axis aims for five automatic breaks, fewer when the plot is too low (or, for a
horizontal bar chart, too narrow) for their labels: it picks the largest count whose labels
keep 5 pixels between them, but never one that leaves a single break. Breaks that still sit
too close together, such as manual or logarithmic ones, keep their gridlines and label every
second, third or later break instead, on round values, and the first and last break where
the pattern allows.

`Decimals` is `AutomaticDecimals` by default, which keeps up to ten decimals and drops the
trailing zeros, so `5.0` reads as `5`. Set it to a count and every number that axis
formats gets exactly that many, padded where the value has fewer: break labels, value
labels and the tooltip. `0` rounds to whole numbers. Percentages, on the proportions axis
and on pie and donut segments, stay whole until you set it, and then follow it too.

Tooltips and value labels format their values with the value axis' `Decimals`,
`UseThousandSeparator` and `LocaleName`, so they read as the same number the axis beside
them shows.

A category label that will not fit beside its neighbour is dropped, so a crowded axis
thins itself out instead of printing on top of itself. `CategoryLabelLayout` set to
`Staggered` gives that axis a second row to try first. Ten country names on a 640 px axis
leave every neighbouring pair overlapping, so only every other one survives:

```
Netherlands  France     Italy
```

Staggered, the names it had to drop go on the row below, each still centred under its own
bar, and all ten fit:

```
Netherlands  France     Italy
       Belgium    Germany
```

A label that fits neither row is still dropped. The second row costs a line of plot
height, reserved whenever you ask for the layout, so the plot does not jump about as the
data or the window changes. Staggering applies to the bottom axis of a vertical chart; a
horizontal chart already gives each label its own line down the left edge, and ignores it.

For a horizontal chart the value axis is still `YAxis`. The orientation swaps where the axes
are drawn, not what they mean.

## Annotations and context

```pascal
Plot.AddTextAnnotation(5, 72.5, '+17.3 years', ChartDarkRed, TTextAlignH.Center);
Plot.AddHorizontalLine(80, ChartLightGrey, True);
Plot.AddHorizontalRangeOverlay(78, 80, TAlphaColor($30990000));
Plot.AddArrow(1990, 60, 1995, 45);
```

A range band takes its bounds from data instead of the axis, for confidence intervals,
forecast ranges or a real spread:

```pascal
const Band = Plot.AddRangeBandSeries('Male to female', Years, Men, Women);
Band.Color := TAlphaColor($3013A0C1);
```

## Interaction

Both controls hit-test the chart on mouse move, highlight the nearest data point and draw a
tooltip. Tooltips are on by default.

```pascal
Chart.ShowTooltips := True;
Chart.OnDataPointHover := HandleHover;

procedure TFormMain.HandleHover(Sender: TObject; const Info: TChartHitInfo);
begin
  if Info.HasHit then
    Caption := Format('%s: %s', [Info.CategoryLabel,
                                 TAxisScale.FormatValue(Info.Value, False)]);
end;
```

The tooltip text takes the footer's size, `Style.CaptionFontSize`. Set
`Style.TooltipFontSize` to give it a size of its own.

By default the tooltip shows the series name and `category: value`. On a line, area or
scatter chart the category is the point's X value, formatted like the X axis, and on a date
axis it is the point's date, as precise as your data: `15 Mar 2024` for daily data on an
axis labelled by month, `Mar 2024` for monthly data. `TooltipFormat` sets
your own text, with `{Series}`, `{Category}`, `{Value}` and `{Percentage}`, and `\n` for a
new line, so it also works from the Object Inspector:

```pascal
Chart.TooltipFormat := '{Category}\n{Value} ({Percentage}%)';
```

`{Value}` is formatted like the value axis. `{Percentage}` is the share of the total on a
pie or donut and of the stack on a stacked bar, with the decimals of `SegmentLabelDecimals`,
and empty on other charts. Placeholders match in any letter case; anything else, an unknown
placeholder included, is shown as typed.

For full control, `OnTooltipText` hands you the hovered point and the text about to be
shown. Assign `Text` to replace it, or empty it to show no box:

```pascal
Chart.OnTooltipText := ChartTooltipText;

procedure TFormMain.ChartTooltipText(Sender: TObject; const Info: TChartHitInfo;
                                     var Text: string);
begin
  if Info.PointIndex = 0 then
    Text := Format('%s%sThe first year we measured', [Text, sLineBreak]);
end;
```

`SaveToPng` never draws a tooltip, so an export is always clean.

## Drawing your own additions

`OnAfterRender` fires right after the chart is drawn, with the canvas it was drawn on and a
layout that says where everything ended up: the plot area, and every data point with its
anchor and shape (for a pie or donut, the circle's center and radii as well). This marks the
highest point:

```pascal
Chart.OnAfterRender := ChartAfterRender;

procedure TFormMain.ChartAfterRender(Sender: TObject; const Canvas: IChartCanvas;
                                     const Layout: TChartRenderLayout);
begin
  if Length(Layout.DataPoints) = 0 then
    Exit;

  var Highest := Layout.DataPoints[0];
  for var DataPoint in Layout.DataPoints do
  begin
    if DataPoint.Info.Value > Highest.Info.Value then
      Highest := DataPoint;
  end;

  Canvas.FillCircle(Highest.Info.AnchorX, Highest.Info.AnchorY, 6, ChartDarkRed);
end;
```

What the handler draws is part of the rendered image, so it also ends up in `SaveToPng`. It is
drawn once per render, not on every repaint. Draw only: changing the plot from the handler
renders the chart again, which fires the handler again.

For a place that is not a data point, `Layout.Coordinates` turns a data coordinate into a
pixel exactly as the chart did, logarithmic and horizontal axes included. X and Y are the
ones annotations use: the category index or X value, and the value.

```pascal
const Target = Layout.Coordinates.PointAt(2020, 82);  // 82 years, in 2020
Canvas.FillCircle(Target.X, Target.Y, 5, ChartDarkRed);
```

A plot with no series fires the event too, with an empty plot area and no data points, which
leaves room for a message of your own. `TChartPainter.View` has the same event, and
`TChartRenderer.Render` has an overload that returns the layout when you render yourself.

## Painting on your own canvas

`TChart4D` is not the only way to put a plot on screen. When you already have a canvas, say a
`TPaintBox` in an existing viewer, a `TChartPainter` paints any `TChartPlot` onto it with the
same back buffer, hover highlight and tooltip the control uses.

```pascal
uses
  Chart4D.Plot,
  Chart4D.VCL;

FPlot := TChartPlot.Create;
FPainter := TChartPainter.Create(FPlot);
FPainter.View.OnRepaintRequest := PainterRepaintRequest;

procedure TFormViewer.PaintBoxPaint(Sender: TObject);
begin
  FPainter.Paint(PaintBox.Canvas, PaintBox.Width, PaintBox.Height);
end;

procedure TFormViewer.PaintBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  FPainter.MouseMove(X, Y);
end;

procedure TFormViewer.PaintBoxMouseLeave(Sender: TObject);
begin
  FPainter.MouseLeave;
end;

procedure TFormViewer.PainterRepaintRequest(Sender: TObject);
begin
  PaintBox.Invalidate;
end;
```

When the chart shares the canvas with other content, paint it into a rectangle instead. It is
laid out for that rectangle's size, and nothing is drawn outside it. `MouseMove` then still
takes canvas coordinates; a position outside the rectangle counts as leaving the chart.

```pascal
FPainter.Paint(PaintBox.Canvas, TRect.Create(200, 0, PaintBox.Width, PaintBox.Height));
```

The painter does not own the plot: free the painter first, then the plot. It takes over
`Plot.OnChanged` so that every change repaints. `FPainter.View` also carries `ShowTooltips`,
`TooltipFormat`, `OnDataPointHover` and `OnTooltipText`. In FireMonkey, `Chart4D.FMX` has a
`TChartPainter` with the same shape; call its `Paint` from `OnPaint`, passing the `ARect` it
receives, and map `OnRepaintRequest` to `Repaint`.

## Export

```pascal
Chart.SaveToPng('chart.png');            // 640x450 by default
Chart.SaveToPng('large.png', 1280, 900);
```

The publication footer is part of the export: the source text on the left, an optional logo on
the right, separated from the chart by a full-width rule.

```pascal
Plot.Source := 'Source: World Bank';
Plot.LogoFilePath := 'logo.png';
```

The logo is scaled to fit the footer height and aligned right. Both demos set it to
`assets\chart4d-mark-64.png`, so you can see what it looks like without wiring anything up.

### SVG

An SVG stays sharp at any size and keeps its text selectable, which suits a chart in a web
page. Both controls write one the way they write a PNG:

```pascal
Chart.SaveToSvg('chart.svg');            // 640x450 by default
```

On a server there is no control and no VCL or FMX. `TChartSvgExport` in `Chart4D.Svg` renders
a `TChartPlot` with the RTL alone, so it also runs on Linux:

```pascal
uses
  Chart4D.Plot,
  Chart4D.Svg;

const SvgExport = TChartSvgExport.Create(Plot);
try
  Response.Content := SvgExport.ToSvg(800, 500);   // an <svg> element to put in a page
  SvgExport.SaveToFile('chart.svg');               // or a standalone .svg file
finally
  SvgExport.Free;
end;
```

`ToSvg` returns the `<svg>` element with a `viewBox`, ready to scale with CSS. `SaveToFile` and
`SaveToStream` put an XML declaration in front of it and write UTF-8.

What is in the SVG:

- **Text as text.** Every label is a `<text>` element in the chart's font, with Arial,
  Helvetica and `sans-serif` behind it as fallbacks.
- **Parts you can restyle.** Every part of the chart is a `<g>` with its own class, in
  drawing order: `chart4d-background`, `chart4d-title`, `chart4d-subtitle`, `chart4d-legend`,
  `chart4d-axis-y` and `chart4d-axis-x` (the labels down the side and along the bottom, so on a
  horizontal bar chart the values are `chart4d-axis-x`), `chart4d-range-overlays`,
  `chart4d-grid`, `chart4d-baseline`, `chart4d-plot` (the series; on a pie or donut also
  `chart4d-segment-labels` and `chart4d-donut-center`), `chart4d-value-labels`,
  `chart4d-annotations` and `chart4d-source` (the footer). Whatever all elements of a part share,
  such as the size and colour of the axis labels or the colour of the gridlines, is set once on
  its group, so one CSS rule changes it:

  ```css
  .chart4d-grid { display: none; }
  .chart4d-axis-x, .chart4d-axis-y { font-family: Georgia, serif; font-size: 16px; fill: #555555; }
  ```

  The layout is not measured again: a wider font can make labels touch.
- **Tooltips.** Every data point has an invisible hit area with a `<title>` that holds its
  tooltip text, which a browser shows on hover. `TooltipFormat` and `OnTooltipText` work as on
  screen, and `ShowTooltips := False` leaves the hit areas out. They sit at the end of
  `chart4d-plot`, in a `<g class="chart4d-series" data-series="0">` per series, so your own CSS
  or script can find them.
- **Accessibility.** The `<svg>` has `role="img"` and `aria-labelledby` pointing at a `<title>`
  (the chart title) and a `<desc>`. The description is generated from the plot, for example
  "Line chart with 2 series: Netherlands and Belgium. X values from 1960 to 2020. Values from
  69.7 to 81.4.", or set your own with `Description`. Every export gets its own ids, so two
  charts on one page never clash; set `IdPrefix` for output that is the same every time.
- **Your own drawing.** `OnAfterRender` draws on the SVG canvas, so what it draws is in the file.
- **The logo** is embedded as a PNG data URI, so the file stands on its own.

The `role`, `aria-*` and `data-*` attributes are not part of SVG 1.1. They are valid in HTML,
where the SVG is meant to go, and SVG 2 has them as well.

Without a font engine on the server, Chart4D measures text with a built-in table of Arial's
character widths and glyph heights, measured with GDI+ on Windows. The layout is therefore the
same as in the PNG, down to the value axis of a low chart, which labels the same breaks. A browser that draws the text in another font can come out a little wider or narrower;
labels stay anchored where they belong, since centred and right-aligned text is anchored in
the SVG itself.

Do your pages use another font? Generate a table for it on a Windows machine that has the font
installed, with `Tools\SvgMetrics`:

```bat
SvgMetrics -font "Segoe UI" -unit MyApp.SegoeUIMetrics -class TSegoeUIMetrics -output MyApp.SegoeUIMetrics.pas
```

Add the generated unit to your project, set the chart's font and give the export a measurer over
that table:

```pascal
var Style := Plot.Style;
Style.FontName := 'Segoe UI';
Plot.Style := Style;

SvgExport.TextMeasurer := TSvgTableTextMeasurer.Create(TSegoeUIMetrics.Metrics);
```

`TextMeasurer` takes any `ISvgTextMeasurer` (`Chart4D.Svg.TextMeasurer.Interfaces`), so a server
that has a font engine of its own can measure with the real font instead.

`Tools\SvgExport` writes every example of the demo catalogue as an SVG, through
`TChartSvgExport` only.

## Style

`TChartStyle.Default` holds the editorial style: Helvetica, or Arial on Windows, a 28 pixel
bold title, a 22 pixel subtitle, 18 pixel legend and axis text in `#222222`, gridlines on the
value axis only in `#CBCBCB`, and no axis titles, ticks or axis lines. Sizes are pixels at the
640x450 reference size and scale with `ScaleFactor`.

```pascal
var Style := Plot.Style;
Style.TitleFontSize := 32;
Style.ShowGridlines := False;
Style.ScaleFactor := 2.0;
Plot.Style := Style;
```

The title and the subtitle start at the left margin. Each can be centred or moved to the
right margin on its own:

```pascal
Plot.TitleAlignment := TTextAlignH.Center;  // Left, Center, Right
Plot.SubtitleAlignment := TTextAlignH.Right;
```

The chart keeps 16 pixels free along every edge. `Style.Padding` sets that room per side,
and 0 lets the chart run up to the edge, which helps when several charts sit side by side:

```pascal
var Style := Plot.Style;
Style.Padding := TChartPadding.Uniform(4);  // all four sides
Style.Padding.Bottom := 0;                  // or one side on its own
Plot.Style := Style;
```

Value label boxes, bars and pie or donut segments have no border by default. Give one a
width to draw it:

```pascal
var Style := Plot.Style;
Style.ValueLabelBorderWidth := 1;  // around every value and segment label box, ChartTextDark by default
Style.MarkBorderWidth := 2;        // around every bar and segment, white by default
Style.MarkBorderColor := TAlphaColors.Black;
Plot.Style := Style;
```

A bar's border lies inside the bar, so the bar keeps its size, and two stacked segments
share one border-wide seam. A segment's border runs along its outline, so on the default
white background a white border reads as a gap between the segments.

A hovered bar, stacked segment, histogram bin or pie or donut segment can take a border
instead of the highlight dot. `Style.HoverBorderWidth := 2;` draws it along the same outline
as the mark border, in `HoverBorderColor` (`ChartTextDark` by default), in place of that
mark's own border; the fill keeps its color and the tooltip stays on top. Other kinds keep
the dot.

The palette:

```pascal
ChartBlue         = TAlphaColor($FF1380A1);
ChartOrange       = TAlphaColor($FFFAAB18);
ChartDarkRed      = TAlphaColor($FF990000);
ChartGreen        = TAlphaColor($FF588300);
ChartBaselineGrey = TAlphaColor($FF333333);
ChartLightGrey    = TAlphaColor($FFDDDDDD);
```

## Installation

Open the packages under `packages\RAD Studio 13.0\` or `packages\RAD Studio 12.0\`,
whichever matches your IDE, and build `Chart4D_R` for the core, then `Chart4D_VCL_R` or
`Chart4D_FMX_R` for the framework you use.

To get `TChart4D` on the component palette, install `Chart4D_VCL_D` or `Chart4D_FMX_D` as
well: right-click the project and choose Install. Both appear on a palette page named
Chart4D. Add `packages\dcp\Win32\Release` to the library path so your own projects find the
compiled units.

Running the IDE as a 64-bit process? Build the runtime and design packages for Win64x
first, which is what `Build.bat` does when your Delphi has that platform, and install the
design packages from there with Windows 64-bit (Modern) and Release active in the Project
Manager.

The Win64x packages are written to `$(BDSCOMMONDIR)\Bpl\Win64x` (for Delphi 13,
`C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64x`), a separate folder from the
Win32 ones. The 64-bit IDE does not search that folder, so add it to your user `PATH` and
restart the IDE; otherwise the design package cannot find its runtime packages. Also add
`packages\dcp\Win64x\Release` to the Win64x library path.

Or skip the packages and add `Source\` plus `Source\VCL\` or `Source\FMX\` to your project
search path, then create the control in code.

### In the designer

Drop a `TChart4D` on a form and the Object Inspector carries the settings that hold a
single value: `Kind`, `Title`, `Subtitle`, `TitleAlignment`, `SubtitleAlignment`, `Source`,
`Orientation`, `StackMode`, `LegendPosition`, `LegendReversed`, `LegendForSingleItem`,
`ValueLabels`, `ValueLabelOverlap`, `ValueLabelSpacing`, `ValueLabelColor`, `ValueLabelDistance`,
`BarValueLabelPosition`, `HighlightedSeriesIndex`, `DonutCenterText`, `ShowTooltips` and
`TooltipFormat`. Each one mirrors the property of the same name on `Plot`, or, for the two
tooltip settings, on the control's `TChartView`, so setting it in the designer and setting
it in code do the same thing.

Series, categories and annotations stay in code. They are lists rather than single values
and do not stream to a DFM, so a control with an empty plot draws a sample chart in the
designer instead: your title, your chart kind and your legend, with placeholder data, so
you can see the layout before the first line of code runs. The moment your own plot has a
series, the sample is gone.

### C++Builder

The control is written in Delphi and works from C++Builder as well. The three runtime
packages have **C/C++ Output file generation** set to *Generate all C++Builder files*
(`DCC_CBuilderOutput=All`), so every build of them also writes what a C++ project needs:

- headers (`.hpp`), one per unit, in `$(BDSCOMMONDIR)\hpp\<Platform>`
- import libraries (`.bpi`) and static libraries (`.lib`, `.a` for the classic Win64
  compiler) next to the `.dcp` files: in `$(BDSCOMMONDIR)\Dcp` for Win32 and in
  `$(BDSCOMMONDIR)\Dcp\Win64x` for Win64x

Both folders are on C++Builder's default include and library paths, so a C++ project finds
the headers and libraries without path changes. The Delphi compiler writes these files
itself, also on an installation without C++Builder, where they are simply not used.

To use the control from a C++ project:

1. Build `Chart4D_R` and `Chart4D_VCL_R` or `Chart4D_FMX_R` for the platform of the C++
   project. For the Windows 64-bit (Modern) toolchain, `bcc64x`, that is Win64x, which
   `Build.bat` builds on Delphi 13.
2. Add `NO_USING_NAMESPACE_CHART4D` to the conditional defines of the C++ project
   (Project > Options > C++ (Shared Options) > Conditional defines). Without it, `Vcl::`
   and `Fmx::` become ambiguous after the first Chart4D header; see below.
3. Drop a `TChart4D` from the palette on the form, or include `Chart4D.VCL.hpp` or
   `Chart4D.FMX.hpp` yourself and create the control in code. The header names the
   libraries to link: the `.bpi` import libraries when the project links with runtime
   packages, the static `.lib` libraries otherwise. With runtime packages the Chart4D BPLs
   must be findable when the application runs.
4. On Win64x, change the `#pragma link "Chart4D.VCL"` that the IDE adds to the form unit
   into `#pragma link "Chart4D.VCL.o"` (or `"Chart4D.FMX.o"`). The linker takes a last
   name part of three letters for a file extension, so without the `.o` it stops on
   *Could not locate the file 'Chart4D.VCL'*.

`Examples\CppBuilderVCL` and `Examples\CppBuilderFMX` are minimal projects that do exactly
this: a form with a `TChart4D` in its `.dfm` or `.fmx`, a bar chart filled in `FormCreate`,
linked statically. `Build.bat` builds both for Win64x when C++Builder is installed. The
Delphi 12 packages write the same files for Win32 and Win64, but no C++ project in this
repository is built with Delphi 12.

**Namespaces in the generated headers.** The unit `Chart4D.VCL` becomes the C++ namespace
`Chart4d::Vcl`. Inside it, `Vcl::Controls` is looked up in `Chart4d::Vcl` first, which
hides the VCL's own `Vcl` namespace. `Chart4D.VCL` and `Chart4D.FMX` therefore emit an
alias for each VCL or FMX namespace their header names:

```pascal
(*$HPPEMIT 'namespace Chart4d { namespace Vcl { namespace Controls = ::Vcl::Controls; } }'*)
```

Every generated header also ends with `using namespace Chart4d;`, after which `Vcl` and
`Fmx` each mean two namespaces and a later `Vcl::` or `Fmx::` is ambiguous. The define
`NO_USING_NAMESPACE_CHART4D` from step 2 switches that line off in every Chart4D header,
as the examples do in their project options. Each header still opens the namespace of its
own unit, so `TChart4D`, `TChartKind` and `TChartHitInfo` need no qualification.

An adapter that starts using a type from another VCL or FMX unit in its interface needs the
matching alias. The C++Builder examples fail to build when one is missing.

**Windows SDK headers.** C++Builder 13 compiles against the Microsoft Windows SDK headers,
which its installer patches and copies to `$(BDS)\include\windows\sdk`. When that step did
not run, every C++ build stops on `'windows.h' file not found`. To repair it, install the
Windows SDK 10.0.26100 in a build that `$(BDS)\bin\windows\patchsdk\sdk.versions` lists,
then run `installsdk.exe -r -v 37` from `$(BDS)\bin\windows\patchsdk` in a command prompt
opened as administrator.

## Demos

`Examples\VCL` and `Examples\FMX` both run every example in the catalogue, with the
explanation and the code that produces it beside the chart. They share
`Examples\Common\Chart4DDemo.Catalog.pas`, so the fragment on screen and the chart next to it
always come from the same source.

`Examples\CppBuilderVCL` and `Examples\CppBuilderFMX` put a `TChart4D` on a C++Builder form,
built with the Windows 64-bit (Modern) toolchain. See [C++Builder](#cbuilder).

Build them with `Build.bat` in the repository root. The script picks the newest installed
Delphi; set `CHART4D_STUDIO` to `23.0` or `37.0` to force Delphi 12 or Delphi 13.

All demo data is published World Bank World Development Indicators data. Two exceptions: the
electricity mix is Ember data via Our World in Data, and the temperature anomaly is HadCRUT5
from the Met Office Hadley Centre.

## Verification

`Build.bat` builds the three runtime packages and the two design-time ones, runs the DUnitX
suite for Win32 and Win64, and builds both demos. Everything compiles with zero warnings
and zero hints. On Delphi 13 with C++Builder installed it also builds the two C++Builder
examples against the Win64x packages.

Four console tools under `Tools\` go further:

| Tool | What it checks |
|---|---|
| `CoreCheck` | Every core unit compiles and every scenario renders |
| `VclCheck` | The GDI+ adapter renders, exports and reports hover, the design-time preview draws, and every published property survives a DFM round trip |
| `FmxCheck` | The same for FMX, plus every chart kind drawing real pixels |
| `SvgExport` | Every catalogue example exports as SVG through the RTL alone, with no VCL or FMX |

`FmxCheck` and `VclCheck` drive the control's own mouse handling, so the chain from a mouse
move through the hit test to the repaint is covered, not just the geometry behind it.

## Status

Version 1.4.1. See [SPEC.md](SPEC.md) for the design contract and
[CONTRIBUTING.md](CONTRIBUTING.md) for how to build, test and submit a change.

## License

Chart4D is released under the [MIT License](LICENSE).

Copyright (c) 2026 GDK Software

## Commercial Support

For companies we offer a support and maintenance contract, including sponsored development of
the features you need. Get in touch at
[gdksoftware.com/contact-us](https://gdksoftware.com/contact-us), or open an issue.

## About GDK Software

Chart4D is developed by [GDK Software](https://gdksoftware.com), a software company building
Delphi developer tools, MCP integrations, and enterprise Delphi applications.
