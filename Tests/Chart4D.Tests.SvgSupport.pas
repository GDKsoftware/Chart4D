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
unit Chart4D.Tests.SvgSupport;

/// <summary>
/// Shared by the SVG fixtures: parses SVG output with a real XML parser, so a test fails
/// on anything that is not well-formed, finds elements in it, and builds a sample plot of
/// any chart kind.
/// </summary>

interface

uses
  Xml.XMLIntf,
  Chart4D.Types,
  Chart4D.Plot;

type
  /// <summary>Parsing and querying of SVG markup in tests.</summary>
  TSvgTestDocument = class
  public
    /// <summary>
    /// Parses <c>Svg</c> with the OmniXML parser, which needs no COM and rejects markup
    /// that is not well-formed by raising.
    /// </summary>
    class function Parse(const Svg: string): IXMLDocument; static;
    /// <summary>Returns every element below <c>Node</c>, at any depth, with the local name <c>LocalName</c>.</summary>
    class function Descendants(const Node: IXMLNode; const LocalName: string): TArray<IXMLNode>; static;
    /// <summary>Returns every element below <c>Node</c>, at any depth.</summary>
    class function AllElements(const Node: IXMLNode): TArray<IXMLNode>; static;
    /// <summary>Returns the element children of <c>Node</c>, without text and comments.</summary>
    class function ElementChildren(const Node: IXMLNode): TArray<IXMLNode>; static;
    /// <summary>Returns the elements below <c>Node</c> whose <c>class</c> attribute is <c>ClassName</c>.</summary>
    class function WithClass(const Node: IXMLNode; const ClassName: string): TArray<IXMLNode>; static;
    /// <summary>Returns an attribute value, or an empty string when the element does not have it.</summary>
    class function Attribute(const Node: IXMLNode; const Name: string): string; static;
  end;

  /// <summary>Sample plots for the SVG fixtures.</summary>
  TSvgTestPlots = class
  public
    /// <summary>
    /// Returns a new plot of <c>Kind</c> with the sample data of the design-time preview,
    /// a title and a source credit. The caller frees it.
    /// </summary>
    class function SampleOfKind(const Kind: TChartKind): TChartPlot; static;
    /// <summary>
    /// Returns a new line chart of two named series over four years, with a title,
    /// subtitle and source. The caller frees it.
    /// </summary>
    class function LifeExpectancy: TChartPlot; static;
    /// <summary>
    /// Returns a new line chart of eight values from 12 to 85, meant for a chart only 130
    /// pixels high, where the value axis has room for fewer breaks than usual. The caller
    /// frees it.
    /// </summary>
    class function LowLine: TChartPlot; static;
    /// <summary>
    /// Returns a new horizontal bar chart of four values in the millions with a thousand
    /// separator, meant for a chart only 260 pixels wide, where the wide value labels leave
    /// room for fewer breaks than usual. The caller frees it.
    /// </summary>
    class function NarrowHorizontalBar: TChartPlot; static;
  end;

implementation

uses
  System.SysUtils,
  Xml.XMLDoc,
  Xml.xmldom,
  Xml.omnixmldom,
  Chart4D.Preview;

class function TSvgTestDocument.Parse(const Svg: string): IXMLDocument;
begin
  const Document = TXMLDocument.Create(nil);
  Document.DOMVendor := GetDOMVendor(sOmniXmlVendor);
  Result := Document;
  Result.LoadFromXML(Svg);
  Result.Active := True;
end;

class function TSvgTestDocument.Descendants(const Node: IXMLNode; const LocalName: string): TArray<IXMLNode>;
begin
  Result := [];
  for var Element in AllElements(Node) do
  begin
    if Element.LocalName = LocalName then
      Result := Result + [Element];
  end;
end;

class function TSvgTestDocument.AllElements(const Node: IXMLNode): TArray<IXMLNode>;
begin
  Result := [];
  for var Child in ElementChildren(Node) do
  begin
    Result := Result + [Child] + AllElements(Child);
  end;
end;

class function TSvgTestDocument.ElementChildren(const Node: IXMLNode): TArray<IXMLNode>;
begin
  Result := [];
  for var Index := 0 to Node.ChildNodes.Count - 1 do
  begin
    const Child = Node.ChildNodes[Index];
    if Child.NodeType = ntElement then
      Result := Result + [Child];
  end;
end;

class function TSvgTestDocument.WithClass(const Node: IXMLNode; const ClassName: string): TArray<IXMLNode>;
begin
  Result := [];
  for var Element in AllElements(Node) do
  begin
    if Attribute(Element, 'class') = ClassName then
      Result := Result + [Element];
  end;
end;

class function TSvgTestDocument.Attribute(const Node: IXMLNode; const Name: string): string;
begin
  if not Node.HasAttribute(Name) then
    Exit('');

  Result := Node.Attributes[Name];
end;

class function TSvgTestPlots.SampleOfKind(const Kind: TChartKind): TChartPlot;
begin
  const Settings = TChartPlot.Create;
  try
    Settings.Kind := Kind;
    Settings.Title := 'Sample chart';
    Settings.Source := 'Source: Chart4D tests';

    Result := TChartPlot.Create;
    TChartPreview.FillFrom(Settings, Result);
  finally
    Settings.Free;
  end;
end;

class function TSvgTestPlots.LifeExpectancy: TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Title := 'Life expectancy';
  Result.Subtitle := 'Selected countries, 1960-2020';
  Result.Source := 'Source: World Bank';
  Result.AddLineSeries('Netherlands', [1960, 1980, 2000, 2020], [73.4, 75.7, 78.0, 81.4]);
  Result.AddLineSeries('Belgium', [1960, 1980, 2000, 2020], [69.7, 73.2, 77.7, 80.7]);
end;

class function TSvgTestPlots.LowLine: TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Kind := TChartKind.Line;
  Result.Categories := ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
  Result.AddSeries('Visitors', [12, 34, 51, 47, 63, 70, 85, 66]);
end;

class function TSvgTestPlots.NarrowHorizontalBar: TChartPlot;
begin
  Result := TChartPlot.Create;
  Result.Kind := TChartKind.Bar;
  Result.Orientation := TChartOrientation.Horizontal;
  Result.Categories := ['North', 'South', 'East', 'West'];
  Result.AddSeries('Revenue', [1250000, 2340000, 1780000, 3120000]);

  var AxisOptions := Result.YAxis;
  AxisOptions.UseThousandSeparator := True;
  Result.YAxis := AxisOptions;
end;

end.
