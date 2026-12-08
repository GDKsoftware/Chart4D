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
program SvgMetrics;

/// <summary>
/// Generates a font metrics unit for the SVG export: a class whose <c>Metrics</c> returns a
/// <c>TSvgFontMetrics</c> for <c>TSvgTableTextMeasurer</c>. It measures a font, regular and
/// bold, the way the PNG export does: advances through the same <c>TGdiPlusChartCanvas</c>,
/// ink through the bounds of the GDI+ glyph outlines, at a pixel size equal to the font's em
/// height, so every value comes out in font design units. Run
/// it on Windows with the font installed. Without parameters it regenerates the built-in
/// Arial table, <c>Source\Chart4D.Svg.FontMetrics.pas</c>; for another font pass
/// <c>-font "Segoe UI" -unit MyApp.SegoeUIMetrics -class TSegoeUIMetrics -output MyApp.SegoeUIMetrics.pas</c>.
/// </summary>

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Types,
  System.UITypes,
  Winapi.GDIPAPI,
  Winapi.GDIPOBJ,
  Chart4D.Types in '..\..\Source\Chart4D.Types.pas',
  Chart4D.Consts in '..\..\Source\Chart4D.Consts.pas',
  Chart4D.Canvas.Interfaces in '..\..\Source\Chart4D.Canvas.Interfaces.pas',
  Chart4D.VCL in '..\..\Source\VCL\Chart4D.VCL.pas';

type
  /// <summary>What to measure, and the unit, class and file to generate.</summary>
  TFontMetricsTarget = record
    FontName: string;
    UnitName: string;
    ClassName: string;
    OutputPath: string;

    /// <summary>Reads the target from the command line; the built-in Arial table is the default.</summary>
    class function FromCommandLine: TFontMetricsTarget; static;
  end;

  /// <summary>Where the ink of one glyph starts and ends, down from the top of the line.</summary>
  TGlyphInk = record
    Top: Integer;
    Bottom: Integer;
  end;

  /// <summary>Measures a font through GDI+ and writes its metrics unit.</summary>
  TFontMetricsGenerator = class
  private const
    FirstTableCharacter = 32;
    LastTableCharacter = 383;
    FirstControlCharacter = 127;
    LastControlCharacter = 159;
    ExtraCharacters: array[0..11] of Char = (#$2013, #$2014, #$2018, #$2019, #$201C, #$201D,
                                             #$2022, #$2026, #$2030, #$20AC, #$2122, #$2212);
    FlankText = '||';
    ValuesPerLine = 16;
    Indent = '    ';

  private
    FTarget: TFontMetricsTarget;
    FBitmap: TGPBitmap;
    FGraphics: TGPGraphics;
    FCanvas: IChartCanvas;
    FFamily: TGPFontFamily;
    FLines: TStringList;

    procedure WriteHeader;
    procedure WriteInterface;
    procedure WriteConstants;
    procedure WriteValues(const Name, TypeName: string; const Values: TArray<string>);
    procedure WriteGlyphTable(const Prefix: string; const Bold: Boolean);
    procedure WriteMetricsFunction;
    procedure AddLine(const Line: string);
    function Glyphs: TArray<Char>;
    function ExtraCharacterLiterals: TArray<string>;
    function MeasureAdvance(const Character: Char; const Bold: Boolean): Integer;
    function MeasureInk(const Character: Char; const Bold: Boolean): TGlyphInk;
    function TextStyle(const Bold: Boolean): TChartTextStyle;
    function FontStyle(const Bold: Boolean): Integer;
    function IsControlCharacter(const Code: Integer): Boolean;
    function PascalString(const Text: string): string;

  public
    constructor Create(const Target: TFontMetricsTarget);
    destructor Destroy; override;

    procedure Generate;
  end;

class function TFontMetricsTarget.FromCommandLine: TFontMetricsTarget;
begin
  Result.FontName := 'Arial';
  Result.UnitName := 'Chart4D.Svg.FontMetrics';
  Result.ClassName := 'TSvgArialFontMetrics';
  Result.OutputPath := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)),
                                                       '..\..\..\..\Source\Chart4D.Svg.FontMetrics.pas'));

  var Value: string;
  if FindCmdLineSwitch('font', Value) then
    Result.FontName := Value;
  if FindCmdLineSwitch('unit', Value) then
    Result.UnitName := Value;
  if FindCmdLineSwitch('class', Value) then
    Result.ClassName := Value;
  if FindCmdLineSwitch('output', Value) then
    Result.OutputPath := TPath.GetFullPath(Value);
end;

constructor TFontMetricsGenerator.Create(const Target: TFontMetricsTarget);
begin
  inherited Create;
  FTarget := Target;
  FBitmap := TGPBitmap.Create(1, 1);
  FGraphics := TGPGraphics.Create(FBitmap);
  FCanvas := TGdiPlusChartCanvas.Create(FGraphics);
  FLines := TStringList.Create;
  FFamily := TGPFontFamily.Create(Target.FontName);

  const IsInstalled = (FFamily.GetLastStatus = Ok);
  if not IsInstalled then
    raise EChart4DException.CreateFmt('Font "%s" is not installed', [Target.FontName]);
end;

destructor TFontMetricsGenerator.Destroy;
begin
  FFamily.Free;
  FLines.Free;
  FCanvas := nil;
  FGraphics.Free;
  FBitmap.Free;
  inherited Destroy;
end;

procedure TFontMetricsGenerator.Generate;
begin
  FLines.Clear;
  WriteHeader;
  WriteInterface;
  WriteConstants;
  WriteMetricsFunction;

  FLines.WriteBOM := False;
  FLines.SaveToFile(FTarget.OutputPath, TEncoding.UTF8);
  Writeln(Format('Wrote the metrics of %s to %s', [FTarget.FontName, FTarget.OutputPath]));
end;

procedure TFontMetricsGenerator.WriteHeader;
begin
  const Header: TArray<string> = ['{*******************************************************}',
                                  '{                                                       }',
                                  '{       Chart4D Library - Editorial data charts         }',
                                  '{                                                       }',
                                  '{          Copyright(c) 2026 GDK Software               }',
                                  '{                All rights reserved                    }',
                                  '{                                                       }',
                                  '{             Licensed under MIT License                }',
                                  '{                                                       }',
                                  '{*******************************************************}'];
  for var Line in Header do
  begin
    AddLine(Line);
  end;
end;

procedure TFontMetricsGenerator.WriteInterface;
begin
  AddLine(Format('unit %s;', [FTarget.UnitName]));
  AddLine('');
  AddLine('/// <summary>');
  AddLine(Format('/// The metrics of %s, regular and bold, for the SVG export to measure text with.', [FTarget.FontName]));
  AddLine('/// Generated by <c>Tools\SvgMetrics</c>, which measures the font through the GDI+ canvas of');
  AddLine('/// the PNG export at a pixel size equal to its em height, so every value is in font design');
  AddLine('/// units. Do not edit by hand: run the tool again.');
  AddLine('/// </summary>');
  AddLine('');
  AddLine('interface');
  AddLine('');
  AddLine('uses');
  AddLine('  Chart4D.Svg.TextMetrics;');
  AddLine('');
  AddLine('type');
  AddLine(Format('  /// <summary>The metrics of %s for <c>TSvgTableTextMeasurer</c>.</summary>', [FTarget.FontName]));
  AddLine(Format('  %s = class', [FTarget.ClassName]));
  AddLine('  public');
  AddLine(Format('    /// <summary>Returns the metrics of %s, in design units.</summary>', [FTarget.FontName]));
  AddLine('    class function Metrics: TSvgFontMetrics; static;');
  AddLine('  end;');
  AddLine('');
  AddLine('implementation');
  AddLine('');
end;

procedure TFontMetricsGenerator.WriteConstants;
begin
  AddLine('const');
  AddLine(Format('  FontName = %s;', [PascalString(FTarget.FontName)]));
  AddLine(Format('  UnitsPerEm = %d;', [FFamily.GetEmHeight(FontStyleRegular)]));
  AddLine(Format('  Ascent = %d;', [FFamily.GetCellAscent(FontStyleRegular)]));
  AddLine(Format('  Descent = %d;', [FFamily.GetCellDescent(FontStyleRegular)]));
  AddLine(Format('  FirstCharacter = %d;', [FirstTableCharacter]));
  AddLine(Format('  LastCharacter = %d;', [LastTableCharacter]));
  AddLine('');

  WriteValues('ExtraCharacters', 'Char', ExtraCharacterLiterals);
  WriteGlyphTable('Regular', False);
  WriteGlyphTable('Bold', True);
end;

procedure TFontMetricsGenerator.WriteGlyphTable(const Prefix: string; const Bold: Boolean);
begin
  var Advances: TArray<string> := [];
  var InkTops: TArray<string> := [];
  var InkBottoms: TArray<string> := [];
  for var Character in Glyphs do
  begin
    const IsControl = IsControlCharacter(Ord(Character));
    var Advance := 0;
    var GlyphInk := Default(TGlyphInk);
    if not IsControl then
    begin
      Advance := MeasureAdvance(Character, Bold);
      GlyphInk := MeasureInk(Character, Bold);
    end;

    Advances := Advances + [Advance.ToString];
    InkTops := InkTops + [GlyphInk.Top.ToString];
    InkBottoms := InkBottoms + [GlyphInk.Bottom.ToString];
  end;

  WriteValues(Format('%sAdvances', [Prefix]), 'Word', Advances);
  WriteValues(Format('%sInkTops', [Prefix]), 'SmallInt', InkTops);
  WriteValues(Format('%sInkBottoms', [Prefix]), 'SmallInt', InkBottoms);
end;

procedure TFontMetricsGenerator.WriteValues(const Name, TypeName: string; const Values: TArray<string>);
begin
  AddLine(Format('  %s: TArray<%s> = [', [Name, TypeName]));

  for var Start := 0 to (Length(Values) - 1) div ValuesPerLine do
  begin
    const Chunk = Copy(Values, Start * ValuesPerLine, ValuesPerLine);
    const IsLastChunk = ((Start + 1) * ValuesPerLine >= Length(Values));
    var Line := Format('%s%s', [Indent, string.Join(', ', Chunk)]);
    if not IsLastChunk then
      Line := Format('%s,', [Line]);

    AddLine(Line);
  end;

  AddLine('  ];');
  AddLine('');
end;

procedure TFontMetricsGenerator.WriteMetricsFunction;
begin
  AddLine(Format('class function %s.Metrics: TSvgFontMetrics;', [FTarget.ClassName]));
  AddLine('begin');
  AddLine('  Result.FontName           := FontName;');
  AddLine('  Result.UnitsPerEm         := UnitsPerEm;');
  AddLine('  Result.Ascent             := Ascent;');
  AddLine('  Result.Descent            := Descent;');
  AddLine('  Result.FirstCharacter     := FirstCharacter;');
  AddLine('  Result.LastCharacter      := LastCharacter;');
  AddLine('  Result.ExtraCharacters    := ExtraCharacters;');
  AddLine('  Result.Regular.Advances   := RegularAdvances;');
  AddLine('  Result.Regular.InkTops    := RegularInkTops;');
  AddLine('  Result.Regular.InkBottoms := RegularInkBottoms;');
  AddLine('  Result.Bold.Advances      := BoldAdvances;');
  AddLine('  Result.Bold.InkTops       := BoldInkTops;');
  AddLine('  Result.Bold.InkBottoms    := BoldInkBottoms;');
  AddLine('end;');
  AddLine('');
  AddLine('end.');
end;

procedure TFontMetricsGenerator.AddLine(const Line: string);
begin
  FLines.Add(Line);
end;

function TFontMetricsGenerator.Glyphs: TArray<Char>;
begin
  Result := [];
  for var Code := FirstTableCharacter to LastTableCharacter do
  begin
    Result := Result + [Char(Code)];
  end;

  for var Character in ExtraCharacters do
  begin
    Result := Result + [Character];
  end;
end;

function TFontMetricsGenerator.ExtraCharacterLiterals: TArray<string>;
begin
  Result := [];
  for var Character in ExtraCharacters do
  begin
    Result := Result + [Format('#$%.4X', [Ord(Character)])];
  end;
end;

function TFontMetricsGenerator.MeasureAdvance(const Character: Char; const Bold: Boolean): Integer;
begin
  { GenericTypographic measuring leaves trailing spaces out, so a space measured on its
    own is 0 wide; between two flanking bars every character counts with its advance. }
  const Style = TextStyle(Bold);
  const Flanked = FCanvas.MeasureText(Format('|%s|', [Character]), Style).Width;
  const FlanksOnly = FCanvas.MeasureText(FlankText, Style).Width;
  Result := Round(Flanked - FlanksOnly);
end;

function TFontMetricsGenerator.MeasureInk(const Character: Char; const Bold: Boolean): TGlyphInk;
begin
  Result := Default(TGlyphInk);

  const EmHeight: Single = FFamily.GetEmHeight(FontStyleRegular);
  const Path = TGPGraphicsPath.Create;
  try
    Path.AddString(Character, 1, FFamily, FontStyle(Bold), EmHeight, MakePoint(0.0, 0.0), nil);
    var Bounds: TGPRectF;
    Path.GetBounds(Bounds);

    const HasInk = (Bounds.Height > 0);
    if HasInk then
    begin
      Result.Top := Round(Bounds.Y);
      Result.Bottom := Round(Bounds.Y + Bounds.Height);
    end;
  finally
    Path.Free;
  end;
end;

function TFontMetricsGenerator.FontStyle(const Bold: Boolean): Integer;
begin
  if Bold then
    Exit(FontStyleBold);

  Result := FontStyleRegular;
end;

function TFontMetricsGenerator.TextStyle(const Bold: Boolean): TChartTextStyle;
begin
  const EmHeight = FFamily.GetEmHeight(FontStyleRegular);
  Result := TChartTextStyle.Create(FTarget.FontName, EmHeight, Bold, TAlphaColors.Black);
end;

function TFontMetricsGenerator.IsControlCharacter(const Code: Integer): Boolean;
begin
  Result := (Code >= FirstControlCharacter) and (Code <= LastControlCharacter);
end;

function TFontMetricsGenerator.PascalString(const Text: string): string;
begin
  Result := Format('''%s''', [Text.Replace('''', '''''')]);
end;

begin
  try
    const Generator = TFontMetricsGenerator.Create(TFontMetricsTarget.FromCommandLine);
    try
      Generator.Generate;
    finally
      Generator.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
