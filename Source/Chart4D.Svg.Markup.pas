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
unit Chart4D.Svg.Markup;

/// <summary>
/// The text conventions of the SVG output: numbers with a dot and at most two decimals
/// whatever the locale, colours as <c>#rrggbb</c> with a separate opacity, and XML
/// escaping for text content and attribute values.
/// </summary>

interface

uses
  System.UITypes;

type
  /// <summary>
  /// Formats values for SVG markup. Every routine is independent of the locale the
  /// application runs under, so the same chart gives the same SVG on every machine.
  /// </summary>
  TSvgMarkup = class
  private
    class function IsXmlCharacter(const Character: Char): Boolean; static;
    class function Escape(const Text: string; const IsAttribute: Boolean): string; static;
    class function EntityFor(const Character: Char; const IsAttribute: Boolean): string; static;

  public
    /// <summary>
    /// Formats a coordinate or length with a dot as decimal separator and at most two
    /// decimals, trailing zeros removed: <c>12.5</c>, <c>3</c>, <c>-0.25</c>. A value that
    /// rounds to zero gives <c>0</c>, never <c>-0</c>.
    /// </summary>
    class function Number(const Value: Single): string; static;
    /// <summary>
    /// Formats an opacity between 0 and 1 with at most three decimals, the precision of
    /// an 8-bit alpha channel: alpha 128 gives <c>0.502</c>.
    /// </summary>
    class function Opacity(const Alpha: Byte): string; static;
    /// <summary>Returns the colour as <c>#rrggbb</c> in lower case, without its alpha.</summary>
    class function RgbColor(const Color: TAlphaColor): string; static;
    /// <summary>Whether a colour leaves no mark at all, so its element can be left out.</summary>
    class function IsInvisible(const Color: TAlphaColor): Boolean; static;
    /// <summary>
    /// Escapes text for the content of an element: <c>&amp;</c>, <c>&lt;</c> and
    /// <c>&gt;</c> become entities, a CR LF pair becomes a line feed, and characters XML
    /// 1.0 does not allow (control characters other than tab, line feed and carriage
    /// return, and U+FFFE/U+FFFF) are left out.
    /// </summary>
    class function EscapeText(const Text: string): string; static;
    /// <summary>
    /// Escapes text for a double-quoted attribute value: as <c>EscapeText</c>, plus
    /// <c>"</c>, and tab, line feed and carriage return as character references so an
    /// XML parser keeps them.
    /// </summary>
    class function EscapeAttribute(const Text: string): string; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

const
  NumberFormat = '0.##';
  OpacityFormat = '0.###';
  SmallestVisibleNumber = 0.005;
  OpaqueAlpha = 255;
  Tab = #9;
  LineFeed = #10;
  CarriageReturn = #13;

class function TSvgMarkup.Number(const Value: Single): string;
begin
  const RoundsToZero = (Abs(Value) < SmallestVisibleNumber);
  if RoundsToZero then
    Exit('0');

  const Exact: Double = Value;
  Result := FormatFloat(NumberFormat, Exact, TFormatSettings.Invariant);
end;

class function TSvgMarkup.Opacity(const Alpha: Byte): string;
begin
  const Fraction: Double = Alpha / OpaqueAlpha;
  Result := FormatFloat(OpacityFormat, Fraction, TFormatSettings.Invariant);
end;

class function TSvgMarkup.RgbColor(const Color: TAlphaColor): string;
begin
  const Channels = TAlphaColorRec(Color);
  Result := Format('#%.2x%.2x%.2x', [Channels.R, Channels.G, Channels.B]).ToLower;
end;

class function TSvgMarkup.IsInvisible(const Color: TAlphaColor): Boolean;
begin
  Result := (TAlphaColorRec(Color).A = 0);
end;

class function TSvgMarkup.EscapeText(const Text: string): string;
begin
  Result := Escape(Text, False);
end;

class function TSvgMarkup.EscapeAttribute(const Text: string): string;
begin
  Result := Escape(Text, True);
end;

class function TSvgMarkup.Escape(const Text: string; const IsAttribute: Boolean): string;
begin
  const Normalized = Text.Replace(CarriageReturn + LineFeed, LineFeed);
  const Builder = TStringBuilder.Create(Normalized.Length);
  try
    for var Character in Normalized do
    begin
      const Entity = EntityFor(Character, IsAttribute);
      const HasEntity = not Entity.IsEmpty;
      if HasEntity then
        Builder.Append(Entity)
      else if IsXmlCharacter(Character) then
        Builder.Append(Character);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TSvgMarkup.EntityFor(const Character: Char; const IsAttribute: Boolean): string;
begin
  case Character of
    '&' : Exit('&amp;');
    '<' : Exit('&lt;');
    '>' : Exit('&gt;');
  end;

  if not IsAttribute then
    Exit('');

  case Character of
    '"'            : Result := '&quot;';
    Tab            : Result := '&#9;';
    LineFeed       : Result := '&#10;';
    CarriageReturn : Result := '&#13;';
  else
    Result := '';
  end;
end;

class function TSvgMarkup.IsXmlCharacter(const Character: Char): Boolean;
begin
  const IsWhitespaceControl = (Character = Tab) or (Character = LineFeed) or (Character = CarriageReturn);
  const IsControl = (Character < ' ') and not IsWhitespaceControl;
  const IsNonCharacter = (Character = #$FFFE) or (Character = #$FFFF);
  Result := not (IsControl or IsNonCharacter);
end;

end.
