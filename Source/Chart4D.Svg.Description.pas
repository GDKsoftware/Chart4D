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
unit Chart4D.Svg.Description;

/// <summary>
/// The accessible name and description of a chart, for the <c>&lt;title&gt;</c> and
/// <c>&lt;desc&gt;</c> of its SVG: what a screen reader announces instead of the drawing.
/// </summary>

interface

uses
  Chart4D.Plot;

type
  /// <summary>
  /// Builds the text alternative of a plot from its own data, so a chart needs no extra
  /// writing to be accessible: the kind, the series or segments by name, the categories,
  /// and the range of the X and Y values, formatted the way the axes format them.
  /// </summary>
  TChartSvgDescription = class
  private
    class function KindName(const Plot: TChartPlot): string; static;
    class function SeriesSentence(const Plot: TChartPlot): string; static;
    class function SegmentSentence(const Plot: TChartPlot): string; static;
    class function CategorySentence(const Plot: TChartPlot): string; static;
    class function XRangeSentence(const Plot: TChartPlot): string; static;
    class function ValueRangeSentence(const Plot: TChartPlot): string; static;
    class function NamedSeries(const Plot: TChartPlot): TArray<string>; static;
    class function ListOf(const Names: TArray<string>): string; static;
    class function AsSentence(const Text: string): string; static;
    class function Values(const Plot: TChartPlot): TArray<Double>; static;
    class function XValues(const Plot: TChartPlot): TArray<Double>; static;
    class function TryGetRange(const Data: TArray<Double>; out Lowest, Highest: Double): Boolean; static;
    class function FormatXValue(const Plot: TChartPlot; const Value, Lowest, Highest: Double): string; static;

  public
    /// <summary>
    /// Returns the accessible name: the plot's title, or the name of its kind, such as
    /// <c>'Bar chart'</c>, when it has none.
    /// </summary>
    class function Title(const Plot: TChartPlot): string; static;
    /// <summary>
    /// Returns the description: the subtitle, then for example
    /// <c>'Line chart with 2 series: Netherlands and Belgium. 4 categories, from 1960 to
    /// 2020. Values from 69.7 to 81.4.'</c>, then the source credit.
    /// </summary>
    class function Describe(const Plot: TChartPlot): string; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Chart4D.Types,
  Chart4D.Axis,
  Chart4D.Series;

resourcestring
  SLineChart = 'Line chart';
  SBarChart = 'Bar chart';
  SGroupedBarChart = 'Grouped bar chart';
  SStackedBarChart = 'Stacked bar chart';
  SProportionalStackedBarChart = 'Stacked bar chart of proportions';
  SDumbbellChart = 'Dumbbell chart';
  SHistogram = 'Histogram';
  SAreaChart = 'Area chart';
  SScatterChart = 'Scatter chart';
  SDotPlot = 'Dot plot';
  SRangePlot = 'Range plot';
  SArrowPlot = 'Arrow plot';
  SPieChart = 'Pie chart';
  SDonutChart = 'Donut chart';
  SUnsupportedChartKind = 'Unsupported chart kind: %d';
  SSeriesSentence = '%s with %d series: %s.';
  SUnnamedSeriesSentence = '%s with %d series.';
  SSegmentSentence = '%s with %d segments: %s.';
  SCategorySentence = '%d categories, from %s to %s.';
  SSingleCategorySentence = '1 category: %s.';
  SXRangeSentence = 'X values from %s to %s.';
  SValueRangeSentence = 'Values from %s to %s.';
  SListLastSeparator = ' and ';

const
  ListSeparator = ', ';
  SentenceSeparator = ' ';
  SentenceEnds = ['.', '!', '?'];

class function TChartSvgDescription.Title(const Plot: TChartPlot): string;
begin
  Result := Plot.Title.Trim;
  if Result.IsEmpty then
    Result := KindName(Plot);
end;

class function TChartSvgDescription.Describe(const Plot: TChartPlot): string;
begin
  var Sentences: TArray<string> := [AsSentence(Plot.Subtitle)];

  const IsCircular = TChartKindTraits.IsCircular(Plot.Kind);
  if IsCircular then
    Sentences := Sentences + [SegmentSentence(Plot)]
  else
    Sentences := Sentences + [SeriesSentence(Plot), CategorySentence(Plot), XRangeSentence(Plot)];

  Sentences := Sentences + [ValueRangeSentence(Plot), AsSentence(Plot.Source)];

  var Written: TArray<string> := [];
  for var Sentence in Sentences do
  begin
    if not Sentence.IsEmpty then
      Written := Written + [Sentence];
  end;

  Result := string.Join(SentenceSeparator, Written);
end;

class function TChartSvgDescription.KindName(const Plot: TChartPlot): string;
begin
  case Plot.Kind of
    TChartKind.Line       : Result := SLineChart;
    TChartKind.Bar        : Result := SBarChart;
    TChartKind.GroupedBar : Result := SGroupedBarChart;
    TChartKind.StackedBar : Result := SStackedBarChart;
    TChartKind.Dumbbell   : Result := SDumbbellChart;
    TChartKind.Histogram  : Result := SHistogram;
    TChartKind.Area       : Result := SAreaChart;
    TChartKind.Scatter    : Result := SScatterChart;
    TChartKind.DotPlot    : Result := SDotPlot;
    TChartKind.Range      : Result := SRangePlot;
    TChartKind.Arrow      : Result := SArrowPlot;
    TChartKind.Pie        : Result := SPieChart;
    TChartKind.Donut      : Result := SDonutChart;
  else
    raise EChart4DException.CreateFmt(SUnsupportedChartKind, [Ord(Plot.Kind)]);
  end;

  const IsProportional = (Plot.Kind = TChartKind.StackedBar) and (Plot.StackMode = TStackMode.Proportions);
  if IsProportional then
    Result := SProportionalStackedBarChart;
end;

class function TChartSvgDescription.SeriesSentence(const Plot: TChartPlot): string;
begin
  const Names = NamedSeries(Plot);
  const HasNames = (Length(Names) > 0);
  if HasNames then
    Result := Format(SSeriesSentence, [KindName(Plot), Plot.Series.Count, ListOf(Names)])
  else
    Result := Format(SUnnamedSeriesSentence, [KindName(Plot), Plot.Series.Count]);
end;

class function TChartSvgDescription.SegmentSentence(const Plot: TChartPlot): string;
begin
  const Categories = Plot.Categories;
  Result := Format(SSegmentSentence, [KindName(Plot), Length(Categories), ListOf(Categories)]);
end;

class function TChartSvgDescription.CategorySentence(const Plot: TChartPlot): string;
begin
  const Categories = Plot.Categories;
  const UsesCategories = not TChartKindTraits.UsesContinuousX(Plot.Kind) and (Length(Categories) > 0);
  if not UsesCategories then
    Exit('');

  const HasOneCategory = (Length(Categories) = 1);
  if HasOneCategory then
    Exit(Format(SSingleCategorySentence, [Categories[0]]));

  Result := Format(SCategorySentence, [Length(Categories), Categories[0], Categories[High(Categories)]]);
end;

class function TChartSvgDescription.XRangeSentence(const Plot: TChartPlot): string;
begin
  if not TChartKindTraits.UsesContinuousX(Plot.Kind) then
    Exit('');

  var Lowest, Highest: Double;
  if not TryGetRange(XValues(Plot), Lowest, Highest) then
    Exit('');

  Result := Format(SXRangeSentence, [FormatXValue(Plot, Lowest, Lowest, Highest), FormatXValue(Plot, Highest, Lowest, Highest)]);
end;

class function TChartSvgDescription.ValueRangeSentence(const Plot: TChartPlot): string;
begin
  var Lowest, Highest: Double;
  if not TryGetRange(Values(Plot), Lowest, Highest) then
    Exit('');

  const YAxis = Plot.YAxis;
  Result := Format(SValueRangeSentence, [TAxisScale.FormatAxisValue(Lowest, YAxis), TAxisScale.FormatAxisValue(Highest, YAxis)]);
end;

class function TChartSvgDescription.NamedSeries(const Plot: TChartPlot): TArray<string>;
begin
  Result := [];
  for var Series in Plot.Series do
  begin
    const Name = Series.Name.Trim;
    if not Name.IsEmpty then
      Result := Result + [Name];
  end;
end;

class function TChartSvgDescription.ListOf(const Names: TArray<string>): string;
begin
  const HasSeveral = (Length(Names) > 1);
  if not HasSeveral then
    Exit(string.Join('', Names));

  const AllButLast = Copy(Names, 0, Length(Names) - 1);
  Result := Format('%s%s%s', [string.Join(ListSeparator, AllButLast), SListLastSeparator, Names[High(Names)]]);
end;

class function TChartSvgDescription.AsSentence(const Text: string): string;
begin
  Result := Text.Trim;
  if Result.IsEmpty then
    Exit;

  const EndsSentence = CharInSet(Result[High(Result)], SentenceEnds);
  if not EndsSentence then
    Result := Format('%s.', [Result]);
end;

class function TChartSvgDescription.Values(const Plot: TChartPlot): TArray<Double>;
begin
  Result := [];
  const ReadsEndValues = TChartKindTraits.HasEndValues(Plot.Kind);
  for var Series in Plot.Series do
  begin
    Result := Result + Series.Values;
    if ReadsEndValues or Series.IsRangeBand then
      Result := Result + Series.EndValues;
  end;
end;

class function TChartSvgDescription.XValues(const Plot: TChartPlot): TArray<Double>;
begin
  Result := [];
  for var Series in Plot.Series do
  begin
    Result := Result + Series.XValues;
  end;
end;

class function TChartSvgDescription.TryGetRange(const Data: TArray<Double>; out Lowest, Highest: Double): Boolean;
begin
  Lowest := NaN;
  Highest := NaN;
  Result := False;

  for var Value in Data do
  begin
    if IsNan(Value) then
      Continue;

    if not Result then
    begin
      Lowest := Value;
      Highest := Value;
      Result := True;
    end
    else
    begin
      Lowest := Min(Lowest, Value);
      Highest := Max(Highest, Value);
    end;
  end;
end;

class function TChartSvgDescription.FormatXValue(const Plot: TChartPlot; const Value, Lowest, Highest: Double): string;
begin
  const XAxis = Plot.XAxis;
  const IsDateAxis = (XAxis.DateMode <> TAxisDateMode.None);
  if not IsDateAxis then
    Exit(TAxisScale.FormatAxisValue(Value, XAxis));

  const Mode = TAxisScale.ResolveDateMode(Lowest, Highest, XAxis.DateMode);
  Result := TAxisScale.FormatDateValue(Value, Mode, XAxis.LocaleName);
end;

end.
