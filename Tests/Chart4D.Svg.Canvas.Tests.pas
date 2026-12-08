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
unit Chart4D.Svg.Canvas.Tests;

/// <summary>
/// Tests for the parts of the SVG output below the export: <c>TSvgMarkup</c> (numbers,
/// colours, escaping), <c>TSvgTableTextMeasurer</c> (widths from a font table, in the
/// GDI+ convention) and the elements <c>TSvgChartCanvas</c> writes per drawing call.
/// </summary>

interface

uses
  DUnitX.TestFramework,
  Chart4D.Types,
  Chart4D.Canvas.Interfaces,
  Chart4D.Svg.Canvas,
  Chart4D.Svg.TextMeasurer.Interfaces,
  Chart4D.Svg.TextMetrics,
  Chart4D.Tests.Asserts;

type
  [TestFixture]
  TSvgMarkupTests = class
  public
    [Test]
    [TestCase('Whole', '3,3')]
    [TestCase('OneDecimal', '12.5,12.5')]
    [TestCase('Negative', '-0.25,-0.25')]
    [TestCase('RoundsToTwoDecimals', '1234.567,1234.57')]
    [TestCase('TrailingZerosGo', '2.10,2.1')]
    [TestCase('TinyNegativeIsZero', '-0.001,0')]
    procedure Number_Value_FormatsWithDotAndAtMostTwoDecimals(const Value: Double; const Expected: string);

    [Test]
    procedure Number_CommaDecimalLocale_StillWritesADot;

    [Test]
    [TestCase('Opaque', '255,1')]
    [TestCase('Half', '128,0.502')]
    [TestCase('Transparent', '0,0')]
    procedure Opacity_Alpha_FormatsAsFraction(const Alpha: Integer; const Expected: string);

    [Test]
    procedure RgbColor_DropsAlphaAndWritesLowerCaseHex;


    [Test]
    procedure EscapeText_MarkupCharacters_BecomeEntities;

    [Test]
    procedure EscapeText_CrLf_BecomesLineFeed;

    [Test]
    procedure EscapeText_InvalidXmlCharacters_AreLeftOut;

    [Test]
    procedure EscapeAttribute_QuotesAndLineBreaks_BecomeReferences;
  end;

  [TestFixture]
  TSvgTableTextMeasurerTests = class
  private
    FMeasurer: ISvgTextMeasurer;

    function SmallTable: TSvgFontMetrics;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Measure_Abc_SumsTheArialAdvances;

    [Test]
    procedure Measure_Bold_UsesTheBoldAdvances;

    [Test]
    procedure Measure_TrailingSpaces_AreLeftOutAndLeadingOnesCount;

    [Test]
    procedure Measure_EmptyText_IsZeroByZero;

    [Test]
    procedure Measure_EuroSign_UsesTheExtraTable;

    [Test]
    procedure Measure_ChineseCharacter_IsOneEmWide;

    [Test]
    procedure Ascent_IsTheArialAscentAtTheSize;

    [Test]
    procedure Measure_OwnTable_UsesItsUnitsPerEmAdvancesAndAscent;

    [Test]
    procedure Create_TablesOfDifferentLengths_Raises;
  end;

  [TestFixture]
  TSvgChartCanvasTests = class
  private
    FSvgCanvas: TSvgChartCanvas;
    FCanvas: IChartCanvas;

    function TextStyle(const Bold: Boolean = False): TChartTextStyle;
    function SvgDocument(const Markup: string): string;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Create_NilMeasurer_Raises;

    [Test]
    procedure DrawText_LeftTop_PutsTheBaselineOneAscentBelowTheAnchor;

    [Test]
    procedure DrawText_CenterMiddle_AnchorsTheMiddle;

    [Test]
    procedure DrawText_Right_AnchorsTheEnd;

    [Test]
    procedure DrawText_Bold_WritesFontWeight;

    [Test]
    procedure DrawText_OtherFont_WritesItsOwnFontFamily;

    [Test]
    procedure DrawText_TrailingSpaces_AreNotWritten;

    [Test]
    procedure DrawLine_Dashed_DashesThreeAndGapsOneStrokeWidth;

    [Test]
    procedure DrawPolygon_StrokesWithBevelJoinsAndNoFill;

    [Test]
    procedure FillRect_TransparentColor_WritesNothing;

    [Test]
    procedure FillRect_NegativeHeight_WritesANormalizedRect;

    [Test]
    procedure Markup_GroupNamesTheFontFamilyOnce;

    [Test]
    procedure FillRect_TranslucentColor_WritesRgbAndFillOpacity;

    [Test]
    procedure EndPart_TextsSharingFillAndSize_GroupTakesThemOver;

    [Test]
    procedure EndPart_LinesOfDifferentColours_KeepTheirStrokeAndShareTheWidth;

    [Test]
    procedure EndPart_LineBesideText_GroupTakesOverTheTextFill;

    [Test]
    procedure EndPart_NothingDrawn_LeavesThePartOut;

    [Test]
    procedure BeginPart_InsideAnotherPart_NestsItsGroup;

    [Test]
    procedure AppendMarkup_AddsItToTheEndOfThePart;

    [Test]
    [TestCase('Background', 'Background,chart4d-background')]
    [TestCase('AxisY', 'AxisY,chart4d-axis-y')]
    [TestCase('ValueLabels', 'ValueLabels,chart4d-value-labels')]
    [TestCase('DonutCenter', 'DonutCenter,chart4d-donut-center')]
    procedure PartClass_Part_IsPrefixedAndHyphenated(const Part: TChartPart; const Expected: string);

    [Test]
    [TestCase('Arial', 'Arial|Arial, Helvetica, sans-serif', '|')]
    [TestCase('Helvetica', 'Helvetica|Helvetica, Arial, sans-serif', '|')]
    [TestCase('NameWithSpace', 'Segoe UI|''Segoe UI'', Arial, Helvetica, sans-serif', '|')]
    procedure FontFamilyList_FontName_ListsItThenTheMetricFontsThenGeneric(const FontName, Expected: string);
  end;

implementation

uses
  System.RegularExpressions,
  System.SysUtils,
  System.Types,
  System.UITypes,
  Chart4D.Svg.FontMetrics,
  Chart4D.Svg.Markup,
  Chart4D.Tests.SvgSupport;

const
  { Arial advances in design units of 2048 per em, read from the font: a = b = 1139,
    c = 1024, the euro sign 1139; ascent 1854 and descent 434. }
  AbcRegularUnits = 1139 + 1139 + 1024;
  AbcBoldUnits = 1139 + 1251 + 1139;
  ArialHeightUnits = 1854 + 434;
  UnitsPerEm = 2048;
  Tolerance = 0.001;
  ChartFont = 'Arial';

{ TSvgMarkupTests }

procedure TSvgMarkupTests.Number_Value_FormatsWithDotAndAtMostTwoDecimals(const Value: Double; const Expected: string);
begin
  const Actual = TSvgMarkup.Number(Value);

  Assert.AreEqual(Expected, Actual);
end;

procedure TSvgMarkupTests.Number_CommaDecimalLocale_StillWritesADot;
begin
  const SavedSettings = FormatSettings;
  FormatSettings.DecimalSeparator := ',';
  try
    Assert.AreEqual('12.5', TSvgMarkup.Number(12.5));
  finally
    FormatSettings := SavedSettings;
  end;
end;

procedure TSvgMarkupTests.Opacity_Alpha_FormatsAsFraction(const Alpha: Integer; const Expected: string);
begin
  const Actual = TSvgMarkup.Opacity(Alpha);

  Assert.AreEqual(Expected, Actual);
end;

procedure TSvgMarkupTests.RgbColor_DropsAlphaAndWritesLowerCaseHex;
begin
  Assert.AreEqual('#1380a1', TSvgMarkup.RgbColor($801380A1));
end;

procedure TSvgMarkupTests.EscapeText_MarkupCharacters_BecomeEntities;
begin
  Assert.AreEqual('R&amp;D &lt;costs&gt; "2024"', TSvgMarkup.EscapeText('R&D <costs> "2024"'));
end;

procedure TSvgMarkupTests.EscapeText_CrLf_BecomesLineFeed;
begin
  Assert.AreEqual('Netherlands'#10'2020: 81.4', TSvgMarkup.EscapeText('Netherlands'#13#10'2020: 81.4'));
end;

procedure TSvgMarkupTests.EscapeText_InvalidXmlCharacters_AreLeftOut;
begin
  Assert.AreEqual('ab'#9'c', TSvgMarkup.EscapeText('a'#0'b'#9#27'c'#$FFFE));
end;

procedure TSvgMarkupTests.EscapeAttribute_QuotesAndLineBreaks_BecomeReferences;
begin
  Assert.AreEqual('&quot;A&quot;&#10;&lt;B&gt;', TSvgMarkup.EscapeAttribute('"A"'#13#10'<B>'));
end;

{ TSvgTableTextMeasurerTests }

procedure TSvgTableTextMeasurerTests.Setup;
begin
  FMeasurer := TSvgTableTextMeasurer.Create(TSvgArialFontMetrics.Metrics);
end;

procedure TSvgTableTextMeasurerTests.TearDown;
begin
  FMeasurer := nil;
end;

function TSvgTableTextMeasurerTests.SmallTable: TSvgFontMetrics;
begin
  Result.FontName := 'Small';
  Result.UnitsPerEm := 1000;
  Result.Ascent := 800;
  Result.Descent := 200;
  Result.FirstCharacter := Ord('A');
  Result.LastCharacter := Ord('B');
  Result.ExtraCharacters := [];
  Result.Regular.Advances := [500, 600];
  Result.Regular.InkTops := [100, 300];
  Result.Regular.InkBottoms := [800, 950];
  Result.Bold.Advances := [550, 650];
  Result.Bold.InkTops := [100, 300];
  Result.Bold.InkBottoms := [800, 950];
end;

procedure TSvgTableTextMeasurerTests.Measure_Abc_SumsTheArialAdvances;
begin
  const Size = FMeasurer.Measure('abc', TChartTextStyle.Create(ChartFont, 16, False, TAlphaColors.Black));

  Assert.AreEqual(Double(AbcRegularUnits * 16 / UnitsPerEm), Double(Size.Width), Tolerance);
  Assert.AreEqual(Double(ArialHeightUnits * 16 / UnitsPerEm), Double(Size.Height), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_Bold_UsesTheBoldAdvances;
begin
  const Size = FMeasurer.Measure('abc', TChartTextStyle.Create(ChartFont, 16, True, TAlphaColors.Black));

  Assert.AreEqual(Double(AbcBoldUnits * 16 / UnitsPerEm), Double(Size.Width), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_TrailingSpaces_AreLeftOutAndLeadingOnesCount;
begin
  const Style = TChartTextStyle.Create(ChartFont, 16, False, TAlphaColors.Black);
  const Plain = FMeasurer.Measure('abc', Style).Width;

  const Trailing = FMeasurer.Measure('abc  ', Style).Width;
  const Leading = FMeasurer.Measure(' abc', Style).Width;

  Assert.AreEqual(Double(Plain), Double(Trailing), Tolerance);
  Assert.AreEqual(Double(Plain + 569 * 16 / UnitsPerEm), Double(Leading), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_EmptyText_IsZeroByZero;
begin
  const Size = FMeasurer.Measure('', TChartTextStyle.Create(ChartFont, 16, False, TAlphaColors.Black));

  Assert.AreEqual(Double(0), Double(Size.Width), Tolerance);
  Assert.AreEqual(Double(0), Double(Size.Height), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_EuroSign_UsesTheExtraTable;
begin
  const Size = FMeasurer.Measure(#$20AC, TChartTextStyle.Create(ChartFont, 16, False, TAlphaColors.Black));

  Assert.AreEqual(Double(1139 * 16 / UnitsPerEm), Double(Size.Width), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_ChineseCharacter_IsOneEmWide;
begin
  const Size = FMeasurer.Measure(#$4E2D, TChartTextStyle.Create(ChartFont, 16, False, TAlphaColors.Black));

  Assert.AreEqual(Double(16), Double(Size.Width), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Measure_OwnTable_UsesItsUnitsPerEmAdvancesAndAscent;
begin
  const Measurer: ISvgTextMeasurer = TSvgTableTextMeasurer.Create(SmallTable);
  const Style = TChartTextStyle.Create('Small', 10, False, TAlphaColors.Black);

  const Size = Measurer.Measure('AB', Style);
  const PastTheTable = Measurer.Measure('C', Style);
  const Ascent = Measurer.Ascent(Style);

  Assert.AreEqual(Double(11), Double(Size.Width), Tolerance, 'A and B: 500 + 600 units at 10 px per 1000');
  Assert.AreEqual(Double(10), Double(Size.Height), Tolerance, 'ascent plus descent is one em');
  Assert.AreEqual(Double(5), Double(PastTheTable.Width), Tolerance, 'half an em without an n in the table');
  Assert.AreEqual(Double(8.5), Double(Measurer.MeasureInkHeight('AB', Style)), Tolerance,
                  'from the top of A at 100 to the bottom of B at 950');
  Assert.AreEqual(Double(0), Double(Measurer.MeasureInkHeight(' ', Style)), Tolerance, 'a space has no ink');
  Assert.AreEqual(Double(8), Double(Ascent), Tolerance);
end;

procedure TSvgTableTextMeasurerTests.Create_TablesOfDifferentLengths_Raises;
begin
  var Table := SmallTable;
  Table.Bold.Advances := [550];

  Assert.WillRaise(
    procedure
    begin
      TSvgTableTextMeasurer.Create(Table).Free;
    end,
    EChart4DException);
end;

procedure TSvgTableTextMeasurerTests.Ascent_IsTheArialAscentAtTheSize;
begin
  const Ascent = FMeasurer.Ascent(TChartTextStyle.Create(ChartFont, 18, False, TAlphaColors.Black));

  Assert.AreEqual(Double(1854 * 18 / UnitsPerEm), Double(Ascent), Tolerance);
end;

{ TSvgChartCanvasTests }

procedure TSvgChartCanvasTests.Setup;
begin
  FSvgCanvas := TSvgChartCanvas.Create(ChartFont, TSvgTableTextMeasurer.Create(TSvgArialFontMetrics.Metrics));
  FCanvas := FSvgCanvas;
end;

procedure TSvgChartCanvasTests.TearDown;
begin
  FSvgCanvas := nil;
  FCanvas := nil;
end;

function TSvgChartCanvasTests.TextStyle(const Bold: Boolean = False): TChartTextStyle;
begin
  Result := TChartTextStyle.Create(ChartFont, 18, Bold, $FF222222);
end;

procedure TSvgChartCanvasTests.Create_NilMeasurer_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TSvgChartCanvas.Create(ChartFont, nil).Free;
    end,
    EChart4DException);
end;

procedure TSvgChartCanvasTests.DrawText_LeftTop_PutsTheBaselineOneAscentBelowTheAnchor;
begin
  FCanvas.DrawText(10, 20, 'Hi', TextStyle, TTextAlignH.Left, TTextAlignV.Top);

  Assert.Contains(FSvgCanvas.Markup, '<text x="10" y="36.29" font-size="18" fill="#222222">Hi</text>');
end;

procedure TSvgChartCanvasTests.DrawText_CenterMiddle_AnchorsTheMiddle;
begin
  FCanvas.DrawText(100, 50, 'Hi', TextStyle, TTextAlignH.Center, TTextAlignV.Middle);

  const HalfHeight = (1854 + 434) * 18 / UnitsPerEm / 2;
  const Baseline = TSvgMarkup.Number(50 - HalfHeight + 1854 * 18 / UnitsPerEm);
  Assert.Contains(FSvgCanvas.Markup, Format('<text x="100" y="%s" text-anchor="middle"', [Baseline]));
end;

procedure TSvgChartCanvasTests.DrawText_Right_AnchorsTheEnd;
begin
  FCanvas.DrawText(100, 50, 'Hi', TextStyle, TTextAlignH.Right, TTextAlignV.Top);

  Assert.Contains(FSvgCanvas.Markup, ' text-anchor="end"');
end;

procedure TSvgChartCanvasTests.DrawText_Bold_WritesFontWeight;
begin
  FCanvas.DrawText(0, 0, 'Title', TextStyle(True), TTextAlignH.Left, TTextAlignV.Top);

  Assert.Contains(FSvgCanvas.Markup, 'font-size="18" font-weight="bold"');
end;

procedure TSvgChartCanvasTests.DrawText_OtherFont_WritesItsOwnFontFamily;
begin
  const Style = TChartTextStyle.Create('Georgia', 12, False, TAlphaColors.Black);

  FCanvas.DrawText(0, 0, 'Serif', Style, TTextAlignH.Left, TTextAlignV.Top);

  Assert.Contains(FSvgCanvas.Markup, 'font-family="Georgia, Arial, Helvetica, sans-serif" font-size="12"');
end;

procedure TSvgChartCanvasTests.DrawText_TrailingSpaces_AreNotWritten;
begin
  FCanvas.DrawText(0, 0, ' 42  ', TextStyle, TTextAlignH.Right, TTextAlignV.Top);

  Assert.Contains(FSvgCanvas.Markup, '> 42</text>');
end;

procedure TSvgChartCanvasTests.DrawLine_Dashed_DashesThreeAndGapsOneStrokeWidth;
begin
  FCanvas.DrawLine(0, 10, 100, 10, $FF333333, 2, True);

  Assert.Contains(FSvgCanvas.Markup,
                  '<line x1="0" y1="10" x2="100" y2="10" stroke="#333333" stroke-width="2" stroke-dasharray="6,2"/>');
end;

procedure TSvgChartCanvasTests.DrawPolygon_StrokesWithBevelJoinsAndNoFill;
begin
  FCanvas.DrawPolygon([TPointF.Create(0, 0), TPointF.Create(10, 0), TPointF.Create(5, 8.5)], $FFFFFFFF, 1.5);

  Assert.Contains(FSvgCanvas.Markup,
                  '<polygon points="0,0 10,0 5,8.5" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linejoin="bevel"/>');
end;

procedure TSvgChartCanvasTests.FillRect_TransparentColor_WritesNothing;
begin
  FCanvas.FillRect(TRectF.Create(0, 0, 10, 10), $00FFFFFF);

  Assert.DoesNotContain(FSvgCanvas.Markup, '<rect');
end;

procedure TSvgChartCanvasTests.FillRect_NegativeHeight_WritesANormalizedRect;
begin
  FCanvas.FillRect(TRectF.Create(10, 50, 30, 20), $FF1380A1);

  Assert.Contains(FSvgCanvas.Markup, '<rect x="10" y="20" width="20" height="30" fill="#1380a1"/>');
end;

procedure TSvgChartCanvasTests.Markup_GroupNamesTheFontFamilyOnce;
begin
  FCanvas.DrawText(0, 0, 'One', TextStyle, TTextAlignH.Left, TTextAlignV.Top);
  FCanvas.DrawText(0, 30, 'Two', TextStyle, TTextAlignH.Left, TTextAlignV.Top);

  const Markup = FSvgCanvas.Markup;

  Assert.StartsWith('<g class="chart4d-chart" font-family="Arial, Helvetica, sans-serif" fill-rule="evenodd" ' +
                    'xml:space="preserve">', Markup);
  Assert.AreEqual(1, TRegEx.Matches(Markup, 'font-family=').Count);
end;

procedure TSvgChartCanvasTests.FillRect_TranslucentColor_WritesRgbAndFillOpacity;
begin
  FCanvas.FillRect(TRectF.Create(0, 0, 10, 10), $80FF0000);

  Assert.Contains(FSvgCanvas.Markup, 'fill="#ff0000" fill-opacity="0.502"');
end;

procedure TSvgChartCanvasTests.EndPart_TextsSharingFillAndSize_GroupTakesThemOver;
begin
  FSvgCanvas.BeginPart(TChartPart.AxisY);
  FCanvas.DrawText(40, 10, '80', TextStyle, TTextAlignH.Right, TTextAlignV.Middle);
  FCanvas.DrawText(40, 50, '40', TextStyle, TTextAlignH.Right, TTextAlignV.Middle);
  FSvgCanvas.EndPart;

  const Root = TSvgTestDocument.Parse(SvgDocument(FSvgCanvas.Markup)).DocumentElement;
  const Group = TSvgTestDocument.WithClass(Root, 'chart4d-axis-y')[0];
  const Texts = TSvgTestDocument.Descendants(Group, 'text');

  Assert.AreEqual('18', TSvgTestDocument.Attribute(Group, 'font-size'));
  Assert.AreEqual('#222222', TSvgTestDocument.Attribute(Group, 'fill'));
  Assert.AreEqual('end', TSvgTestDocument.Attribute(Group, 'text-anchor'));
  Assert.AreEqual(2, Length(Texts));
  for var Text in Texts do
  begin
    Assert.IsFalse(Text.HasAttribute('font-size') or Text.HasAttribute('fill') or Text.HasAttribute('text-anchor'));
  end;
end;

procedure TSvgChartCanvasTests.EndPart_LinesOfDifferentColours_KeepTheirStrokeAndShareTheWidth;
begin
  FSvgCanvas.BeginPart(TChartPart.Grid);
  FCanvas.DrawLine(0, 10, 100, 10, $FFCBCBCB, 1, False);
  FCanvas.DrawLine(0, 20, 100, 20, $FF333333, 1, False);
  FSvgCanvas.EndPart;

  const Root = TSvgTestDocument.Parse(SvgDocument(FSvgCanvas.Markup)).DocumentElement;
  const Group = TSvgTestDocument.WithClass(Root, 'chart4d-grid')[0];
  const Lines = TSvgTestDocument.Descendants(Group, 'line');

  Assert.AreEqual('1', TSvgTestDocument.Attribute(Group, 'stroke-width'));
  Assert.IsFalse(Group.HasAttribute('stroke'));
  Assert.AreEqual('#cbcbcb', TSvgTestDocument.Attribute(Lines[0], 'stroke'));
  Assert.AreEqual('#333333', TSvgTestDocument.Attribute(Lines[1], 'stroke'));
end;

procedure TSvgChartCanvasTests.EndPart_LineBesideText_GroupTakesOverTheTextFill;
begin
  FSvgCanvas.BeginPart(TChartPart.Source);
  FCanvas.DrawLine(16, 400, 624, 400, $FF222222, 1, False);
  FCanvas.DrawText(16, 410, 'Source: World Bank', TextStyle, TTextAlignH.Left, TTextAlignV.Top);
  FSvgCanvas.EndPart;

  const Root = TSvgTestDocument.Parse(SvgDocument(FSvgCanvas.Markup)).DocumentElement;
  const Group = TSvgTestDocument.WithClass(Root, 'chart4d-source')[0];

  Assert.AreEqual('#222222', TSvgTestDocument.Attribute(Group, 'fill'), 'a line has no fill to inherit');
  Assert.IsFalse(Group.HasAttribute('stroke'), 'the text would take a stroke over as an outline');
  Assert.AreEqual('#222222', TSvgTestDocument.Attribute(TSvgTestDocument.Descendants(Group, 'line')[0], 'stroke'));
end;

procedure TSvgChartCanvasTests.EndPart_NothingDrawn_LeavesThePartOut;
begin
  FSvgCanvas.BeginPart(TChartPart.Annotations);
  FSvgCanvas.EndPart;

  Assert.DoesNotContain(FSvgCanvas.Markup, 'chart4d-annotations');
end;

procedure TSvgChartCanvasTests.BeginPart_InsideAnotherPart_NestsItsGroup;
begin
  FSvgCanvas.BeginPart(TChartPart.Plot);
  FCanvas.FillCircle(50, 50, 40, $FF1380A1);
  FSvgCanvas.BeginPart(TChartPart.SegmentLabels);
  FCanvas.DrawText(50, 50, 'A (100%)', TextStyle, TTextAlignH.Center, TTextAlignV.Middle);
  FSvgCanvas.EndPart;
  FSvgCanvas.EndPart;

  const Root = TSvgTestDocument.Parse(SvgDocument(FSvgCanvas.Markup)).DocumentElement;
  const Plot = TSvgTestDocument.WithClass(Root, 'chart4d-plot')[0];

  Assert.AreEqual(1, Length(TSvgTestDocument.WithClass(Plot, 'chart4d-segment-labels')));
  Assert.AreEqual('#1380a1', TSvgTestDocument.Attribute(TSvgTestDocument.Descendants(Plot, 'circle')[0], 'fill'),
                  'a part with a nested part keeps its own attributes on its elements');
end;

procedure TSvgChartCanvasTests.AppendMarkup_AddsItToTheEndOfThePart;
begin
  FSvgCanvas.BeginPart(TChartPart.Plot);
  FCanvas.FillCircle(50, 50, 4, $FF1380A1);
  FSvgCanvas.EndPart;
  FSvgCanvas.BeginPart(TChartPart.Source);
  FCanvas.DrawText(0, 0, 'Source', TextStyle, TTextAlignH.Left, TTextAlignV.Top);
  FSvgCanvas.EndPart;

  FSvgCanvas.AppendMarkup(TChartPart.Plot, '<g class="appended"/>');

  const Root = TSvgTestDocument.Parse(SvgDocument(FSvgCanvas.Markup)).DocumentElement;
  const Plot = TSvgTestDocument.WithClass(Root, 'chart4d-plot')[0];
  const PlotChildren = TSvgTestDocument.ElementChildren(Plot);
  Assert.AreEqual('appended', TSvgTestDocument.Attribute(PlotChildren[High(PlotChildren)], 'class'));
end;

procedure TSvgChartCanvasTests.PartClass_Part_IsPrefixedAndHyphenated(const Part: TChartPart; const Expected: string);
begin
  Assert.AreEqual(Expected, TSvgChartCanvas.PartClass(Part));
end;

function TSvgChartCanvasTests.SvgDocument(const Markup: string): string;
begin
  Result := Format('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">%s</svg>',
                   [Markup]);
end;

procedure TSvgChartCanvasTests.FontFamilyList_FontName_ListsItThenTheMetricFontsThenGeneric(const FontName,
                                                                                            Expected: string);
begin
  const Actual = TSvgChartCanvas.FontFamilyList(FontName);

  Assert.AreEqual(Expected, Actual);
end;

end.
