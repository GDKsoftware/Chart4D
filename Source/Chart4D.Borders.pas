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
unit Chart4D.Borders;

/// <summary>
/// The outlines of bars and pie or donut wedges, and the borders drawn along them: shared
/// by the renderer, which draws the style's mark border, and the hover overlay, which
/// draws the hover border along the very same outline.
/// </summary>

interface

uses
  System.Types,
  System.UITypes,
  Chart4D.Canvas.Interfaces,
  Chart4D.Types;

type
  /// <summary>
  /// The thickness of a border along each edge of a rectangle, in pixels.
  /// </summary>
  TChartBorderEdges = record
    /// <summary>The thickness along the left edge.</summary>
    Left: Single;
    /// <summary>The thickness along the top edge.</summary>
    Top: Single;
    /// <summary>The thickness along the right edge.</summary>
    Right: Single;
    /// <summary>The thickness along the bottom edge.</summary>
    Bottom: Single;

    /// <summary>Returns a border of <c>Width</c> along all four edges.</summary>
    class function Uniform(const Width: Single): TChartBorderEdges; static;
  end;

  /// <summary>
  /// The vertices a <c>TChartSector</c> is filled and outlined through: arcs of six degrees
  /// at most, and at least two of them per arc.
  /// </summary>
  TChartSectorOutline = class
  private
    class function SegmentCount(const SweepAngle: Single): Integer; static;
    class function Arc(const Sector: TChartSector; const Radius: Single): TArray<TPointF>; static;
    class function Reversed(const Points: TArray<TPointF>): TArray<TPointF>; static;

  public
    /// <summary>
    /// The closed outline of <c>Sector</c>: the center followed by the outer arc for a
    /// pie wedge, or the outer arc followed by the inner arc run backwards for a ring.
    /// </summary>
    class function Points(const Sector: TChartSector): TArray<TPointF>; static;
    /// <summary>The arc along the outer radius, from the start angle to the end of the sweep.</summary>
    class function OuterArc(const Sector: TChartSector): TArray<TPointF>; static;
    /// <summary>The arc along the inner radius, from the start angle to the end of the sweep.</summary>
    class function InnerArc(const Sector: TChartSector): TArray<TPointF>; static;
  end;

  /// <summary>
  /// Draws borders: inside a rectangle as up to four filled strips, so the border never
  /// makes the rectangle larger, and along the outline of a sector as a stroke centred on
  /// it. Filled strips for a rectangle rather than a stroke, because a stroke is centred
  /// on its path on every back end.
  /// </summary>
  TChartBorderPainter = class
  private
    class procedure FillStrip(const Canvas: IChartCanvas; const Strip: TRectF; const Color: TAlphaColor); static;

  public
    /// <summary>
    /// Draws a border of <c>Edges</c> inside <c>Bounds</c>. An edge of 0 gets no border.
    /// When the border along two opposite edges would meet or cross, the whole rectangle
    /// takes the border color. An empty rectangle draws nothing.
    /// </summary>
    class procedure DrawInside(const Canvas: IChartCanvas; const Bounds: TRectF;
                               const Edges: TChartBorderEdges; const Color: TAlphaColor); static;
    /// <summary>
    /// Strokes the outline of <c>Sector</c>, <c>Width</c> pixels wide and centred on it. A
    /// sector that is the whole circle has no radial edges, since there is no neighbour to
    /// separate it from, so only its rim is stroked: the outer circle, and on a ring the
    /// inner one too.
    /// </summary>
    class procedure DrawSectorOutline(const Canvas: IChartCanvas; const Sector: TChartSector;
                                      const Color: TAlphaColor; const Width: Single); static;
  end;

implementation

uses
  System.Math;

class function TChartBorderEdges.Uniform(const Width: Single): TChartBorderEdges;
begin
  Result.Left   := Width;
  Result.Top    := Width;
  Result.Right  := Width;
  Result.Bottom := Width;
end;

class function TChartSectorOutline.Points(const Sector: TChartSector): TArray<TPointF>;
begin
  const Outer = OuterArc(Sector);
  if not Sector.IsRing then
  begin
    Result := [Sector.Center] + Outer;
    Exit;
  end;

  const Inner = InnerArc(Sector);
  Result := Outer + Reversed(Inner);
end;

class function TChartSectorOutline.OuterArc(const Sector: TChartSector): TArray<TPointF>;
begin
  Result := Arc(Sector, Sector.OuterRadius);
end;

class function TChartSectorOutline.InnerArc(const Sector: TChartSector): TArray<TPointF>;
begin
  Result := Arc(Sector, Sector.InnerRadius);
end;

class function TChartSectorOutline.Arc(const Sector: TChartSector; const Radius: Single): TArray<TPointF>;
begin
  const Segments = SegmentCount(Sector.SweepAngle);
  const Center = Sector.Center;

  SetLength(Result, Segments + 1);
  for var Index := 0 to Segments do
  begin
    const Angle = DegToRad(Sector.StartAngle + Sector.SweepAngle * Index / Segments);
    Result[Index] := TPointF.Create(Center.X + Radius * Cos(Angle), Center.Y + Radius * Sin(Angle));
  end;
end;

class function TChartSectorOutline.SegmentCount(const SweepAngle: Single): Integer;
begin
  Result := Max(2, Ceil(SweepAngle / 6));
end;

class function TChartSectorOutline.Reversed(const Points: TArray<TPointF>): TArray<TPointF>;
begin
  SetLength(Result, Length(Points));
  for var Index := 0 to High(Points) do
  begin
    Result[High(Points) - Index] := Points[Index];
  end;
end;

class procedure TChartBorderPainter.DrawInside(const Canvas: IChartCanvas; const Bounds: TRectF;
                                               const Edges: TChartBorderEdges; const Color: TAlphaColor);
begin
  const IsEmpty = (Bounds.Width <= 0) or (Bounds.Height <= 0);
  if IsEmpty then
    Exit;

  const FillsTheWhole = (Edges.Top + Edges.Bottom >= Bounds.Height) or
                        (Edges.Left + Edges.Right >= Bounds.Width);
  if FillsTheWhole then
  begin
    Canvas.FillRect(Bounds, Color);
    Exit;
  end;

  const InnerTop = Bounds.Top + Edges.Top;
  const InnerBottom = Bounds.Bottom - Edges.Bottom;
  FillStrip(Canvas, TRectF.Create(Bounds.Left, Bounds.Top, Bounds.Right, InnerTop), Color);
  FillStrip(Canvas, TRectF.Create(Bounds.Left, InnerBottom, Bounds.Right, Bounds.Bottom), Color);
  FillStrip(Canvas, TRectF.Create(Bounds.Left, InnerTop, Bounds.Left + Edges.Left, InnerBottom), Color);
  FillStrip(Canvas, TRectF.Create(Bounds.Right - Edges.Right, InnerTop, Bounds.Right, InnerBottom), Color);
end;

class procedure TChartBorderPainter.FillStrip(const Canvas: IChartCanvas; const Strip: TRectF;
                                              const Color: TAlphaColor);
begin
  const HasArea = (Strip.Width > 0) and (Strip.Height > 0);
  if HasArea then
    Canvas.FillRect(Strip, Color);
end;

class procedure TChartBorderPainter.DrawSectorOutline(const Canvas: IChartCanvas; const Sector: TChartSector;
                                                      const Color: TAlphaColor; const Width: Single);
begin
  if not Sector.IsFullCircle then
  begin
    const Outline = TChartSectorOutline.Points(Sector);
    Canvas.DrawPolygon(Outline, Color, Width);
    Exit;
  end;

  const OuterCircle = TChartSectorOutline.OuterArc(Sector);
  Canvas.DrawPolygon(OuterCircle, Color, Width);

  if Sector.IsRing then
  begin
    const InnerCircle = TChartSectorOutline.InnerArc(Sector);
    Canvas.DrawPolygon(InnerCircle, Color, Width);
  end;
end;

end.
