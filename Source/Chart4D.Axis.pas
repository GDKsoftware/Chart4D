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
unit Chart4D.Axis;

/// <summary>
/// Axis options, the "nice numbers" break/label algorithms, and the linear data-to-pixel
/// mapper shared by every chart kind.
/// </summary>

interface

uses
  System.Math,
  System.SysUtils,
  Chart4D.Consts,
  Chart4D.Types;

type
  /// <summary>
  /// Configuration of a single chart axis: manual or automatic range and breaks, and
  /// label formatting.
  /// </summary>
  TAxisOptions = record
    /// <summary>The manual minimum of the axis range, or <c>NaN</c> for automatic.</summary>
    MinValue: Double;
    /// <summary>The manual maximum of the axis range, or <c>NaN</c> for automatic.</summary>
    MaxValue: Double;
    /// <summary>
    /// The amount, in data units, added to the automatic minimum. Default 0; a negative
    /// offset lowers the minimum. Ignored when <c>MinValue</c> is set.
    /// </summary>
    MinOffset: Double;
    /// <summary>
    /// The amount, in data units, added to the automatic maximum. Default 0; a negative
    /// offset lowers the maximum. Ignored when <c>MaxValue</c> is set.
    /// </summary>
    MaxOffset: Double;
    /// <summary>
    /// Whether an automatic minimum is moved down to the nearest automatic break, so the
    /// first break lies at or below the first data point. Default <c>False</c>. Ignored
    /// when <c>MinValue</c> or <c>Breaks</c> is set, and on a date or logarithmic axis.
    /// </summary>
    StartOnTick: Boolean;
    /// <summary>
    /// Whether an automatic maximum is moved up to the nearest automatic break, so the
    /// last break lies at or beyond the last data point. Default <c>False</c>. Ignored
    /// when <c>MaxValue</c> or <c>Breaks</c> is set, and on a date or logarithmic axis.
    /// </summary>
    EndOnTick: Boolean;
    /// <summary>The manual break values, or empty for automatic (<c>TAxisScale.NiceBreaks</c>).</summary>
    Breaks: TArray<Double>;
    /// <summary>The manual break labels, or empty for automatic (<c>TAxisScale.BuildLabels</c>).</summary>
    BreakLabels: TArray<string>;
    /// <summary>Whether formatted values use a thousand separator.</summary>
    UseThousandSeparator: Boolean;
    /// <summary>
    /// The fixed number of decimals formatted values are shown with, or
    /// <c>AutomaticDecimals</c> (the default) to keep up to ten decimals and drop the
    /// trailing zeros. Counts above 15 are treated as 15.
    /// </summary>
    Decimals: Integer;
    /// <summary>A suffix appended to break labels, e.g. '%' or ' years'.</summary>
    LabelSuffix: string;
    /// <summary>Whether <c>LabelSuffix</c> is appended to the last break only, or to every break.</summary>
    SuffixOnLastOnly: Boolean;
    /// <summary>Whether the axis text is drawn.</summary>
    Visible: Boolean;
    /// <summary>
    /// How a crowded discrete category axis lays its labels out. Default
    /// <c>SingleRow</c>. Read from the X axis options, and applied only along the bottom of
    /// a vertical chart. A horizontal chart ignores it, since it stacks its labels one per
    /// bar down the left edge; so does a continuous or date X axis, whose breaks are spaced
    /// to fit by construction.
    /// </summary>
    CategoryLabelLayout: TCategoryLabelLayout;
    /// <summary>The scale the axis maps data through. Default <c>Linear</c>.</summary>
    Scale: TAxisScaleKind;
    /// <summary>The base of a <c>Logarithmic</c> scale. Default 10.</summary>
    LogBase: Double;
    /// <summary>The calendar granularity of a continuous X axis. Default <c>None</c>.</summary>
    DateMode: TAxisDateMode;
    /// <summary>The locale used to format values, or '' for the invariant convention.</summary>
    LocaleName: string;

    /// <summary>
    /// Returns the default axis options: automatic range and breaks, no offsets, ends
    /// not moved to a break, no thousand separator, no suffix, visible text, linear scale,
    /// no date mode, invariant formatting.
    /// </summary>
    class function Default: TAxisOptions; static;

    /// <summary>Whether <c>Scale</c> is <c>Logarithmic</c>.</summary>
    function IsLogarithmic: Boolean;
    /// <summary>Whether <c>DateMode</c> is anything other than <c>None</c>.</summary>
    function IsDateAxis: Boolean;
    /// <summary>Whether <c>MinValue</c> holds a manual minimum.</summary>
    function HasManualMin: Boolean;
    /// <summary>Whether <c>MaxValue</c> holds a manual maximum.</summary>
    function HasManualMax: Boolean;
    /// <summary>Whether <c>Breaks</c> holds manually supplied break values.</summary>
    function HasManualBreaks: Boolean;
    /// <summary>Whether <c>BreakLabels</c> holds manually supplied labels.</summary>
    function HasManualLabels: Boolean;
  end;

  /// <summary>
  /// A closed interval of data values, and the rules every axis applies to one: growing
  /// it to cover a set of values, shifting its automatic ends by the axis' offsets,
  /// replacing its ends with the axis' manual overrides, opening it up when it collapsed
  /// to a single value, and moving its ends out to a break.
  /// </summary>
  TValueRange = record
    /// <summary>The lower bound of the interval.</summary>
    Min: Double;
    /// <summary>The upper bound of the interval.</summary>
    Max: Double;

    /// <summary>Returns the interval <c>[Min, Max]</c>.</summary>
    class function Create(const Min, Max: Double): TValueRange; static;

    /// <summary>
    /// Returns the inverted-infinite interval that covers nothing, so that extending it
    /// with the first value yields exactly that value on both ends.
    /// </summary>
    class function Empty: TValueRange; static;

    /// <summary>Grows the interval so it covers <c>Value</c>.</summary>
    procedure Extend(const Value: Double); overload;
    /// <summary>Grows the interval so it covers every element of <c>Values</c>.</summary>
    procedure Extend(const Values: TArray<Double>); overload;

    /// <summary>The span from <c>Min</c> to <c>Max</c>.</summary>
    function Span: Double;

    /// <summary>
    /// Returns the interval with <c>Options.MinValue</c> and <c>Options.MaxValue</c>
    /// substituted for the matching end wherever they are not <c>NaN</c>. Raises
    /// <c>EChart4DException</c> when the resulting interval is reversed.
    /// </summary>
    function WithOverrides(const Options: TAxisOptions): TValueRange;

    /// <summary>
    /// Returns the interval with <c>Options.MinOffset</c> added to <c>Min</c> and
    /// <c>Options.MaxOffset</c> to <c>Max</c>, skipping each end the options set
    /// manually, which keeps its value until <c>WithOverrides</c> replaces it.
    /// </summary>
    function WithOffsets(const Options: TAxisOptions): TValueRange;

    /// <summary>
    /// Returns the interval with <c>Min</c> moved down to the nearest multiple of
    /// <c>Step</c> when <c>Options.StartOnTick</c> is set, and <c>Max</c> moved up to the
    /// nearest multiple when <c>Options.EndOnTick</c> is set. An end that already lies on
    /// a multiple, or that the options set manually, stays where it is.
    /// </summary>
    function ExtendedToTicks(const Step: Double; const Options: TAxisOptions): TValueRange;

    /// <summary>
    /// Returns the interval widened by one unit on each side when both ends are the same
    /// value, and unchanged otherwise. A collapsed interval has no scale to map through,
    /// so every axis opens it up the same way before mapping or picking breaks.
    /// </summary>
    function ExpandedIfDegenerate: TValueRange;
  end;

  /// <summary>
  /// The range an axis plots together with the automatic breaks drawn across it, as
  /// computed by <c>TAxisScale.NiceAxisRange</c>.
  /// </summary>
  TNiceAxisRange = record
    /// <summary>The plotted interval, widened to a break where the options ask for it.</summary>
    Range: TValueRange;
    /// <summary>The break values inside <c>Range</c>.</summary>
    Breaks: TArray<Double>;
  end;

  /// <summary>
  /// Computes "nice" axis breaks, formats axis values, and builds axis break labels.
  /// </summary>
  TAxisScale = class
  private const
    DayLabelPattern = 'd MMM';
    DayPointPattern = 'd MMM yyyy';

  private
    class function NiceStep(const MinValue, MaxValue: Double; const TargetCount: Integer): Double; static;
    class function NiceStepFromRaw(const RawStep: Double): Double; static;
    class function NiceFactor(const Normalized: Double): Double; static;
    class function CollectBreaks(const MinValue, MaxValue, Step: Double): TArray<Double>; static;
    class function BreakSpacing(const AxisRange: TNiceAxisRange; const AxisLength: Single): Single; static;

    class function DecimalPattern(const UseThousandSeparator: Boolean; const Decimals: Integer): string; static;
    class function FormatValueWithSettings(const Value: Double; const UseThousandSeparator: Boolean;
                                           const Decimals: Integer;
                                           const Settings: TFormatSettings): string; static;
    class function FormatWithOptions(const Value: Double; const Options: TAxisOptions;
                                     const Decimals: Integer): string; static;
    class function BuildDateLabels(const Breaks: TArray<Double>; const Options: TAxisOptions): TArray<string>; static;

    class procedure ValidatePositiveLogValue(const Value: Double); static;
    class function DayBreaks(const MinValue, MaxValue: Double): TArray<Double>; static;
    class function MonthBreaks(const MinValue, MaxValue: Double): TArray<Double>; static;
    class function QuarterBreaks(const MinValue, MaxValue: Double): TArray<Double>; static;
    class function YearBreaks(const MinValue, MaxValue: Double): TArray<Double>; static;
    class function SmallestCandidateAtLeast(const Candidates: TArray<Integer>; const Target: Double): Integer; static;
    class function FormatDate(const Value: Double; const Mode: TAxisDateMode;
                              const LocaleName, DayPattern: string): string; static;
    class function CoarsestDateModeOf(const Value: Double): TAxisDateMode; static;

  public
    /// <summary>
    /// Computes evenly spaced "nice" break values inside <c>[MinValue, MaxValue]</c>,
    /// aiming for approximately <c>TargetCount</c> breaks.
    /// </summary>
    class function NiceBreaks(const MinValue, MaxValue: Double;
                              const TargetCount: Integer = DefaultBreakTargetCount): TArray<Double>; static;

    /// <summary>
    /// Returns <c>Range</c>, opened up when degenerate, with the nice breaks
    /// <c>NiceBreaks</c> places inside it. When <c>Options.StartOnTick</c> or
    /// <c>Options.EndOnTick</c> is set, the matching automatic end first moves outward to
    /// the next multiple of the step chosen for the unwidened range, and the breaks keep
    /// that step, so the widening never changes the step and the outer break lands
    /// exactly on the moved end.
    /// </summary>
    class function NiceAxisRange(const Range: TValueRange; const Options: TAxisOptions;
                                 const TargetCount: Integer = DefaultBreakTargetCount): TNiceAxisRange; static;

    /// <summary>
    /// Returns the <c>TargetCount</c> to pass to <c>NiceAxisRange</c> for an axis
    /// <c>AxisLength</c> pixels long whose neighbouring breaks need <c>LabelPitch</c>
    /// pixels between them, so their labels do not touch: the largest target from
    /// <c>DefaultBreakTargetCount</c> down whose breaks lie at least that far apart. A
    /// target that would leave fewer than two breaks is never returned; when no target
    /// fits, the smallest one that still keeps two breaks is. A <c>LabelPitch</c> of 0 or
    /// less asks for no spacing and returns <c>DefaultBreakTargetCount</c>.
    /// </summary>
    class function FittingTargetCount(const Range: TValueRange; const Options: TAxisOptions;
                                      const AxisLength, LabelPitch: Single): Integer; static;

    /// <summary>
    /// Formats a value using an invariant decimal point, an optional thousand
    /// separator, and no trailing decimal zeros.
    /// </summary>
    class function FormatValue(const Value: Double;
                               const UseThousandSeparator: Boolean): string; overload; static;

    /// <summary>
    /// Formats a value exactly like the 2-argument overload, except that
    /// <c>Decimals</c> fixes the number of decimals shown, padding with zeros where the
    /// value has fewer. <c>AutomaticDecimals</c> gives the 2-argument overload's own
    /// trimmed output, 0 drops the decimal point altogether, and counts above 15 are
    /// treated as 15.
    /// </summary>
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const Decimals: Integer): string; overload; static;

    /// <summary>
    /// Formats a value exactly like the 2-argument overload, except through
    /// <c>TFormatSettings.Create(LocaleName)</c> instead of the invariant convention, so
    /// the decimal point, thousand separator and trimmed trailing zeros follow that
    /// locale's own rules.
    /// </summary>
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const LocaleName: string): string; overload; static;

    /// <summary>
    /// Formats a value through <c>LocaleName</c> like the 3-argument locale overload, and
    /// with the fixed decimal count of the 3-argument <c>Decimals</c> overload.
    /// </summary>
    class function FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                               const LocaleName: string; const Decimals: Integer): string; overload; static;

    /// <summary>
    /// Formats <c>Proportion</c>, a fraction between 0 and 1, as a percentage with a
    /// trailing '%', honoring <c>Options.LocaleName</c> and <c>Options.Decimals</c>.
    /// <c>AutomaticDecimals</c> means whole percents here rather than the trimmed
    /// decimals <c>FormatValue</c> gives, since a percentage carries its own precision.
    /// </summary>
    class function FormatPercentage(const Proportion: Double; const Options: TAxisOptions): string; static;

    /// <summary>
    /// Formats <c>Percentage</c>, a number of percents such as 45.5, exactly like
    /// <c>FormatPercentage</c> formats its number, but without the trailing '%'.
    /// </summary>
    class function FormatPercentageNumber(const Percentage: Double; const Options: TAxisOptions): string; static;

    /// <summary>
    /// Formats a value the way the axis labels it: through <c>Options.LocaleName</c> when
    /// set, with <c>Options.UseThousandSeparator</c> and <c>Options.Decimals</c>.
    /// </summary>
    class function FormatAxisValue(const Value: Double; const Options: TAxisOptions): string; static;

    /// <summary>
    /// Builds one label per break. <c>Options.BreakLabels</c> wins entirely when
    /// non-empty; otherwise, when <c>Options.DateMode &lt;&gt; TAxisDateMode.None</c>,
    /// every break is formatted with <c>FormatDateValue</c> using <c>Options.DateMode</c>
    /// as it is, which must therefore already be resolved (never <c>Auto</c>); otherwise every break is
    /// formatted with <c>FormatValue</c> (the locale overload when
    /// <c>Options.LocaleName &lt;&gt; ''</c>) at <c>Options.Decimals</c> decimals, and
    /// <c>Options.LabelSuffix</c> is appended per <c>Options.SuffixOnLastOnly</c>.
    /// </summary>
    class function BuildLabels(const Breaks: TArray<Double>;
                               const Options: TAxisOptions): TArray<string>; static;

    /// <summary>
    /// Returns <c>Power(LogBase, Exponent)</c> for every integer exponent from
    /// <c>Floor(LogN(LogBase, MinValue))</c> to <c>Ceil(LogN(LogBase, MaxValue))</c>
    /// inclusive. Raises <c>EChart4DException</c> when <c>LogBase &lt;= 1</c> or
    /// <c>MinValue &lt;= 0</c>.
    /// </summary>
    class function LogBreaks(const MinValue, MaxValue: Double;
                             const LogBase: Double = 10): TArray<Double>; static;

    /// <summary>
    /// Returns <c>Mode</c> unchanged unless it is <c>Auto</c>, in which case it picks a
    /// concrete mode from the span between <c>MinValue</c> and <c>MaxValue</c> in days.
    /// </summary>
    class function ResolveDateMode(const MinValue, MaxValue: Double;
                                   const Mode: TAxisDateMode): TAxisDateMode; static;

    /// <summary>
    /// Returns calendar-aligned breaks inside <c>[MinValue, MaxValue]</c> for the given,
    /// already-resolved <c>Mode</c> (never <c>Auto</c>).
    /// </summary>
    class function DateBreaks(const MinValue, MaxValue: Double;
                              const Mode: TAxisDateMode): TArray<Double>; static;

    /// <summary>
    /// Formats <c>Value</c> for the given, already-resolved <c>Mode</c> (never
    /// <c>Auto</c>), using the invariant convention when <c>LocaleName = ''</c>.
    /// </summary>
    class function FormatDateValue(const Value: Double; const Mode: TAxisDateMode;
                                   const LocaleName: string = ''): string; static;

    /// <summary>
    /// The mode a single data point's own date is shown at: the finer of
    /// <c>AxisMode</c>, already resolved, and the coarsest mode on whose calendar
    /// boundaries every one of <c>XValues</c> lies. Daily data on a month axis gives
    /// <c>Day</c>, monthly data on a year axis <c>Month</c>.
    /// </summary>
    class function PointDateMode(const XValues: TArray<Double>; const AxisMode: TAxisDateMode): TAxisDateMode; static;

    /// <summary>
    /// Formats a data point's date for the given, already-resolved <c>Mode</c>, exactly
    /// like <c>FormatDateValue</c> except that <c>Day</c> also shows the year, since a
    /// point's date is read on its own rather than along the axis.
    /// </summary>
    class function FormatDatePoint(const Value: Double; const Mode: TAxisDateMode;
                                   const LocaleName: string = ''): string; static;
  end;

  /// <summary>
  /// A linear mapping from a data value range to a pixel coordinate range, optionally
  /// inverted for screen Y coordinates.
  /// </summary>
  TLinearMapper = record
    /// <summary>The lower bound of the data range.</summary>
    DataMin: Double;
    /// <summary>The upper bound of the data range.</summary>
    DataMax: Double;
    /// <summary>The pixel coordinate that <c>DataMin</c> maps to when not inverted.</summary>
    PixelMin: Single;
    /// <summary>The pixel coordinate that <c>DataMax</c> maps to when not inverted.</summary>
    PixelMax: Single;
    /// <summary>When <c>True</c>, the pixel range is swapped (<c>DataMin</c> maps to <c>PixelMax</c>).</summary>
    Inverted: Boolean;

    /// <summary>
    /// Creates a mapper from <c>[DataMin, DataMax]</c> to <c>[PixelMin, PixelMax]</c>.
    /// </summary>
    class function Create(const DataMin, DataMax: Double;
                          const PixelMin, PixelMax: Single;
                          const Inverted: Boolean): TLinearMapper; static;

    /// <summary>
    /// Maps <c>Value</c> from the data range to the pixel range.
    /// </summary>
    function Map(const Value: Double): Single;
  end;

implementation

uses
  System.DateUtils;

class function TAxisOptions.Default: TAxisOptions;
begin
  Result.MinValue := NaN;
  Result.MaxValue := NaN;
  Result.MinOffset := 0;
  Result.MaxOffset := 0;
  Result.StartOnTick := False;
  Result.EndOnTick := False;
  Result.Breaks := [];
  Result.BreakLabels := [];
  Result.UseThousandSeparator := False;
  Result.Decimals := AutomaticDecimals;
  Result.LabelSuffix := '';
  Result.SuffixOnLastOnly := True;
  Result.Visible := True;
  Result.CategoryLabelLayout := TCategoryLabelLayout.SingleRow;
  Result.Scale := TAxisScaleKind.Linear;
  Result.LogBase := 10;
  Result.DateMode := TAxisDateMode.None;
  Result.LocaleName := '';
end;

function TAxisOptions.IsLogarithmic: Boolean;
begin
  Result := (Scale = TAxisScaleKind.Logarithmic);
end;

function TAxisOptions.IsDateAxis: Boolean;
begin
  Result := (DateMode <> TAxisDateMode.None);
end;

function TAxisOptions.HasManualMin: Boolean;
begin
  Result := not IsNaN(MinValue);
end;

function TAxisOptions.HasManualMax: Boolean;
begin
  Result := not IsNaN(MaxValue);
end;

function TAxisOptions.HasManualBreaks: Boolean;
begin
  Result := (Length(Breaks) > 0);
end;

function TAxisOptions.HasManualLabels: Boolean;
begin
  Result := (Length(BreakLabels) > 0);
end;

class function TValueRange.Create(const Min, Max: Double): TValueRange;
begin
  Result.Min := Min;
  Result.Max := Max;
end;

class function TValueRange.Empty: TValueRange;
begin
  Result := TValueRange.Create(Infinity, NegInfinity);
end;

procedure TValueRange.Extend(const Value: Double);
begin
  Min := System.Math.Min(Min, Value);
  Max := System.Math.Max(Max, Value);
end;

procedure TValueRange.Extend(const Values: TArray<Double>);
begin
  for var Value in Values do
  begin
    Extend(Value);
  end;
end;

function TValueRange.Span: Double;
begin
  Result := Max - Min;
end;

function TValueRange.WithOverrides(const Options: TAxisOptions): TValueRange;
begin
  Result := Self;
  if Options.HasManualMin then
    Result.Min := Options.MinValue;
  if Options.HasManualMax then
    Result.Max := Options.MaxValue;

  const IsReversed = (Result.Min > Result.Max);
  if IsReversed then
    raise EChart4DException.CreateFmt(SReversedAxisRange, [Result.Min, Result.Max]);
end;

function TValueRange.WithOffsets(const Options: TAxisOptions): TValueRange;
begin
  Result := Self;
  if not Options.HasManualMin then
    Result.Min := Min + Options.MinOffset;
  if not Options.HasManualMax then
    Result.Max := Max + Options.MaxOffset;
end;

function TValueRange.ExtendedToTicks(const Step: Double; const Options: TAxisOptions): TValueRange;
begin
  Result := Self;

  const Epsilon = 1E-9;
  const ShouldExtendMin = (Options.StartOnTick and not Options.HasManualMin);
  if ShouldExtendMin then
    Result.Min := Floor(Min / Step + Epsilon) * Step;

  const ShouldExtendMax = (Options.EndOnTick and not Options.HasManualMax);
  if ShouldExtendMax then
    Result.Max := Ceil(Max / Step - Epsilon) * Step;
end;

function TValueRange.ExpandedIfDegenerate: TValueRange;
begin
  Result := Self;

  const IsDegenerate = SameValue(Min, Max);
  if IsDegenerate then
  begin
    Result.Min := Min - 1;
    Result.Max := Max + 1;
  end;
end;

class function TAxisScale.NiceFactor(const Normalized: Double): Double;
begin
  if Normalized < 1.5 then
    Result := 1
  else if Normalized < 3 then
    Result := 2
  else if Normalized < 7 then
    Result := 5
  else
    Result := 10;
end;

class function TAxisScale.NiceStepFromRaw(const RawStep: Double): Double;
begin
  { The exponent is whole, so IntPower stays exact where Power goes through exp/ln, and
    Double(10) keeps Win64 off the Single overload, where 10 to the -1 would become
    0.100000001. }
  const Exponent = Floor(Log10(RawStep));
  const Magnitude = IntPower(Double(10), Exponent);
  const Normalized = RawStep / Magnitude;
  Result := NiceFactor(Normalized) * Magnitude;
end;

class function TAxisScale.NiceStep(const MinValue, MaxValue: Double; const TargetCount: Integer): Double;
begin
  const RawStep = (MaxValue - MinValue) / (TargetCount - 1);
  Result := NiceStepFromRaw(RawStep);
end;

class function TAxisScale.CollectBreaks(const MinValue, MaxValue, Step: Double): TArray<Double>;
begin
  const Epsilon = 1E-9;
  const FirstBreak = Ceil(MinValue / Step - Epsilon) * Step;
  const LastBreak = Floor(MaxValue / Step + Epsilon) * Step;
  const BreakCount = Round((LastBreak - FirstBreak) / Step) + 1;

  SetLength(Result, Max(BreakCount, 0));
  for var Index := 0 to High(Result) do
  begin
    Result[Index] := FirstBreak + Index * Step;
  end;
end;

class function TAxisScale.NiceBreaks(const MinValue, MaxValue: Double;
                                     const TargetCount: Integer = DefaultBreakTargetCount): TArray<Double>;
begin
  const Range = TValueRange.Create(MinValue, MaxValue).ExpandedIfDegenerate;

  const Step = NiceStep(Range.Min, Range.Max, TargetCount);
  Result := CollectBreaks(Range.Min, Range.Max, Step);
end;

class function TAxisScale.NiceAxisRange(const Range: TValueRange; const Options: TAxisOptions;
                                        const TargetCount: Integer = DefaultBreakTargetCount): TNiceAxisRange;
begin
  const OpenRange = Range.ExpandedIfDegenerate;
  const Step = NiceStep(OpenRange.Min, OpenRange.Max, TargetCount);

  Result.Range := OpenRange.ExtendedToTicks(Step, Options);
  Result.Breaks := CollectBreaks(Result.Range.Min, Result.Range.Max, Step);
end;

class function TAxisScale.FittingTargetCount(const Range: TValueRange; const Options: TAxisOptions;
                                             const AxisLength, LabelPitch: Single): Integer;
begin
  { One break gives an axis without a scale, so a target that leaves fewer than two is
    never taken, even when nothing else fits: the renderer then leaves out labels instead. }
  const MinimumBreakCount = 2;

  Result := DefaultBreakTargetCount;
  const HasNoPitch = (LabelPitch <= 0);
  if HasNoPitch then
    Exit;

  for var TargetCount := DefaultBreakTargetCount downto MinimumBreakCount do
  begin
    const Candidate = NiceAxisRange(Range, Options, TargetCount);
    const KeepsAScale = (Length(Candidate.Breaks) >= MinimumBreakCount);
    if not KeepsAScale then
      Exit;

    Result := TargetCount;
    const BreaksFit = (BreakSpacing(Candidate, AxisLength) >= LabelPitch);
    if BreaksFit then
      Exit;
  end;
end;

class function TAxisScale.BreakSpacing(const AxisRange: TNiceAxisRange; const AxisLength: Single): Single;
begin
  const Step = AxisRange.Breaks[1] - AxisRange.Breaks[0];
  Result := Step * AxisLength / AxisRange.Range.Span;
end;

class function TAxisScale.DecimalPattern(const UseThousandSeparator: Boolean; const Decimals: Integer): string;
begin
  { FormatFloat stops honoring digits past the 15 significant ones a Double carries, so a
    larger count would only pad the label with noise. }
  const MaximumDecimals = 15;

  var Pattern: string := '0';
  if UseThousandSeparator then
    Pattern := '#,##0';

  const IsAutomatic = (Decimals < 0);
  if IsAutomatic then
    Exit(Pattern + '.##########');

  const FixedDecimals = Min(Decimals, MaximumDecimals);
  if FixedDecimals = 0 then
    Exit(Pattern);

  Result := Pattern + '.' + StringOfChar('0', FixedDecimals);
end;

class function TAxisScale.FormatValueWithSettings(const Value: Double; const UseThousandSeparator: Boolean;
                                                  const Decimals: Integer;
                                                  const Settings: TFormatSettings): string;
begin
  Result := FormatFloat(DecimalPattern(UseThousandSeparator, Decimals), Value, Settings);
end;

class function TAxisScale.FormatValue(const Value: Double;
                                      const UseThousandSeparator: Boolean): string;
begin
  Result := FormatValue(Value, UseThousandSeparator, AutomaticDecimals);
end;

class function TAxisScale.FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                                      const Decimals: Integer): string;
begin
  Result := FormatValueWithSettings(Value, UseThousandSeparator, Decimals, TFormatSettings.Invariant);
end;

class function TAxisScale.FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                                      const LocaleName: string): string;
begin
  Result := FormatValue(Value, UseThousandSeparator, LocaleName, AutomaticDecimals);
end;

class function TAxisScale.FormatValue(const Value: Double; const UseThousandSeparator: Boolean;
                                      const LocaleName: string; const Decimals: Integer): string;
begin
  Result := FormatValueWithSettings(Value, UseThousandSeparator, Decimals, TFormatSettings.Create(LocaleName));
end;

class function TAxisScale.FormatWithOptions(const Value: Double; const Options: TAxisOptions;
                                            const Decimals: Integer): string;
begin
  if Options.LocaleName <> '' then
    Result := FormatValue(Value, Options.UseThousandSeparator, Options.LocaleName, Decimals)
  else
    Result := FormatValue(Value, Options.UseThousandSeparator, Decimals);
end;

class function TAxisScale.FormatPercentage(const Proportion: Double; const Options: TAxisOptions): string;
begin
  Result := FormatPercentageNumber(Proportion * 100, Options) + '%';
end;

class function TAxisScale.FormatPercentageNumber(const Percentage: Double; const Options: TAxisOptions): string;
begin
  var Decimals := Options.Decimals;
  const IsAutomatic = (Decimals < 0);
  if IsAutomatic then
    Decimals := 0;

  Result := FormatWithOptions(Percentage, Options, Decimals);
end;

class function TAxisScale.FormatAxisValue(const Value: Double; const Options: TAxisOptions): string;
begin
  Result := FormatWithOptions(Value, Options, Options.Decimals);
end;

class function TAxisScale.BuildDateLabels(const Breaks: TArray<Double>; const Options: TAxisOptions): TArray<string>;
begin
  SetLength(Result, Length(Breaks));
  for var Index := 0 to High(Breaks) do
  begin
    Result[Index] := FormatDateValue(Breaks[Index], Options.DateMode, Options.LocaleName);
  end;
end;

class function TAxisScale.BuildLabels(const Breaks: TArray<Double>;
                                      const Options: TAxisOptions): TArray<string>;
begin
  if Options.HasManualLabels then
    Exit(Options.BreakLabels);

  const IsDateAxis = Options.IsDateAxis and (Length(Breaks) > 0);
  if IsDateAxis then
    Exit(BuildDateLabels(Breaks, Options));

  SetLength(Result, Length(Breaks));
  for var Index := 0 to High(Breaks) do
  begin
    var BreakLabel := FormatAxisValue(Breaks[Index], Options);

    const IsLastBreak = (Index = High(Breaks));
    const AppendSuffix = (Options.LabelSuffix <> '') and (not Options.SuffixOnLastOnly or IsLastBreak);
    if AppendSuffix then
      BreakLabel := BreakLabel + Options.LabelSuffix;

    Result[Index] := BreakLabel;
  end;
end;

class procedure TAxisScale.ValidatePositiveLogValue(const Value: Double);
begin
  if Value <= 0 then
    raise EChart4DException.CreateFmt(SLogAxisRequiresPositiveValues, [Value]);
end;

class function TAxisScale.LogBreaks(const MinValue, MaxValue: Double;
                                    const LogBase: Double = 10): TArray<Double>;
begin
  const HasInvalidLogBase = (LogBase <= 1);
  if HasInvalidLogBase then
    raise EChart4DException.CreateFmt(SLogBaseMustExceedOne, [LogBase]);

  ValidatePositiveLogValue(MinValue);

  const Epsilon = 1E-9;
  const MinExponent: Integer = Floor(LogN(LogBase, MinValue) + Epsilon);
  const MaxExponent: Integer = Ceil(LogN(LogBase, MaxValue) - Epsilon);

  SetLength(Result, MaxExponent - MinExponent + 1);
  for var Index := 0 to High(Result) do
  begin
    Result[Index] := Power(LogBase, MinExponent + Index);
  end;
end;

class function TAxisScale.ResolveDateMode(const MinValue, MaxValue: Double;
                                          const Mode: TAxisDateMode): TAxisDateMode;
begin
  if Mode <> TAxisDateMode.Auto then
    Exit(Mode);

  const SpanDays = MaxValue - MinValue;
  if SpanDays <= 60 then
    Result := TAxisDateMode.Day
  else if SpanDays <= 730 then
    Result := TAxisDateMode.Month
  else if SpanDays <= 2920 then
    Result := TAxisDateMode.Quarter
  else
    Result := TAxisDateMode.Year;
end;

class function TAxisScale.SmallestCandidateAtLeast(const Candidates: TArray<Integer>; const Target: Double): Integer;
begin
  Result := Candidates[High(Candidates)];
  for var Candidate in Candidates do
  begin
    if Candidate >= Target then
      Exit(Candidate);
  end;
end;

class function TAxisScale.DayBreaks(const MinValue, MaxValue: Double): TArray<Double>;
begin
  const Candidates: TArray<Integer> = [1, 2, 5, 7, 14, 30];
  const SpanDays = MaxValue - MinValue;
  const StepDays = SmallestCandidateAtLeast(Candidates, SpanDays / 5);

  Result := [];
  var CurrentDay := Ceil(MinValue);
  while CurrentDay <= MaxValue do
  begin
    Result := Result + [Double(CurrentDay)];
    CurrentDay := CurrentDay + StepDays;
  end;
end;

class function TAxisScale.MonthBreaks(const MinValue, MaxValue: Double): TArray<Double>;
begin
  const Candidates: TArray<Integer> = [1, 2, 3, 6, 12];
  const SpanMonths = MonthsBetween(MaxValue, MinValue);
  const StepMonths = SmallestCandidateAtLeast(Candidates, SpanMonths / 5);

  var FirstMonthStart := EncodeDate(YearOf(MinValue), MonthOf(MinValue), 1);
  const IsBeforeMinValue = (FirstMonthStart < MinValue);
  if IsBeforeMinValue then
    FirstMonthStart := IncMonth(FirstMonthStart, 1);

  Result := [];
  var CurrentMonth := FirstMonthStart;
  while CurrentMonth <= MaxValue do
  begin
    Result := Result + [CurrentMonth];
    CurrentMonth := IncMonth(CurrentMonth, StepMonths);
  end;
end;

class function TAxisScale.QuarterBreaks(const MinValue, MaxValue: Double): TArray<Double>;
begin
  const Candidates: TArray<Integer> = [1, 2, 4, 8];
  const SpanQuarters = MonthsBetween(MaxValue, MinValue) / 3;
  const StepQuarters = SmallestCandidateAtLeast(Candidates, SpanQuarters / 5);

  const FirstQuarterMonth = ((MonthOf(MinValue) - 1) div 3) * 3 + 1;
  var FirstQuarterStart := EncodeDate(YearOf(MinValue), FirstQuarterMonth, 1);
  const IsBeforeMinValue = (FirstQuarterStart < MinValue);
  if IsBeforeMinValue then
    FirstQuarterStart := IncMonth(FirstQuarterStart, 3);

  Result := [];
  var CurrentQuarter := FirstQuarterStart;
  while CurrentQuarter <= MaxValue do
  begin
    Result := Result + [CurrentQuarter];
    CurrentQuarter := IncMonth(CurrentQuarter, 3 * StepQuarters);
  end;
end;

class function TAxisScale.YearBreaks(const MinValue, MaxValue: Double): TArray<Double>;
begin
  const RawStep = YearsBetween(MaxValue, MinValue) / 4;
  var StepYears := 1;
  if RawStep >= 1 then
    StepYears := Round(NiceStepFromRaw(RawStep));

  var FirstYear := YearOf(MinValue);
  var FirstYearStart := EncodeDate(FirstYear, 1, 1);
  const IsBeforeMinValue = (FirstYearStart < MinValue);
  if IsBeforeMinValue then
  begin
    Inc(FirstYear);
    FirstYearStart := EncodeDate(FirstYear, 1, 1);
  end;

  Result := [];
  var CurrentYear := FirstYear;
  var CurrentYearStart := FirstYearStart;
  while CurrentYearStart <= MaxValue do
  begin
    Result := Result + [CurrentYearStart];
    CurrentYear := CurrentYear + StepYears;
    CurrentYearStart := EncodeDate(CurrentYear, 1, 1);
  end;
end;

class function TAxisScale.DateBreaks(const MinValue, MaxValue: Double;
                                     const Mode: TAxisDateMode): TArray<Double>;
begin
  case Mode of
    TAxisDateMode.Day     : Result := DayBreaks(MinValue, MaxValue);
    TAxisDateMode.Month   : Result := MonthBreaks(MinValue, MaxValue);
    TAxisDateMode.Quarter : Result := QuarterBreaks(MinValue, MaxValue);
    TAxisDateMode.Year    : Result := YearBreaks(MinValue, MaxValue);
  else
    raise ENotSupportedException.CreateFmt('DateBreaks requires a resolved date mode, got %d', [Ord(Mode)]);
  end;
end;

class function TAxisScale.FormatDateValue(const Value: Double; const Mode: TAxisDateMode;
                                          const LocaleName: string = ''): string;
begin
  Result := FormatDate(Value, Mode, LocaleName, DayLabelPattern);
end;

class function TAxisScale.PointDateMode(const XValues: TArray<Double>; const AxisMode: TAxisDateMode): TAxisDateMode;
begin
  { TAxisDateMode lists the concrete modes from fine to coarse, so the finer of two is
    the one with the lower ordinal. }
  Result := AxisMode;
  for var XValue in XValues do
  begin
    const ValueMode = CoarsestDateModeOf(XValue);
    const IsFiner = (ValueMode < Result);
    if IsFiner then
      Result := ValueMode;
  end;
end;

class function TAxisScale.FormatDatePoint(const Value: Double; const Mode: TAxisDateMode;
                                          const LocaleName: string = ''): string;
begin
  Result := FormatDate(Value, Mode, LocaleName, DayPointPattern);
end;

class function TAxisScale.CoarsestDateModeOf(const Value: Double): TAxisDateMode;
begin
  const IsStartOfMonth = (Frac(Value) = 0) and (DayOf(Value) = 1);
  if not IsStartOfMonth then
    Exit(TAxisDateMode.Day);

  const Month = MonthOf(Value);
  const IsStartOfYear = (Month = 1);
  const IsStartOfQuarter = ((Month - 1) mod 3 = 0);
  if IsStartOfYear then
    Result := TAxisDateMode.Year
  else if IsStartOfQuarter then
    Result := TAxisDateMode.Quarter
  else
    Result := TAxisDateMode.Month;
end;

class function TAxisScale.FormatDate(const Value: Double; const Mode: TAxisDateMode;
                                     const LocaleName, DayPattern: string): string;
begin
  var Settings := TFormatSettings.Invariant;
  if LocaleName <> '' then
    Settings := TFormatSettings.Create(LocaleName);

  case Mode of
    TAxisDateMode.Day     : Result := FormatDateTime(DayPattern, Value, Settings);
    TAxisDateMode.Month   : Result := FormatDateTime('MMM yyyy', Value, Settings);
    TAxisDateMode.Quarter : Result := Format('Q%d %d', [(MonthOf(Value) - 1) div 3 + 1, YearOf(Value)]);
    TAxisDateMode.Year    : Result := FormatDateTime('yyyy', Value, Settings);
  else
    raise ENotSupportedException.CreateFmt('Formatting a date requires a resolved date mode, got %d', [Ord(Mode)]);
  end;
end;

class function TLinearMapper.Create(const DataMin, DataMax: Double;
                                    const PixelMin, PixelMax: Single;
                                    const Inverted: Boolean): TLinearMapper;
begin
  Result.DataMin := DataMin;
  Result.DataMax := DataMax;
  Result.PixelMin := PixelMin;
  Result.PixelMax := PixelMax;
  Result.Inverted := Inverted;
end;

function TLinearMapper.Map(const Value: Double): Single;
begin
  const HasZeroDataRange = SameValue(DataMax, DataMin);
  var Ratio: Double := 0;
  if not HasZeroDataRange then
    Ratio := (Value - DataMin) / (DataMax - DataMin);

  var RangeStart := PixelMin;
  var RangeEnd := PixelMax;
  if Inverted then
  begin
    RangeStart := PixelMax;
    RangeEnd := PixelMin;
  end;

  Result := RangeStart + Ratio * (RangeEnd - RangeStart);
end;

end.
