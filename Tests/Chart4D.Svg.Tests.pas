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
unit Chart4D.Svg.Tests;

/// <summary>
/// Tests for <c>TChartSvgExport</c>: every chart kind gives well-formed SVG with its
/// elements, text is escaped, numbers use a dot whatever the locale, the accessibility
/// attributes are present with ids unique per export, every data point has a
/// <c>&lt;title&gt;</c> with its tooltip text, and the file output is UTF-8 with an XML
/// declaration.
/// </summary>

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Xml.XMLIntf,
  Chart4D.Types,
  Chart4D.Canvas.Interfaces,
  Chart4D.Plot,
  Chart4D.Svg,
  Chart4D.Svg.TextMeasurer.Interfaces,
  Chart4D.Tests.Asserts;

type
  [TestFixture]
  TChartSvgExportTests = class
  private
    FPlot: TChartPlot;
    FExport: TChartSvgExport;
    FAfterRenderSender: TObject;
    FRenderedPlotBounds: TRectF;

    function RenderDocument: IXMLDocument;
    function DataPoints(const Document: IXMLDocument): TArray<IXMLNode>;
    function TitleOf(const Node: IXMLNode): string;
    function PartOf(const Root: IXMLNode; const PartClass: string): IXMLNode;
    function TextsOf(const Node: IXMLNode): TArray<string>;
    procedure DecorateLifeExpectancy;
    procedure UsePlot(const Plot: TChartPlot);
    procedure EmptyEveryTooltip(Sender: TObject; const Info: TChartHitInfo; var Text: string);
    procedure ReplaceTooltipOfFirstPoint(Sender: TObject; const Info: TChartHitInfo; var Text: string);
    procedure DrawAnnotation(Sender: TObject; const Canvas: IChartCanvas; const Layout: TChartRenderLayout);
    procedure RecordPlotBounds(Sender: TObject; const Canvas: IChartCanvas; const Layout: TChartRenderLayout);
    procedure AssertNumbersUseDot(const Node: IXMLNode);

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('Line', 'Line')]
    [TestCase('Bar', 'Bar')]
    [TestCase('GroupedBar', 'GroupedBar')]
    [TestCase('StackedBar', 'StackedBar')]
    [TestCase('Dumbbell', 'Dumbbell')]
    [TestCase('Histogram', 'Histogram')]
    [TestCase('Area', 'Area')]
    [TestCase('Scatter', 'Scatter')]
    [TestCase('DotPlot', 'DotPlot')]
    [TestCase('Range', 'Range')]
    [TestCase('Arrow', 'Arrow')]
    [TestCase('Pie', 'Pie')]
    [TestCase('Donut', 'Donut')]
    procedure ToSvg_EveryChartKind_IsWellFormedWithTextShapesAndDataPoints(const Kind: TChartKind);

    [Test]
    procedure ToSvg_Root_IsStandaloneSvg11WithSizeAndViewBox;

    [Test]
    procedure ToSvg_Root_HasRoleImgAndLabelledByTitleAndDesc;

    [Test]
    procedure ToSvg_TitleAndDesc_AreTheFirstTwoChildren;

    [Test]
    procedure ToSvg_TwoCharts_GetDifferentIds;

    [Test]
    procedure ToSvg_IdPrefix_NamesTitleAndDesc;

    [Test]
    [TestCase('StartsWithDigit', '1chart')]
    [TestCase('HoldsSpace', 'my chart')]
    [TestCase('HoldsQuote', 'my"chart')]
    procedure IdPrefix_NotAnXmlName_Raises(const Prefix: string);

    [Test]
    procedure ToSvg_Title_IsThePlotTitle;

    [Test]
    procedure ToSvg_NoPlotTitle_TitleIsTheKindName;

    [Test]
    procedure ToSvg_Description_IsGeneratedFromThePlot;

    [Test]
    procedure ToSvg_DescriptionProperty_ReplacesTheGeneratedOne;

    [Test]
    procedure ToSvg_PieDescription_NamesTheSegments;

    [Test]
    procedure ToSvg_MarkupCharactersInText_AreEscaped;

    [Test]
    procedure ToSvg_ControlCharactersInText_AreLeftOut;

    [Test]
    procedure ToSvg_CommaDecimalLocale_WritesEveryNumberWithADot;

    [Test]
    procedure ToSvg_BarChart_HasOneTitledDataPointPerBar;

    [Test]
    procedure ToSvg_LineChart_GroupsDataPointsPerSeries;

    [Test]
    procedure ToSvg_DataPointTitle_IsTheDefaultTooltipText;

    [Test]
    procedure ToSvg_TooltipFormat_FillsEveryTitle;

    [Test]
    procedure ToSvg_OnTooltipText_ReplacesTheTitle;

    [Test]
    procedure ToSvg_OnTooltipTextEmptiesText_LeavesThePointOut;

    [Test]
    procedure ToSvg_ShowTooltipsOff_HasNoDataPointLayer;

    [Test]
    procedure ToSvg_PieAndDonut_HaveAPathPerWedge;

    [Test]
    procedure ToSvg_LineChart_GroupsEveryPartInDrawingOrder;

    [Test]
    procedure ToSvg_LineChart_EveryPartHoldsItsOwnElements;

    [Test]
    procedure ToSvg_AxisLabels_ShareTheirFontAndFillOnTheGroup;

    [Test]
    procedure ToSvg_HorizontalBarChart_PutsTheValueLabelsAlongTheBottom;

    [Test]
    procedure ToSvg_Donut_NestsSegmentLabelsAndCentreTextInThePlot;

    [Test]
    procedure ToSvg_OnAfterRender_DrawsIntoTheSvg;

    [Test]
    procedure ToSvg_InjectedTextMeasurer_LaysTheChartOutWithIt;

    [Test]
    procedure ToSvg_TranslucentColor_WritesRgbAndOpacity;

    [Test]
    procedure ToSvg_Logo_IsEmbeddedAsPngDataUri;

    [Test]
    procedure ToSvg_NoSeries_Raises;

    [Test]
    procedure ToSvg_ZeroWidth_Raises;

    [Test]
    procedure Create_NilPlot_Raises;

    [Test]
    procedure SaveToStream_WritesUtf8WithXmlDeclarationAndNoBom;

    [Test]
    procedure Parse_MalformedMarkup_Raises;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  System.UITypes,
  Chart4D.Tests.SvgSupport;

type
  /// <summary>
  /// Measures every character 30 pixels wide and every line 40 high with its baseline at
  /// 30, far from Arial, so a layout made with it is easy to tell apart. Counts its calls.
  /// </summary>
  TWideTextMeasurer = class(TInterfacedObject, ISvgTextMeasurer)
  private
    FMeasureCount: Integer;

  public
    function Measure(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    function Ascent(const TextStyle: TChartTextStyle): Single;
    function MeasureInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;

    property MeasureCount: Integer read FMeasureCount;
  end;

const
  WideCharacterWidth = 30;
  WideLineHeight = 40;
  WideAscent = 30;

function TWideTextMeasurer.Measure(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
begin
  Inc(FMeasureCount);
  if Text.IsEmpty then
    Exit(TSizeF.Create(0, 0));

  Result := TSizeF.Create(Text.Length * WideCharacterWidth, WideLineHeight);
end;

function TWideTextMeasurer.Ascent(const TextStyle: TChartTextStyle): Single;
begin
  Result := WideAscent;
end;

function TWideTextMeasurer.MeasureInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
begin
  Result := 0;
end;

const
  NumericAttributes: array[0..12] of string = ('x', 'y', 'x1', 'y1', 'x2', 'y2', 'width', 'height', 'cx', 'cy',
                                                'r', 'font-size', 'stroke-width');
  NumberPattern = '^-?\d+(\.\d{1,2})?$';
  OpacityPattern = '^\d(\.\d{1,3})?$';
  PointsPattern = '^-?\d+(\.\d{1,2})?,-?\d+(\.\d{1,2})?( -?\d+(\.\d{1,2})?,-?\d+(\.\d{1,2})?)*$';
  PathPattern = '^([MLAZ]|-?\d+(\.\d{1,2})?(,-?\d+(\.\d{1,2})?)?|[ ])*$';

procedure TChartSvgExportTests.Setup;
begin
  UsePlot(TSvgTestPlots.LifeExpectancy);
  FAfterRenderSender := nil;
end;

procedure TChartSvgExportTests.TearDown;
begin
  FreeAndNil(FExport);
  FreeAndNil(FPlot);
end;

procedure TChartSvgExportTests.UsePlot(const Plot: TChartPlot);
begin
  FExport.Free;
  FPlot.Free;
  FPlot := Plot;
  FExport := TChartSvgExport.Create(FPlot);
end;

function TChartSvgExportTests.RenderDocument: IXMLDocument;
begin
  Result := TSvgTestDocument.Parse(FExport.ToSvg);
end;

function TChartSvgExportTests.DataPoints(const Document: IXMLDocument): TArray<IXMLNode>;
begin
  Result := TSvgTestDocument.WithClass(Document.DocumentElement, 'chart4d-data-point');
end;

function TChartSvgExportTests.TitleOf(const Node: IXMLNode): string;
begin
  const Titles = TSvgTestDocument.Descendants(Node, 'title');
  Assert.AreEqual(1, Length(Titles), 'every data point has exactly one title');
  Result := Titles[0].Text;
end;

procedure TChartSvgExportTests.EmptyEveryTooltip(Sender: TObject; const Info: TChartHitInfo; var Text: string);
begin
  Text := '';
end;

procedure TChartSvgExportTests.ReplaceTooltipOfFirstPoint(Sender: TObject; const Info: TChartHitInfo; var Text: string);
begin
  const IsFirstPoint = (Info.SeriesIndex = 0) and (Info.PointIndex = 0);
  if IsFirstPoint then
    Text := 'Replaced';
end;

procedure TChartSvgExportTests.DrawAnnotation(Sender: TObject; const Canvas: IChartCanvas;
                                              const Layout: TChartRenderLayout);
begin
  FAfterRenderSender := Sender;
  const TextStyle = TChartTextStyle.Create('Arial', 12, False, TAlphaColors.Black);
  Canvas.DrawText(Layout.PlotBounds.Left, Layout.PlotBounds.Top, 'Drawn after render', TextStyle,
                  TTextAlignH.Left, TTextAlignV.Top);
end;

procedure TChartSvgExportTests.RecordPlotBounds(Sender: TObject; const Canvas: IChartCanvas;
                                                const Layout: TChartRenderLayout);
begin
  FRenderedPlotBounds := Layout.PlotBounds;
end;

procedure TChartSvgExportTests.AssertNumbersUseDot(const Node: IXMLNode);
begin
  for var Name in NumericAttributes do
  begin
    const Value = TSvgTestDocument.Attribute(Node, Name);
    if not Value.IsEmpty then
      Assert.IsTrue(TRegEx.IsMatch(Value, NumberPattern), Format('%s="%s" on <%s>', [Name, Value, Node.LocalName]));
  end;

  for var Name in ['fill-opacity', 'stroke-opacity'] do
  begin
    const Value = TSvgTestDocument.Attribute(Node, Name);
    if not Value.IsEmpty then
      Assert.IsTrue(TRegEx.IsMatch(Value, OpacityPattern), Format('%s="%s"', [Name, Value]));
  end;

  const Points = TSvgTestDocument.Attribute(Node, 'points');
  if not Points.IsEmpty then
    Assert.IsTrue(TRegEx.IsMatch(Points, PointsPattern), Format('points="%s"', [Points]));

  const PathData = TSvgTestDocument.Attribute(Node, 'd');
  if not PathData.IsEmpty then
    Assert.IsTrue(TRegEx.IsMatch(PathData, PathPattern), Format('d="%s"', [PathData]));
end;

procedure TChartSvgExportTests.ToSvg_EveryChartKind_IsWellFormedWithTextShapesAndDataPoints(const Kind: TChartKind);
begin
  UsePlot(TSvgTestPlots.SampleOfKind(Kind));

  const Document = RenderDocument;

  const Root = Document.DocumentElement;
  Assert.AreEqual('svg', string(Root.LocalName));
  Assert.IsTrue(Length(TSvgTestDocument.Descendants(Root, 'text')) > 0, 'text elements');
  const ShapeCount = Length(TSvgTestDocument.Descendants(Root, 'rect')) +
                     Length(TSvgTestDocument.Descendants(Root, 'polygon')) +
                     Length(TSvgTestDocument.Descendants(Root, 'polyline')) +
                     Length(TSvgTestDocument.Descendants(Root, 'circle')) +
                     Length(TSvgTestDocument.Descendants(Root, 'line'));
  Assert.IsTrue(ShapeCount > 1, 'shapes besides the background');
  Assert.IsTrue(Length(DataPoints(Document)) > 0, 'data points');
end;

procedure TChartSvgExportTests.ToSvg_Root_IsStandaloneSvg11WithSizeAndViewBox;
begin
  const Root = TSvgTestDocument.Parse(FExport.ToSvg(800, 500)).DocumentElement;

  Assert.AreEqual('http://www.w3.org/2000/svg', string(Root.NamespaceURI));
  Assert.AreEqual('1.1', TSvgTestDocument.Attribute(Root, 'version'));
  Assert.AreEqual('800', TSvgTestDocument.Attribute(Root, 'width'));
  Assert.AreEqual('500', TSvgTestDocument.Attribute(Root, 'height'));
  Assert.AreEqual('0 0 800 500', TSvgTestDocument.Attribute(Root, 'viewBox'));
end;

procedure TChartSvgExportTests.ToSvg_Root_HasRoleImgAndLabelledByTitleAndDesc;
begin
  const Root = RenderDocument.DocumentElement;

  const Children = TSvgTestDocument.ElementChildren(Root);
  const TitleId = TSvgTestDocument.Attribute(Children[0], 'id');
  const DescId = TSvgTestDocument.Attribute(Children[1], 'id');
  Assert.AreEqual('img', TSvgTestDocument.Attribute(Root, 'role'));
  Assert.IsFalse(TitleId.IsEmpty, 'title id');
  Assert.IsFalse(DescId.IsEmpty, 'desc id');
  Assert.AreEqual(Format('%s %s', [TitleId, DescId]), TSvgTestDocument.Attribute(Root, 'aria-labelledby'));
end;

procedure TChartSvgExportTests.ToSvg_TitleAndDesc_AreTheFirstTwoChildren;
begin
  const Children = TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement);

  Assert.AreEqual('title', string(Children[0].LocalName));
  Assert.AreEqual('desc', string(Children[1].LocalName));
end;

procedure TChartSvgExportTests.ToSvg_TwoCharts_GetDifferentIds;
begin
  const SecondPlot = TSvgTestPlots.SampleOfKind(TChartKind.Bar);
  try
    const SecondExport = TChartSvgExport.Create(SecondPlot);
    try
      const First = RenderDocument.DocumentElement;
      const Second = TSvgTestDocument.Parse(SecondExport.ToSvg).DocumentElement;

      var Ids: TArray<string> := [];
      for var Root in [First, Second] do
      begin
        for var Element in TSvgTestDocument.AllElements(Root) do
        begin
          const Id = TSvgTestDocument.Attribute(Element, 'id');
          if not Id.IsEmpty then
            Ids := Ids + [Id];
        end;
      end;

      Assert.AreEqual(4, Length(Ids), 'a title and a desc id per chart');
      for var Index := 0 to High(Ids) do
      begin
        for var Other := Index + 1 to High(Ids) do
        begin
          Assert.AreNotEqual(Ids[Index], Ids[Other]);
        end;
      end;
    finally
      SecondExport.Free;
    end;
  finally
    SecondPlot.Free;
  end;
end;

procedure TChartSvgExportTests.ToSvg_IdPrefix_NamesTitleAndDesc;
begin
  FExport.IdPrefix := 'life-expectancy';

  const Root = RenderDocument.DocumentElement;

  Assert.AreEqual('life-expectancy-title life-expectancy-desc', TSvgTestDocument.Attribute(Root, 'aria-labelledby'));
  Assert.AreEqual('life-expectancy-title', TSvgTestDocument.Attribute(TSvgTestDocument.ElementChildren(Root)[0], 'id'));
end;

procedure TChartSvgExportTests.IdPrefix_NotAnXmlName_Raises(const Prefix: string);
begin
  Assert.WillRaise(
    procedure
    begin
      FExport.IdPrefix := Prefix;
    end,
    EChart4DException);
end;

procedure TChartSvgExportTests.ToSvg_Title_IsThePlotTitle;
begin
  const Title = TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[0];

  Assert.AreEqual('Life expectancy', string(Title.Text));
end;

procedure TChartSvgExportTests.ToSvg_NoPlotTitle_TitleIsTheKindName;
begin
  FPlot.Kind := TChartKind.Scatter;
  FPlot.Title := '';

  const Title = TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[0];

  Assert.AreEqual('Scatter chart', string(Title.Text));
end;

procedure TChartSvgExportTests.ToSvg_Description_IsGeneratedFromThePlot;
begin
  const Description = string(TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[1].Text);

  Assert.AreEqual('Selected countries, 1960-2020. Line chart with 2 series: Netherlands and Belgium. ' +
                  'X values from 1960 to 2020. Values from 69.7 to 81.4. Source: World Bank.',
                  Description);
end;

procedure TChartSvgExportTests.ToSvg_DescriptionProperty_ReplacesTheGeneratedOne;
begin
  FExport.Description := 'Both countries live longer every decade.';

  const Description = string(TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[1].Text);

  Assert.AreEqual('Both countries live longer every decade.', Description);
end;

procedure TChartSvgExportTests.ToSvg_PieDescription_NamesTheSegments;
begin
  const Plot = TChartPlot.Create;
  Plot.Kind := TChartKind.Pie;
  Plot.Categories := ['Wind', 'Solar', 'Gas'];
  Plot.AddSeries('Share', [50, 30, 20]);
  UsePlot(Plot);

  const Description = string(TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[1].Text);

  Assert.AreEqual('Pie chart with 3 segments: Wind, Solar and Gas. Values from 20 to 50.', Description);
end;

procedure TChartSvgExportTests.ToSvg_MarkupCharactersInText_AreEscaped;
begin
  const Plot = TChartPlot.Create;
  Plot.Kind := TChartKind.Bar;
  Plot.Title := 'R&D <costs> "2024" & ''more''';
  Plot.Categories := ['A&B', '<C>', '"D"', 'E'];
  Plot.AddSeries('Spend', [1, 2, 3, 4]);
  UsePlot(Plot);

  const Svg = FExport.ToSvg;
  const Document = TSvgTestDocument.Parse(Svg);

  Assert.AreEqual('R&D <costs> "2024" & ''more''', string(TSvgTestDocument.ElementChildren(Document.DocumentElement)[0].Text));
  Assert.IsTrue(Svg.Contains('R&amp;D &lt;costs&gt;'), 'escaped title text');

  var TextContents: TArray<string> := [];
  for var Text in TSvgTestDocument.Descendants(Document.DocumentElement, 'text') do
  begin
    TextContents := TextContents + [string(Text.Text)];
  end;

  Assert.Contains<string>(TextContents, 'A&B');
  Assert.Contains<string>(TextContents, '<C>');
end;

procedure TChartSvgExportTests.ToSvg_ControlCharactersInText_AreLeftOut;
begin
  FPlot.Title := 'Life' + #1 + ' expectancy' + #$FFFF;

  const Title = TSvgTestDocument.ElementChildren(RenderDocument.DocumentElement)[0];

  Assert.AreEqual('Life expectancy', string(Title.Text));
end;

procedure TChartSvgExportTests.ToSvg_CommaDecimalLocale_WritesEveryNumberWithADot;
begin
  FPlot.Series[0].Values := [73.41, 75.72, 78.03, 81.44];
  const SavedSettings = FormatSettings;
  FormatSettings.DecimalSeparator := ',';
  FormatSettings.ThousandSeparator := '.';
  try
    const Svg = FExport.ToSvg(641, 451);
    const Root = TSvgTestDocument.Parse(Svg).DocumentElement;

    for var Element in TSvgTestDocument.AllElements(Root) do
    begin
      AssertNumbersUseDot(Element);
    end;
    Assert.IsTrue(TRegEx.IsMatch(Svg, '="\d+\.\d'), 'some numbers have decimals');
  finally
    FormatSettings := SavedSettings;
  end;
end;

procedure TChartSvgExportTests.ToSvg_BarChart_HasOneTitledDataPointPerBar;
begin
  const Plot = TChartPlot.Create;
  Plot.Kind := TChartKind.Bar;
  Plot.Categories := ['Netherlands', 'Belgium', 'Portugal', 'Spain'];
  Plot.AddSeries('Years', [81.4, 80.7, 81.3, 82.2]);
  UsePlot(Plot);

  const Points = DataPoints(RenderDocument);

  Assert.AreEqual(4, Length(Points));
  for var Point in Points do
  begin
    Assert.AreEqual('rect', string(Point.LocalName));
    Assert.IsFalse(TitleOf(Point).IsEmpty);
  end;
end;

procedure TChartSvgExportTests.ToSvg_LineChart_GroupsDataPointsPerSeries;
begin
  const Document = RenderDocument;

  const Groups = TSvgTestDocument.WithClass(Document.DocumentElement, 'chart4d-series');

  Assert.AreEqual(2, Length(Groups));
  Assert.AreEqual('0', TSvgTestDocument.Attribute(Groups[0], 'data-series'));
  Assert.AreEqual('Netherlands', TSvgTestDocument.Attribute(Groups[0], 'data-series-name'));
  Assert.AreEqual('1', TSvgTestDocument.Attribute(Groups[1], 'data-series'));
  Assert.AreEqual(4, Length(TSvgTestDocument.WithClass(Groups[1], 'chart4d-data-point')));
  Assert.AreEqual(8, Length(DataPoints(Document)));
end;

procedure TChartSvgExportTests.ToSvg_DataPointTitle_IsTheDefaultTooltipText;
begin
  const Points = DataPoints(RenderDocument);

  Assert.AreEqual('3', TSvgTestDocument.Attribute(Points[3], 'data-point'));
  Assert.AreEqual('Netherlands'#10'2020: 81.4', TitleOf(Points[3]));
end;

procedure TChartSvgExportTests.ToSvg_TooltipFormat_FillsEveryTitle;
begin
  FExport.TooltipFormat := '{Series} in {Category}: {Value} years';

  const Points = DataPoints(RenderDocument);

  Assert.AreEqual('Belgium in 1960: 69.7 years', TitleOf(Points[4]));
end;

procedure TChartSvgExportTests.ToSvg_OnTooltipText_ReplacesTheTitle;
begin
  FExport.OnTooltipText := ReplaceTooltipOfFirstPoint;

  const Points = DataPoints(RenderDocument);

  Assert.AreEqual('Replaced', TitleOf(Points[0]));
  Assert.AreEqual('Netherlands'#10'1980: 75.7', TitleOf(Points[1]));
end;

procedure TChartSvgExportTests.ToSvg_OnTooltipTextEmptiesText_LeavesThePointOut;
begin
  FExport.OnTooltipText := EmptyEveryTooltip;

  const Points = DataPoints(RenderDocument);

  Assert.AreEqual(0, Length(Points));
end;

procedure TChartSvgExportTests.ToSvg_ShowTooltipsOff_HasNoDataPointLayer;
begin
  FExport.ShowTooltips := False;

  const Document = RenderDocument;

  Assert.AreEqual(0, Length(TSvgTestDocument.WithClass(Document.DocumentElement, 'chart4d-data-points')));
  Assert.AreEqual(0, Length(DataPoints(Document)));
end;

procedure TChartSvgExportTests.ToSvg_PieAndDonut_HaveAPathPerWedge;
begin
  for var Kind in [TChartKind.Pie, TChartKind.Donut] do
  begin
    const Plot = TChartPlot.Create;
    Plot.Kind := Kind;
    Plot.Categories := ['Wind', 'Solar', 'Gas'];
    Plot.AddSeries('Share', [50, 30, 20]);
    UsePlot(Plot);

    const Points = DataPoints(RenderDocument);

    Assert.AreEqual(3, Length(Points));
    for var Point in Points do
    begin
      Assert.AreEqual('path', string(Point.LocalName));
    end;
    Assert.AreEqual('Wind: 50', TitleOf(Points[0]));
  end;
end;

function TChartSvgExportTests.PartOf(const Root: IXMLNode; const PartClass: string): IXMLNode;
begin
  const Parts = TSvgTestDocument.WithClass(Root, PartClass);
  Assert.AreEqual(1, Length(Parts), Format('one %s group', [PartClass]));
  Result := Parts[0];
end;

function TChartSvgExportTests.TextsOf(const Node: IXMLNode): TArray<string>;
begin
  Result := [];
  for var Text in TSvgTestDocument.Descendants(Node, 'text') do
  begin
    Result := Result + [string(Text.Text)];
  end;
end;

procedure TChartSvgExportTests.DecorateLifeExpectancy;
begin
  FPlot.ValueLabels := TValueLabelMode.FirstAndLast;
  FPlot.AddTextAnnotation(1990, 72, 'Converging', $FF222222);
end;

procedure TChartSvgExportTests.ToSvg_LineChart_GroupsEveryPartInDrawingOrder;
begin
  DecorateLifeExpectancy;

  const Root = RenderDocument.DocumentElement;

  const Chart = PartOf(Root, 'chart4d-chart');
  var Classes: TArray<string> := [];
  for var Part in TSvgTestDocument.ElementChildren(Chart) do
  begin
    Classes := Classes + [TSvgTestDocument.Attribute(Part, 'class')];
  end;
  Assert.AreEqual('chart4d-background chart4d-title chart4d-subtitle chart4d-legend chart4d-axis-y chart4d-axis-x ' +
                  'chart4d-grid chart4d-plot chart4d-value-labels chart4d-annotations chart4d-source',
                  string.Join(' ', Classes));
end;

procedure TChartSvgExportTests.ToSvg_LineChart_EveryPartHoldsItsOwnElements;
begin
  DecorateLifeExpectancy;

  const Root = RenderDocument.DocumentElement;

  Assert.AreEqual(1, Length(TSvgTestDocument.Descendants(PartOf(Root, 'chart4d-background'), 'rect')));
  Assert.AreEqual('Life expectancy', string.Join('', TextsOf(PartOf(Root, 'chart4d-title'))));
  Assert.AreEqual('Selected countries, 1960-2020', string.Join('', TextsOf(PartOf(Root, 'chart4d-subtitle'))));
  Assert.AreEqual('Netherlands|Belgium', string.Join('|', TextsOf(PartOf(Root, 'chart4d-legend'))));
  Assert.AreEqual(2, Length(TSvgTestDocument.Descendants(PartOf(Root, 'chart4d-legend'), 'rect')), 'swatches');
  Assert.Contains<string>(TextsOf(PartOf(Root, 'chart4d-axis-y')), '80');
  Assert.Contains<string>(TextsOf(PartOf(Root, 'chart4d-axis-x')), '2000');
  const Grid = PartOf(Root, 'chart4d-grid');
  Assert.IsTrue(Length(TSvgTestDocument.Descendants(Grid, 'line')) > 1, 'gridlines');
  Assert.AreEqual('#cbcbcb', TSvgTestDocument.Attribute(Grid, 'stroke'), 'one stroke for every gridline');
  const Plot = PartOf(Root, 'chart4d-plot');
  Assert.AreEqual(2, Length(TSvgTestDocument.Descendants(Plot, 'polyline')), 'a line per series');
  Assert.AreEqual(1, Length(TSvgTestDocument.WithClass(Plot, 'chart4d-data-points')));
  Assert.AreEqual(2, Length(TSvgTestDocument.WithClass(Plot, 'chart4d-series')));
  Assert.Contains<string>(TextsOf(PartOf(Root, 'chart4d-value-labels')), '81.4');
  Assert.AreEqual('Converging', string.Join('', TextsOf(PartOf(Root, 'chart4d-annotations'))));
  const Source = PartOf(Root, 'chart4d-source');
  Assert.AreEqual('Source: World Bank', string.Join('', TextsOf(Source)));
  Assert.AreEqual(1, Length(TSvgTestDocument.Descendants(Source, 'line')), 'the separator');
end;

procedure TChartSvgExportTests.ToSvg_AxisLabels_ShareTheirFontAndFillOnTheGroup;
begin
  const Root = RenderDocument.DocumentElement;

  const AxisY = PartOf(Root, 'chart4d-axis-y');

  Assert.AreEqual('18', TSvgTestDocument.Attribute(AxisY, 'font-size'));
  Assert.AreEqual('#222222', TSvgTestDocument.Attribute(AxisY, 'fill'));
  for var Text in TSvgTestDocument.Descendants(AxisY, 'text') do
  begin
    Assert.IsFalse(Text.HasAttribute('font-size') or Text.HasAttribute('fill'), 'the label inherits them');
  end;
end;

procedure TChartSvgExportTests.ToSvg_HorizontalBarChart_PutsTheValueLabelsAlongTheBottom;
begin
  UsePlot(TSvgTestPlots.NarrowHorizontalBar);

  const Root = RenderDocument.DocumentElement;

  Assert.Contains<string>(TextsOf(PartOf(Root, 'chart4d-axis-y')), 'North');
  Assert.Contains<string>(TextsOf(PartOf(Root, 'chart4d-axis-x')), '0');
end;

procedure TChartSvgExportTests.ToSvg_Donut_NestsSegmentLabelsAndCentreTextInThePlot;
begin
  const Plot = TChartPlot.Create;
  Plot.Kind := TChartKind.Donut;
  Plot.Categories := ['Wind', 'Solar', 'Gas'];
  Plot.AddSeries('Share', [50, 30, 20]);
  Plot.DonutCenterText := '100%';
  UsePlot(Plot);

  const PlotPart = PartOf(RenderDocument.DocumentElement, 'chart4d-plot');

  Assert.Contains<string>(TextsOf(PartOf(PlotPart, 'chart4d-segment-labels')), 'Wind (50%)');
  Assert.AreEqual('100%', string.Join('', TextsOf(PartOf(PlotPart, 'chart4d-donut-center'))));
end;

procedure TChartSvgExportTests.ToSvg_OnAfterRender_DrawsIntoTheSvg;
begin
  FExport.OnAfterRender := DrawAnnotation;

  const Document = RenderDocument;

  var Drawn := False;
  for var Text in TSvgTestDocument.Descendants(Document.DocumentElement, 'text') do
  begin
    Drawn := Drawn or (Text.Text = 'Drawn after render');
  end;
  Assert.IsTrue(Drawn, 'the handler''s text is in the SVG');
  Assert.AreSame(FExport, FAfterRenderSender);
end;

procedure TChartSvgExportTests.ToSvg_InjectedTextMeasurer_LaysTheChartOutWithIt;
begin
  FExport.OnAfterRender := RecordPlotBounds;
  FExport.IdPrefix := 'chart';
  FExport.ToSvg;
  const BuiltInBounds = FRenderedPlotBounds;

  const WideMeasurer = TWideTextMeasurer.Create;
  FExport.TextMeasurer := WideMeasurer;
  const Root = RenderDocument.DocumentElement;

  Assert.IsTrue(WideMeasurer.MeasureCount > 0, 'the injected measurer was asked');
  Assert.IsTrue(FRenderedPlotBounds.Top > BuiltInBounds.Top, 'taller text pushes the plot area down');
  Assert.IsTrue(FRenderedPlotBounds.Left > BuiltInBounds.Left, 'wider axis labels push the plot area right');
  const Title = TSvgTestDocument.Descendants(Root, 'text')[0];
  Assert.AreEqual('Life expectancy', string(Title.Text));
  Assert.AreEqual('46', TSvgTestDocument.Attribute(Title, 'y'), 'baseline at the injected ascent below the top margin');
end;

procedure TChartSvgExportTests.ToSvg_TranslucentColor_WritesRgbAndOpacity;
begin
  FPlot.AddHorizontalRangeOverlay(70, 75, $80FF0000);

  const Svg = FExport.ToSvg;

  Assert.IsTrue(Svg.Contains('fill="#ff0000" fill-opacity="0.502"'), 'red at half opacity');
end;

procedure TChartSvgExportTests.ToSvg_Logo_IsEmbeddedAsPngDataUri;
begin
  const LogoPath = TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..\assets\chart4d-mark-64.png'));
  Assert.IsTrue(TFile.Exists(LogoPath), LogoPath);
  FPlot.LogoFilePath := LogoPath;

  const Images = TSvgTestDocument.Descendants(RenderDocument.DocumentElement, 'image');

  Assert.AreEqual(1, Length(Images));
  Assert.StartsWith('data:image/png;base64,iVBORw0KGgo', TSvgTestDocument.Attribute(Images[0], 'xlink:href'));
end;

procedure TChartSvgExportTests.ToSvg_NoSeries_Raises;
begin
  FPlot.ClearSeries;

  Assert.WillRaise(
    procedure
    begin
      FExport.ToSvg;
    end,
    EChart4DException);
end;

procedure TChartSvgExportTests.ToSvg_ZeroWidth_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      FExport.ToSvg(0, 450);
    end,
    EChart4DException);
end;

procedure TChartSvgExportTests.Create_NilPlot_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TChartSvgExport.Create(nil).Free;
    end,
    EChart4DException);
end;

procedure TChartSvgExportTests.SaveToStream_WritesUtf8WithXmlDeclarationAndNoBom;
begin
  FPlot.Title := 'Gr'#$00F6#$00DF'e';

  const Stream = TBytesStream.Create;
  try
    FExport.SaveToStream(Stream);

    const Bytes = Copy(Stream.Bytes, 0, Stream.Size);
    const Text = TEncoding.UTF8.GetString(Bytes);
    Assert.AreEqual(Ord('<'), Integer(Bytes[0]), 'no byte order mark');
    Assert.StartsWith('<?xml version="1.0" encoding="UTF-8"?>', Text);
    Assert.IsTrue(Text.Contains('<title id="') and Text.Contains('>Gr'#$00F6#$00DF'e</title>'), 'the title survives UTF-8');
    TSvgTestDocument.Parse(Text);
  finally
    Stream.Free;
  end;
end;

procedure TChartSvgExportTests.Parse_MalformedMarkup_Raises;
begin
  Assert.WillRaiseAny(
    procedure
    begin
      TSvgTestDocument.Parse('<svg xmlns="http://www.w3.org/2000/svg"><g></svg>');
    end);
end;

end.
