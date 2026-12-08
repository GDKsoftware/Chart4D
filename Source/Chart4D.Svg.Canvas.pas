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
unit Chart4D.Svg.Canvas;

/// <summary>
/// An <c>IChartCanvas</c> that writes SVG elements instead of pixels. RTL-only, so every
/// chart kind renders to SVG through the shared renderer on any platform, a Linux server
/// included.
/// </summary>

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  Chart4D.Types,
  Chart4D.Canvas.Interfaces,
  Chart4D.Svg.Element,
  Chart4D.Svg.TextMeasurer.Interfaces;

type
  /// <summary>
  /// Collects every drawing call as an SVG element. Text becomes a <c>&lt;text&gt;</c>
  /// element in the chart's font, so it stays sharp and selectable, and is measured by an
  /// <c>ISvgTextMeasurer</c>, so the layout needs no font engine. Every part of the chart
  /// the renderer reports (<c>IChartPartCanvas</c>) becomes a <c>&lt;g&gt;</c> with the class
  /// <c>PartClass</c> gives, which takes over the presentation attributes all its elements
  /// share, so one CSS rule restyles the part. <c>Markup</c> returns everything in one group,
  /// ready to go inside an <c>&lt;svg&gt;</c> element; <c>TChartSvgExport</c> builds the whole
  /// document.
  /// </summary>
  TSvgChartCanvas = class(TInterfacedObject, IChartCanvas, IChartTextInkMeasurer, IChartPartCanvas)
  private const
    PngSignature: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
    PngWidthOffset = 16;
    PngHeightOffset = 20;
    PngHeaderLength = 24;
    DashLength = 3;
    DashGap = 1;
    MiterLimit = 10;

  private
    FRoot: TSvgElement;
    FOpenParts: TStack<TSvgElement>;
    FFontName: string;
    FMeasurer: ISvgTextMeasurer;

    function NewElement(const Name: string): TSvgElement;
    function CurrentGroup: TSvgElement;
    function FindPart(const Group: TSvgElement; const PartClassName: string): TSvgElement;
    procedure AddFill(const Element: TSvgElement; const Color: TAlphaColor);
    procedure AddStroke(const Element: TSvgElement; const Color: TAlphaColor; const Width: Single);
    procedure AddFont(const Element: TSvgElement; const TextStyle: TChartTextStyle);
    function TextAnchor(const AlignH: TTextAlignH): string;
    function PointList(const Points: TArray<TPointF>): string;
    function TryReadPngSize(const Bytes: TBytes; out Size: TSize): Boolean;
    function ReadBigEndianInteger(const Bytes: TBytes; const Offset: Integer): Integer;

    class function IsListed(const Families: TArray<string>; const Family: string): Boolean; static;
    class function CssFamilyName(const Family: string): string; static;

  public
    /// <summary>
    /// Returns the CSS <c>font-family</c> list for <c>FontName</c>: that font first, then
    /// Arial and Helvetica, whose widths the built-in measurer lays text out with, then the
    /// generic <c>sans-serif</c>. Names with anything but letters, digits and hyphens are
    /// quoted.
    /// </summary>
    class function FontFamilyList(const FontName: string): string; static;
    /// <summary>
    /// Returns the class of the group of <c>Part</c>: <c>chart4d-</c> and the part's name in
    /// lower case with hyphens, such as <c>chart4d-axis-y</c> or <c>chart4d-value-labels</c>.
    /// </summary>
    class function PartClass(const Part: TChartPart): string; static;

    /// <summary>
    /// Creates an empty canvas that measures text with <c>Measurer</c>. <c>FontName</c> is
    /// the font of most of the text, normally the plot's <c>Style.FontName</c>:
    /// <c>Markup</c> names it once on its group, and only text in another font carries a
    /// <c>font-family</c> of its own.
    /// </summary>
    /// <exception cref="EChart4DException">Raised when <c>Measurer</c> is nil.</exception>
    constructor Create(const FontName: string; const Measurer: ISvgTextMeasurer);
    /// <summary>Frees the collected elements.</summary>
    destructor Destroy; override;

    /// <summary>See <see cref="IChartCanvas.FillBackground"/>.</summary>
    procedure FillBackground(const Width, Height: Single; const Color: TAlphaColor);
    /// <summary>See <see cref="IChartCanvas.DrawLine"/>. A dashed line dashes 3 and gaps 1 stroke width, as GDI+ does.</summary>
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
    /// <summary>
    /// See <see cref="IChartCanvas.DrawText"/>. The horizontal alignment becomes
    /// <c>text-anchor</c>, so a browser font of another width still centres or
    /// right-aligns on the anchor. The baseline is placed where GDI+ puts it, the font's
    /// ascent below the top of the measured text box.
    /// </summary>
    procedure DrawText(const X, Y: Single; const Text: string;
                       const TextStyle: TChartTextStyle;
                       const AlignH: TTextAlignH; const AlignV: TTextAlignV);
    /// <summary>See <see cref="IChartCanvas.MeasureText"/>; measured by the canvas' <c>ISvgTextMeasurer</c>.</summary>
    function MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    /// <summary>
    /// See <see cref="IChartTextInkMeasurer.MeasureTextInkHeight"/>; measured by the canvas'
    /// <c>ISvgTextMeasurer</c>, so the value axis of a low chart labels the same breaks as the
    /// PNG.
    /// </summary>
    function MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
    /// <summary>
    /// See <see cref="IChartCanvas.DrawImage"/>. Embeds a PNG file as a data URI, so the
    /// SVG stands on its own. A file that is missing or not a PNG draws nothing, as an
    /// image GDI+ cannot load draws nothing there.
    /// </summary>
    procedure DrawImage(const FilePath: string; const Bounds: TRectF);
    /// <summary>
    /// See <see cref="IChartPartCanvas.BeginPart"/>. Opens a <c>&lt;g&gt;</c> with the class
    /// of <c>Part</c> inside the part that is open.
    /// </summary>
    procedure BeginPart(const Part: TChartPart);
    /// <summary>
    /// See <see cref="IChartPartCanvas.EndPart"/>. Closes the group, which takes over the
    /// presentation attributes its elements share; a part that drew nothing is left out.
    /// </summary>
    procedure EndPart;

    /// <summary>
    /// Adds finished markup at the end of the last group of <c>Part</c>, or at the end of
    /// the drawing when there is none. It inherits what that group took over, so the markup
    /// sets every presentation attribute it depends on itself.
    /// </summary>
    procedure AppendMarkup(const Part: TChartPart; const Markup: string);
    /// <summary>
    /// Returns everything drawn so far in one <c>&lt;g class="chart4d-chart"&gt;</c> that sets
    /// the font family, the GDI+ fill rule (even-odd) and preserved spaces in text.
    /// </summary>
    function Markup: string;
  end;

implementation

uses
  System.Character,
  System.IOUtils,
  System.NetEncoding,
  System.TypInfo,
  Chart4D.Consts,
  Chart4D.Svg.Markup;

const
  { The families the built-in metrics are measured from; a browser that lacks the
    chart's own font falls back on one of them and draws the widths the layout assumed. }
  MetricFontFamilies: array[0..1] of string = ('Arial', 'Helvetica');
  GenericFontFamily = 'sans-serif';
  ClassPrefix = 'chart4d-';
  ChartClass = 'chart4d-chart';
  ClassAttribute = 'class';
  GroupElement = 'g';
  NoFill = 'none';

class function TSvgChartCanvas.FontFamilyList(const FontName: string): string;
begin
  var Families: TArray<string> := [];
  const Candidates: TArray<string> = [FontName.Trim, MetricFontFamilies[0], MetricFontFamilies[1]];
  for var Candidate in Candidates do
  begin
    const IsUsable = not Candidate.IsEmpty;
    if IsUsable and not IsListed(Families, Candidate) then
      Families := Families + [Candidate];
  end;

  var Names: TArray<string> := [];
  for var Family in Families do
  begin
    Names := Names + [CssFamilyName(Family)];
  end;

  Result := string.Join(', ', Names + [GenericFontFamily]);
end;

class function TSvgChartCanvas.PartClass(const Part: TChartPart): string;
begin
  const PartName = GetEnumName(TypeInfo(TChartPart), Ord(Part));
  var Words: TArray<string> := [];
  var Word := '';
  for var Character in PartName do
  begin
    const StartsWord = Character.IsUpper and not Word.IsEmpty;
    if StartsWord then
    begin
      Words := Words + [Word];
      Word := '';
    end;

    Word := Word + Character.ToLower;
  end;

  Result := Format('%s%s', [ClassPrefix, string.Join('-', Words + [Word])]);
end;

class function TSvgChartCanvas.IsListed(const Families: TArray<string>; const Family: string): Boolean;
begin
  for var Listed in Families do
  begin
    if SameText(Listed, Family) then
      Exit(True);
  end;

  Result := False;
end;

class function TSvgChartCanvas.CssFamilyName(const Family: string): string;
begin
  for var Character in Family do
  begin
    const IsPlain = Character.IsLetterOrDigit or (Character = '-');
    if not IsPlain then
      Exit(Format('''%s''', [Family.Replace('''', '')]));
  end;

  Result := Family;
end;

constructor TSvgChartCanvas.Create(const FontName: string; const Measurer: ISvgTextMeasurer);
begin
  inherited Create;
  if not Assigned(Measurer) then
    raise EChart4DException.Create(SSvgTextMeasurerRequired);

  FFontName := FontName;
  FMeasurer := Measurer;
  FOpenParts := TStack<TSvgElement>.Create;

  FRoot := TSvgElement.Create(GroupElement);
  FRoot.SetAttribute(ClassAttribute, ChartClass);
  FRoot.SetAttribute('font-family', FontFamilyList(FontName));
  FRoot.SetAttribute('fill-rule', 'evenodd');
  FRoot.SetAttribute('xml:space', 'preserve');
end;

destructor TSvgChartCanvas.Destroy;
begin
  FOpenParts.Free;
  FRoot.Free;
  inherited Destroy;
end;

procedure TSvgChartCanvas.FillBackground(const Width, Height: Single; const Color: TAlphaColor);
begin
  FillRect(TRectF.Create(0, 0, Width, Height), Color);
end;

procedure TSvgChartCanvas.DrawLine(const X1, Y1, X2, Y2: Single; const Color: TAlphaColor;
                                   const StrokeWidth: Single; const Dashed: Boolean);
begin
  if TSvgMarkup.IsInvisible(Color) then
    Exit;

  const Line = NewElement('line');
  Line.SetAttribute('x1', TSvgMarkup.Number(X1));
  Line.SetAttribute('y1', TSvgMarkup.Number(Y1));
  Line.SetAttribute('x2', TSvgMarkup.Number(X2));
  Line.SetAttribute('y2', TSvgMarkup.Number(Y2));
  AddStroke(Line, Color, StrokeWidth);

  if Dashed then
  begin
    const Dash = TSvgMarkup.Number(StrokeWidth * DashLength);
    const Gap = TSvgMarkup.Number(StrokeWidth * DashGap);
    Line.SetAttribute('stroke-dasharray', Format('%s,%s', [Dash, Gap]));
  end;
end;

procedure TSvgChartCanvas.DrawPolyline(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                       const StrokeWidth: Single);
begin
  const HasEnoughPoints = (Length(Points) >= 2);
  if not HasEnoughPoints or TSvgMarkup.IsInvisible(Color) then
    Exit;

  const Polyline = NewElement('polyline');
  Polyline.SetAttribute('points', PointList(Points));
  Polyline.SetAttribute('fill', NoFill);
  AddStroke(Polyline, Color, StrokeWidth);
  Polyline.SetAttribute('stroke-miterlimit', MiterLimit.ToString);
end;

procedure TSvgChartCanvas.FillPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor);
begin
  const HasEnoughPoints = (Length(Points) >= 3);
  if not HasEnoughPoints or TSvgMarkup.IsInvisible(Color) then
    Exit;

  const Polygon = NewElement('polygon');
  Polygon.SetAttribute('points', PointList(Points));
  AddFill(Polygon, Color);
end;

procedure TSvgChartCanvas.DrawPolygon(const Points: TArray<TPointF>; const Color: TAlphaColor;
                                      const StrokeWidth: Single);
begin
  const HasEnoughPoints = (Length(Points) >= 3);
  if not HasEnoughPoints or TSvgMarkup.IsInvisible(Color) then
    Exit;

  const Polygon = NewElement('polygon');
  Polygon.SetAttribute('points', PointList(Points));
  Polygon.SetAttribute('fill', NoFill);
  AddStroke(Polygon, Color, StrokeWidth);
  Polygon.SetAttribute('stroke-linejoin', 'bevel');
end;

procedure TSvgChartCanvas.FillRect(const Bounds: TRectF; const Color: TAlphaColor);
begin
  if TSvgMarkup.IsInvisible(Color) then
    Exit;

  var Normalized := Bounds;
  Normalized.NormalizeRect;
  if Normalized.IsEmpty then
    Exit;

  const Rect = NewElement('rect');
  Rect.SetAttribute('x', TSvgMarkup.Number(Normalized.Left));
  Rect.SetAttribute('y', TSvgMarkup.Number(Normalized.Top));
  Rect.SetAttribute('width', TSvgMarkup.Number(Normalized.Width));
  Rect.SetAttribute('height', TSvgMarkup.Number(Normalized.Height));
  AddFill(Rect, Color);
end;

procedure TSvgChartCanvas.FillCircle(const CenterX, CenterY, Radius: Single; const Color: TAlphaColor);
begin
  const HasArea = (Radius > 0);
  if not HasArea or TSvgMarkup.IsInvisible(Color) then
    Exit;

  const Circle = NewElement('circle');
  Circle.SetAttribute('cx', TSvgMarkup.Number(CenterX));
  Circle.SetAttribute('cy', TSvgMarkup.Number(CenterY));
  Circle.SetAttribute('r', TSvgMarkup.Number(Radius));
  AddFill(Circle, Color);
end;

procedure TSvgChartCanvas.DrawText(const X, Y: Single; const Text: string;
                                   const TextStyle: TChartTextStyle;
                                   const AlignH: TTextAlignH; const AlignV: TTextAlignV);
begin
  { GDI+ measures and draws without trailing spaces; a browser would count them when it
    anchors the text at its end or middle. }
  const Drawn = Text.TrimRight([' ']);
  if Drawn.IsEmpty or TSvgMarkup.IsInvisible(TextStyle.Color) then
    Exit;

  const Size = FMeasurer.Measure(Drawn, TextStyle);
  const Origin = TChartTextAlign.ResolveOrigin(X, Y, Size, AlignH, AlignV);
  const Baseline = Origin.Y + FMeasurer.Ascent(TextStyle);

  const TextElement = NewElement('text');
  TextElement.SetAttribute('x', TSvgMarkup.Number(X));
  TextElement.SetAttribute('y', TSvgMarkup.Number(Baseline));

  const Anchor = TextAnchor(AlignH);
  if not Anchor.IsEmpty then
    TextElement.SetAttribute('text-anchor', Anchor);

  AddFont(TextElement, TextStyle);
  AddFill(TextElement, TextStyle.Color);
  TextElement.Text := Drawn;
end;

function TSvgChartCanvas.MeasureText(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
begin
  Result := FMeasurer.Measure(Text, TextStyle);
end;

function TSvgChartCanvas.MeasureTextInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
begin
  Result := FMeasurer.MeasureInkHeight(Text, TextStyle);
end;

procedure TSvgChartCanvas.DrawImage(const FilePath: string; const Bounds: TRectF);
begin
  const HasFile = (not FilePath.IsEmpty) and TFile.Exists(FilePath);
  if not HasFile then
    Exit;

  const Bytes = TFile.ReadAllBytes(FilePath);
  var ImageSize: TSize;
  if not TryReadPngSize(Bytes, ImageSize) then
    Exit;

  const FittedBounds = TChartImageFit.Fit(ImageSize.Width, ImageSize.Height, Bounds);
  if FittedBounds.IsEmpty then
    Exit;

  const Encoded = TNetEncoding.Base64String.EncodeBytesToString(Bytes);
  const Image = NewElement('image');
  Image.SetAttribute('x', TSvgMarkup.Number(FittedBounds.Left));
  Image.SetAttribute('y', TSvgMarkup.Number(FittedBounds.Top));
  Image.SetAttribute('width', TSvgMarkup.Number(FittedBounds.Width));
  Image.SetAttribute('height', TSvgMarkup.Number(FittedBounds.Height));
  Image.SetAttribute('preserveAspectRatio', 'none');
  Image.SetAttribute('xlink:href', Format('data:image/png;base64,%s', [Encoded]));
end;

procedure TSvgChartCanvas.BeginPart(const Part: TChartPart);
begin
  const Group = NewElement(GroupElement);
  Group.SetAttribute(ClassAttribute, PartClass(Part));
  FOpenParts.Push(Group);
end;

procedure TSvgChartCanvas.EndPart;
begin
  const Group = FOpenParts.Pop;

  const DrewNothing = (Group.Children.Count = 0);
  if DrewNothing then
  begin
    CurrentGroup.Children.Remove(Group);
    Exit;
  end;

  Group.HoistSharedAttributes;
end;

procedure TSvgChartCanvas.AppendMarkup(const Part: TChartPart; const Markup: string);
begin
  var Target := FindPart(FRoot, PartClass(Part));
  if not Assigned(Target) then
    Target := FRoot;

  Target.AddChild(TSvgElement.FromMarkup(Markup));
end;

function TSvgChartCanvas.Markup: string;
begin
  Result := FRoot.ToMarkup;
end;

function TSvgChartCanvas.NewElement(const Name: string): TSvgElement;
begin
  Result := TSvgElement.Create(Name);
  CurrentGroup.AddChild(Result);
end;

function TSvgChartCanvas.CurrentGroup: TSvgElement;
begin
  const HasOpenPart = (FOpenParts.Count > 0);
  if not HasOpenPart then
    Exit(FRoot);

  Result := FOpenParts.Peek;
end;

function TSvgChartCanvas.FindPart(const Group: TSvgElement; const PartClassName: string): TSvgElement;
begin
  Result := nil;
  for var Child in Group.Children do
  begin
    var ChildClass: string;
    const IsPart = Child.TryGetAttribute(ClassAttribute, ChildClass) and (ChildClass = PartClassName);
    if IsPart then
      Result := Child;

    const Nested = FindPart(Child, PartClassName);
    if Assigned(Nested) then
      Result := Nested;
  end;
end;

procedure TSvgChartCanvas.AddFill(const Element: TSvgElement; const Color: TAlphaColor);
begin
  Element.SetAttribute('fill', TSvgMarkup.RgbColor(Color));

  const Alpha = TAlphaColorRec(Color).A;
  const IsTranslucent = (Alpha < High(Byte));
  if IsTranslucent then
    Element.SetAttribute('fill-opacity', TSvgMarkup.Opacity(Alpha));
end;

procedure TSvgChartCanvas.AddStroke(const Element: TSvgElement; const Color: TAlphaColor; const Width: Single);
begin
  Element.SetAttribute('stroke', TSvgMarkup.RgbColor(Color));
  Element.SetAttribute('stroke-width', TSvgMarkup.Number(Width));

  const Alpha = TAlphaColorRec(Color).A;
  const IsTranslucent = (Alpha < High(Byte));
  if IsTranslucent then
    Element.SetAttribute('stroke-opacity', TSvgMarkup.Opacity(Alpha));
end;

procedure TSvgChartCanvas.AddFont(const Element: TSvgElement; const TextStyle: TChartTextStyle);
begin
  const HasOwnFont = not SameText(TextStyle.FontName, FFontName);
  if HasOwnFont then
    Element.SetAttribute('font-family', FontFamilyList(TextStyle.FontName));

  Element.SetAttribute('font-size', TSvgMarkup.Number(TextStyle.Size));

  if TextStyle.Bold then
    Element.SetAttribute('font-weight', 'bold');
end;

function TSvgChartCanvas.TextAnchor(const AlignH: TTextAlignH): string;
begin
  case AlignH of
    TTextAlignH.Left   : Result := '';
    TTextAlignH.Center : Result := 'middle';
    TTextAlignH.Right  : Result := 'end';
  else
    raise EChart4DException.CreateFmt(SUnsupportedTextAlignH, [Ord(AlignH)]);
  end;
end;

function TSvgChartCanvas.PointList(const Points: TArray<TPointF>): string;
begin
  var Pairs: TArray<string>;
  SetLength(Pairs, Length(Points));
  for var Index := 0 to High(Points) do
  begin
    Pairs[Index] := Format('%s,%s', [TSvgMarkup.Number(Points[Index].X), TSvgMarkup.Number(Points[Index].Y)]);
  end;

  Result := string.Join(' ', Pairs);
end;

function TSvgChartCanvas.TryReadPngSize(const Bytes: TBytes; out Size: TSize): Boolean;
begin
  Size := TSize.Create(0, 0);

  const IsLongEnough = (Length(Bytes) >= PngHeaderLength);
  if not IsLongEnough then
    Exit(False);

  for var Index := Low(PngSignature) to High(PngSignature) do
  begin
    const SignatureMatches = (Bytes[Index] = PngSignature[Index]);
    if not SignatureMatches then
      Exit(False);
  end;

  Size := TSize.Create(ReadBigEndianInteger(Bytes, PngWidthOffset), ReadBigEndianInteger(Bytes, PngHeightOffset));
  Result := (Size.Width > 0) and (Size.Height > 0);
end;

function TSvgChartCanvas.ReadBigEndianInteger(const Bytes: TBytes; const Offset: Integer): Integer;
begin
  Result := (Bytes[Offset] shl 24) or (Bytes[Offset + 1] shl 16) or (Bytes[Offset + 2] shl 8) or Bytes[Offset + 3];
end;

end.
