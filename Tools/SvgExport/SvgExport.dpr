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
program SvgExport;

/// <summary>
/// Writes every example of the demo catalogue as an SVG file, through
/// <c>TChartSvgExport</c> only: no VCL, no FMX, no window, the way a web server renders
/// charts. Covers every chart kind. The first parameter is the output folder; without
/// one the files go to an <c>out</c> folder next to this program's source.
/// </summary>

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  Chart4D.Types in '..\..\Source\Chart4D.Types.pas',
  Chart4D.Consts in '..\..\Source\Chart4D.Consts.pas',
  Chart4D.Canvas.Interfaces in '..\..\Source\Chart4D.Canvas.Interfaces.pas',
  Chart4D.Plot in '..\..\Source\Chart4D.Plot.pas',
  Chart4D.View in '..\..\Source\Chart4D.View.pas',
  Chart4D.Svg in '..\..\Source\Chart4D.Svg.pas',
  Chart4DDemo.Catalog in '..\..\Examples\Common\Chart4DDemo.Catalog.pas';

type
  /// <summary>Exports the catalogue, one SVG file per example.</summary>
  TCatalogSvgExporter = class
  private
    FOutputFolder: string;
    FSample: TDemoSample;

    procedure ExportSample(const Sample: TDemoSample; const Number: Integer);
    procedure DecorateSample(Sender: TObject; const Canvas: IChartCanvas; const Layout: TChartRenderLayout);
    function FileNameOf(const Sample: TDemoSample; const Number: Integer): string;

  public
    constructor Create(const OutputFolder: string);

    procedure ExportAll;
  end;

constructor TCatalogSvgExporter.Create(const OutputFolder: string);
begin
  inherited Create;
  FOutputFolder := OutputFolder;
end;

procedure TCatalogSvgExporter.ExportAll;
begin
  TDirectory.CreateDirectory(FOutputFolder);

  const Samples = TDemoCatalog.Samples;
  for var Index := 0 to High(Samples) do
  begin
    ExportSample(Samples[Index], Index + 1);
  end;

  Writeln(Format('Wrote %d SVG files to %s', [Length(Samples), FOutputFolder]));
end;

procedure TCatalogSvgExporter.ExportSample(const Sample: TDemoSample; const Number: Integer);
begin
  FSample := Sample;

  const Plot = TChartPlot.Create;
  try
    Sample.Build(Plot);

    const SvgExport = TChartSvgExport.Create(Plot);
    try
      SvgExport.TooltipFormat := Sample.TooltipFormat;
      if Assigned(Sample.Decorate) then
        SvgExport.OnAfterRender := DecorateSample;

      const FilePath = TPath.Combine(FOutputFolder, FileNameOf(Sample, Number));
      SvgExport.SaveToFile(FilePath);
      Writeln(FilePath);
    finally
      SvgExport.Free;
    end;
  finally
    Plot.Free;
  end;
end;

procedure TCatalogSvgExporter.DecorateSample(Sender: TObject; const Canvas: IChartCanvas;
                                             const Layout: TChartRenderLayout);
begin
  FSample.Decorate(Canvas, Layout);
end;

function TCatalogSvgExporter.FileNameOf(const Sample: TDemoSample; const Number: Integer): string;
begin
  var Slug := '';
  for var Character in Sample.Name.ToLower do
  begin
    const IsPlain = CharInSet(Character, ['a'..'z', '0'..'9']);
    const PreviousIsDash = Slug.EndsWith('-');
    if IsPlain then
      Slug := Slug + Character
    else if not PreviousIsDash then
      Slug := Slug + '-';
  end;

  Result := Format('%.2d-%s.svg', [Number, Slug.Trim(['-'])]);
end;

begin
  try
    var OutputFolder := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\out'));
    if ParamCount > 0 then
      OutputFolder := TPath.GetFullPath(ParamStr(1));

    const Exporter = TCatalogSvgExporter.Create(OutputFolder);
    try
      Exporter.ExportAll;
    finally
      Exporter.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
