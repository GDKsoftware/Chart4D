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
unit Chart4D.Tooltip;

/// <summary>
/// Hit-testing against a chart's hit map and drawing of the in-chart hover tooltip
/// (highlight circle or hover border, plus text box), per the Chart4D editorial style.
/// </summary>

interface

uses
  System.Types,
  Chart4D.Axis,
  Chart4D.Canvas.Interfaces,
  Chart4D.Consts,
  Chart4D.Style,
  Chart4D.Types;

type
  /// <summary>
  /// Hit-tests a chart's hit map against a pointer position and draws the hover
  /// tooltip for the hit data point.
  /// </summary>
  TChartTooltip = class
  private const
    SeriesPlaceholder = '{Series}';
    CategoryPlaceholder = '{Category}';
    ValuePlaceholder = '{Value}';
    PercentagePlaceholder = '{Percentage}';
    LineBreakEscape = '\n';
    LineFeed = #10;

  private
    class function TargetContainsPoint(const Target: TChartHitTarget; const X, Y: Single;
                                       out Distance: Single): Boolean; static;
    class function NormalizeAngleDegrees(const Angle: Single): Single; static;
    class function SectorContainsAngle(const PointAngle, StartAngle, SweepAngle: Single): Boolean; static;

    class procedure DrawHighlight(const Canvas: IChartCanvas; const Style: TChartStyle;
                                  const Info: TChartHitInfo); static;
    class procedure DrawBarHoverBorder(const Canvas: IChartCanvas; const Style: TChartStyle;
                                       const Info: TChartHitInfo; const HoverBorderWidth: Single); static;
    class function FontSize(const Style: TChartStyle): Single; static;
    class function BuildLines(const Info: TChartHitInfo; const FormattedValue: string): TArray<string>; static;
    class function LabelledValue(const Caption, FormattedValue: string): string; static;
    class function PercentageText(const Info: TChartHitInfo; const ValueOptions: TAxisOptions;
                                  const PercentageDecimals: Integer): string; static;
    class function FillPlaceholders(const TooltipFormat: string; const Info: TChartHitInfo;
                                    const FormattedValue, FormattedPercentage: string): string; static;
    class function ReplacePlaceholder(const Text, Placeholder, Value: string): string; static;
    class function SplitLines(const Text: string): TArray<string>; static;
    class function MeasureLinesWidth(const Canvas: IChartCanvas; const Lines: TArray<string>;
                                     const TextStyle: TChartTextStyle): Single; static;
    class function ComputeBoxBounds(const Info: TChartHitInfo; const BoxWidth, BoxHeight: Single;
                                    const Width, Height, ScaleFactor: Single): TRectF; static;
    class procedure DrawBox(const Canvas: IChartCanvas; const Bounds: TRectF; const ScaleFactor: Single); static;
    class procedure DrawLines(const Canvas: IChartCanvas; const Lines: TArray<string>;
                              const TextStyle: TChartTextStyle; const Bounds: TRectF;
                              const Padding, LineHeight: Single); static;

  public
    /// <summary>
    /// Finds the hit target whose center/rectangle contains <c>(X, Y)</c> and is
    /// closest to it, and returns its data point information in <c>Info</c>. Returns
    /// <c>False</c>, with <c>Info.HasHit = False</c>, when no target contains the point.
    /// </summary>
    class function FindTarget(const HitMap: TArray<TChartHitTarget>;
                              const X, Y: Single; out Info: TChartHitInfo): Boolean; static;

    /// <summary>
    /// Returns the text of the tooltip for <c>Info</c>, its lines separated by
    /// <c>sLineBreak</c>. An empty <c>TooltipFormat</c> gives the default text: the series
    /// name on the first line and <c>'&lt;Category&gt;: &lt;Value&gt;'</c> on the second, or
    /// one line without the category when it is blank. Otherwise the text is
    /// <c>TooltipFormat</c> with <c>{Series}</c>, <c>{Category}</c>, <c>{Value}</c> and
    /// <c>{Percentage}</c> filled in, in any letter case, and every <c>\n</c> turned into a
    /// line break. <c>{Value}</c> is formatted through <c>ValueOptions</c>, as the value
    /// axis labels it. <c>{Percentage}</c> is the number of <c>Info.Percentage</c> without a
    /// '%' sign, with <c>PercentageDecimals</c> and the locale and thousand separator of
    /// <c>ValueOptions</c>, and empty for a point without a percentage. Any other text,
    /// an unknown placeholder included, stays as typed.
    /// </summary>
    class function BuildText(const Info: TChartHitInfo; const TooltipFormat: string;
                             const ValueOptions: TAxisOptions;
                             const PercentageDecimals: Integer): string; static;

    /// <summary>
    /// Draws the hover highlight of <c>Info</c>, as the second overload does, and a tooltip
    /// box with the default text of <c>BuildText</c>, clamped inside
    /// <c>[0, Width] x [0, Height]</c>.
    /// <c>LocaleName</c>, when non-empty, formats <c>Info.Value</c> with that locale instead
    /// of the invariant convention. <c>Decimals</c> fixes how many decimals that value is
    /// shown with, and defaults to <c>AutomaticDecimals</c>. <c>UseThousandSeparator</c>
    /// groups its digits, and defaults to <c>False</c>. The three together are the value
    /// axis' own formatting, and callers pass that axis' settings so a tooltip reads the
    /// way its axis does.
    /// </summary>
    class procedure Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                         const Info: TChartHitInfo;
                         const Width, Height: Single;
                         const LocaleName: string = '';
                         const Decimals: Integer = AutomaticDecimals;
                         const UseThousandSeparator: Boolean = False); overload; static;

    /// <summary>
    /// Draws the hover highlight of <c>Info</c> and a tooltip box over it with <c>Text</c>,
    /// one line per line of <c>Text</c>, clamped inside <c>[0, Width] x [0, Height]</c>. An
    /// empty <c>Text</c> draws the highlight only. The highlight is a circle at
    /// <c>Info</c>'s anchor, unless <c>Style.HoverBorderWidth</c> is above 0 and the point
    /// is a bar or a wedge: then it is a border of that width in
    /// <c>Style.HoverBorderColor</c> along the mark's outline, as <c>MarkBorderWidth</c>
    /// draws one, over the mark's own border.
    /// </summary>
    class procedure Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                         const Info: TChartHitInfo; const Text: string;
                         const Width, Height: Single); overload; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  System.UITypes,
  Chart4D.Borders;

class function TChartTooltip.NormalizeAngleDegrees(const Angle: Single): Single;
begin
  Result := Angle - 360 * Floor(Angle / 360);
end;

class function TChartTooltip.SectorContainsAngle(const PointAngle, StartAngle, SweepAngle: Single): Boolean;
begin
  const NormalizedPoint = NormalizeAngleDegrees(PointAngle);
  const NormalizedStart = NormalizeAngleDegrees(StartAngle);

  var RelativeAngle := NormalizedPoint - NormalizedStart;
  if RelativeAngle < 0 then
    RelativeAngle := RelativeAngle + 360;

  Result := (RelativeAngle < SweepAngle);
end;

class function TChartTooltip.TargetContainsPoint(const Target: TChartHitTarget; const X, Y: Single;
                                                  out Distance: Single): Boolean;
begin
  const Point = TPointF.Create(X, Y);

  if Target.IsSector then
  begin
    Distance := Point.Distance(Target.Center);
    const IsWithinRadii = (Distance >= Target.InnerRadius) and (Distance <= Target.OuterRadius);
    if not IsWithinRadii then
      Exit(False);

    const PointAngle = RadToDeg(ArcTan2(Y - Target.Center.Y, X - Target.Center.X));
    Exit(SectorContainsAngle(PointAngle, Target.StartAngle, Target.SweepAngle));
  end;

  const IsCircular = (Target.Radius > 0);

  if IsCircular then
  begin
    Distance := Point.Distance(Target.Center);
    Result := (Distance <= Target.Radius);
  end
  else
  begin
    const CenterX = (Target.Bounds.Left + Target.Bounds.Right) / 2;
    const CenterY = (Target.Bounds.Top + Target.Bounds.Bottom) / 2;
    Distance := Point.Distance(TPointF.Create(CenterX, CenterY));
    Result := Target.Bounds.Contains(Point);
  end;
end;

class function TChartTooltip.FindTarget(const HitMap: TArray<TChartHitTarget>;
                                        const X, Y: Single; out Info: TChartHitInfo): Boolean;
begin
  Info := Default(TChartHitInfo);
  Result := False;

  var BestDistance := Infinity;
  for var Target in HitMap do
  begin
    var Distance: Single;
    const IsHit = TargetContainsPoint(Target, X, Y, Distance);

    const IsCloserHit = IsHit and (Distance < BestDistance);
    if IsCloserHit then
    begin
      BestDistance := Distance;
      Info := Target.Info;
      Result := True;
    end;
  end;
end;

class procedure TChartTooltip.Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                                   const Info: TChartHitInfo;
                                   const Width, Height: Single;
                                   const LocaleName: string = '';
                                   const Decimals: Integer = AutomaticDecimals;
                                   const UseThousandSeparator: Boolean = False);
begin
  var ValueOptions := TAxisOptions.Default;
  ValueOptions.LocaleName := LocaleName;
  ValueOptions.Decimals := Decimals;
  ValueOptions.UseThousandSeparator := UseThousandSeparator;

  const Text = BuildText(Info, '', ValueOptions, AutomaticDecimals);
  Draw(Canvas, Style, Info, Text, Width, Height);
end;

class procedure TChartTooltip.Draw(const Canvas: IChartCanvas; const Style: TChartStyle;
                                   const Info: TChartHitInfo; const Text: string;
                                   const Width, Height: Single);
begin
  DrawHighlight(Canvas, Style, Info);

  const HasText = (Text <> '');
  if not HasText then
    Exit;

  const TextStyle = TChartTextStyle.Create(Style.FontName, FontSize(Style), False, Style.TextColor);
  const Lines = SplitLines(Text);
  const Padding = 8 * Style.ScaleFactor;
  const LineHeight = Canvas.MeasureText(LineHeightSampleText, TextStyle).Height;

  const BoxWidth = MeasureLinesWidth(Canvas, Lines, TextStyle) + (2 * Padding);
  const BoxHeight = (Length(Lines) * LineHeight) + (2 * Padding);
  const Bounds = ComputeBoxBounds(Info, BoxWidth, BoxHeight, Width, Height, Style.ScaleFactor);

  DrawBox(Canvas, Bounds, Style.ScaleFactor);
  DrawLines(Canvas, Lines, TextStyle, Bounds, Padding, LineHeight);
end;

class procedure TChartTooltip.DrawHighlight(const Canvas: IChartCanvas; const Style: TChartStyle;
                                            const Info: TChartHitInfo);
begin
  const HoverBorderWidth = Style.HoverBorderWidth * Style.ScaleFactor;
  const HasHoverBorder = (HoverBorderWidth > 0) and (Info.Shape <> TChartMarkShape.Point);
  if not HasHoverBorder then
  begin
    const HighlightRadius = 5 * Style.ScaleFactor;
    Canvas.FillCircle(Info.AnchorX, Info.AnchorY, HighlightRadius, Info.Color);
    Exit;
  end;

  case Info.Shape of
    TChartMarkShape.Bar   : DrawBarHoverBorder(Canvas, Style, Info, HoverBorderWidth);
    TChartMarkShape.Wedge : TChartBorderPainter.DrawSectorOutline(Canvas, Info.Sector, Style.HoverBorderColor,
                                                                  HoverBorderWidth);
  else
    raise ENotSupportedException.CreateFmt('A hover border needs a bar or a wedge, got mark shape %d',
                                           [Ord(Info.Shape)]);
  end;
end;

/// <summary>
/// Draws the hover border inside a bar. Where the bar's own border is wider, the part of it
/// the hover border does not cover is first painted in the bar's color, so the hover border
/// takes the place of that border instead of lying on top of it.
/// </summary>
class procedure TChartTooltip.DrawBarHoverBorder(const Canvas: IChartCanvas; const Style: TChartStyle;
                                                 const Info: TChartHitInfo; const HoverBorderWidth: Single);
begin
  const MarkBorderWidth = Style.MarkBorderWidth * Style.ScaleFactor;
  const IsMarkBorderWider = (MarkBorderWidth > HoverBorderWidth);
  if IsMarkBorderWider then
  begin
    const MarkBorderEdges = TChartBorderEdges.Uniform(MarkBorderWidth);
    TChartBorderPainter.DrawInside(Canvas, Info.Bounds, MarkBorderEdges, Info.Color);
  end;

  const HoverBorderEdges = TChartBorderEdges.Uniform(HoverBorderWidth);
  TChartBorderPainter.DrawInside(Canvas, Info.Bounds, HoverBorderEdges, Style.HoverBorderColor);
end;

class function TChartTooltip.FontSize(const Style: TChartStyle): Single;
begin
  const FollowsCaption = (Style.TooltipFontSize <= 0);
  if FollowsCaption then
    Result := Style.CaptionFontSize
  else
    Result := Style.TooltipFontSize;

  Result := Result * Style.ScaleFactor;
end;

class function TChartTooltip.BuildText(const Info: TChartHitInfo; const TooltipFormat: string;
                                       const ValueOptions: TAxisOptions;
                                       const PercentageDecimals: Integer): string;
begin
  const FormattedValue = TAxisScale.FormatAxisValue(Info.Value, ValueOptions);

  const HasFormat = (TooltipFormat <> '');
  if not HasFormat then
  begin
    const DefaultLines = BuildLines(Info, FormattedValue);
    Result := string.Join(sLineBreak, DefaultLines);
    Exit;
  end;

  const FormattedPercentage = PercentageText(Info, ValueOptions, PercentageDecimals);
  Result := FillPlaceholders(TooltipFormat, Info, FormattedValue, FormattedPercentage);
end;

class function TChartTooltip.BuildLines(const Info: TChartHitInfo; const FormattedValue: string): TArray<string>;
begin
  const HasCategoryLabel = (not Info.CategoryLabel.Trim.IsEmpty);
  if not HasCategoryLabel then
  begin
    Result := [LabelledValue(Info.SeriesName, FormattedValue)];
    Exit;
  end;

  const ValueLine = LabelledValue(Info.CategoryLabel, FormattedValue);

  const HasSeriesName = (Info.SeriesName <> '');
  if HasSeriesName then
    Result := [Info.SeriesName, ValueLine]
  else
    Result := [ValueLine];
end;

class function TChartTooltip.LabelledValue(const Caption, FormattedValue: string): string;
begin
  const HasCaption = (Caption <> '');
  if HasCaption then
    Result := Format('%s: %s', [Caption, FormattedValue])
  else
    Result := FormattedValue;
end;

class function TChartTooltip.PercentageText(const Info: TChartHitInfo; const ValueOptions: TAxisOptions;
                                            const PercentageDecimals: Integer): string;
begin
  if not Info.HasPercentage then
    Exit('');

  var PercentageOptions := ValueOptions;
  PercentageOptions.Decimals := PercentageDecimals;
  Result := TAxisScale.FormatPercentageNumber(Info.Percentage, PercentageOptions);
end;

class function TChartTooltip.FillPlaceholders(const TooltipFormat: string; const Info: TChartHitInfo;
                                              const FormattedValue, FormattedPercentage: string): string;
begin
  Result := TooltipFormat.Replace(LineBreakEscape, sLineBreak);
  Result := ReplacePlaceholder(Result, ValuePlaceholder, FormattedValue);
  Result := ReplacePlaceholder(Result, PercentagePlaceholder, FormattedPercentage);
  Result := ReplacePlaceholder(Result, SeriesPlaceholder, Info.SeriesName);
  Result := ReplacePlaceholder(Result, CategoryPlaceholder, Info.CategoryLabel);
end;

class function TChartTooltip.ReplacePlaceholder(const Text, Placeholder, Value: string): string;
begin
  Result := StringReplace(Text, Placeholder, Value, [rfReplaceAll, rfIgnoreCase]);
end;

class function TChartTooltip.SplitLines(const Text: string): TArray<string>;
begin
  const LineFeedText = Text.Replace(sLineBreak, LineFeed);
  Result := LineFeedText.Split([LineFeed]);
end;

class function TChartTooltip.MeasureLinesWidth(const Canvas: IChartCanvas; const Lines: TArray<string>;
                                               const TextStyle: TChartTextStyle): Single;
begin
  Result := 0;
  for var Line in Lines do
  begin
    const LineSize = Canvas.MeasureText(Line, TextStyle);
    Result := Max(Result, LineSize.Width);
  end;
end;

class function TChartTooltip.ComputeBoxBounds(const Info: TChartHitInfo; const BoxWidth, BoxHeight: Single;
                                              const Width, Height, ScaleFactor: Single): TRectF;
begin
  const Gap = 12 * ScaleFactor;

  var Left := Info.AnchorX - BoxWidth / 2;
  var Right := Left + BoxWidth;
  var Bottom := Info.AnchorY - Gap;
  var Top := Bottom - BoxHeight;

  const NeedsRightShift = (Left < 0);
  if NeedsRightShift then
  begin
    Right := Right - Left;
    Left := 0;
  end;

  const NeedsLeftShift = (Right > Width);
  if NeedsLeftShift then
  begin
    Left := Left - (Right - Width);
    Right := Width;
  end;

  const NeedsDownShift = (Top < 0);
  if NeedsDownShift then
  begin
    Bottom := Bottom - Top;
    Top := 0;
  end;

  const NeedsUpShift = (Bottom > Height);
  if NeedsUpShift then
  begin
    Top := Top - (Bottom - Height);
    Bottom := Height;
  end;

  Result := TRectF.Create(Max(Left, 0), Max(Top, 0), Min(Right, Width), Min(Bottom, Height));
end;

class procedure TChartTooltip.DrawBox(const Canvas: IChartCanvas; const Bounds: TRectF; const ScaleFactor: Single);
begin
  Canvas.FillRect(Bounds, ChartLabelBackground);

  const BorderWidth = 1 * ScaleFactor;
  Canvas.DrawLine(Bounds.Left, Bounds.Top, Bounds.Right, Bounds.Top, ChartGridGrey, BorderWidth, False);
  Canvas.DrawLine(Bounds.Right, Bounds.Top, Bounds.Right, Bounds.Bottom, ChartGridGrey, BorderWidth, False);
  Canvas.DrawLine(Bounds.Right, Bounds.Bottom, Bounds.Left, Bounds.Bottom, ChartGridGrey, BorderWidth, False);
  Canvas.DrawLine(Bounds.Left, Bounds.Bottom, Bounds.Left, Bounds.Top, ChartGridGrey, BorderWidth, False);
end;

class procedure TChartTooltip.DrawLines(const Canvas: IChartCanvas; const Lines: TArray<string>;
                                        const TextStyle: TChartTextStyle; const Bounds: TRectF;
                                        const Padding, LineHeight: Single);
begin
  var LineY := Bounds.Top + Padding;
  for var Line in Lines do
  begin
    Canvas.DrawText(Bounds.Left + Padding, LineY, Line, TextStyle, TTextAlignH.Left, TTextAlignV.Top);
    LineY := LineY + LineHeight;
  end;
end;

end.
