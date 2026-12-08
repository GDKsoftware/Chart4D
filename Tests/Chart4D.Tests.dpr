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
program Chart4D.Tests;

/// <summary>
/// DUnitX console runner for the Chart4D core test suite.
/// </summary>

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.Loggers.Console,
  DUnitX.Loggers.Xml.NUnit,
  DUnitX.TestFramework,
  Chart4D.Tests.RecordingCanvas in 'Chart4D.Tests.RecordingCanvas.pas',
  Chart4D.Tests.Asserts in 'Chart4D.Tests.Asserts.pas',
  Chart4D.Axis.Tests in 'Chart4D.Axis.Tests.pas',
  Chart4D.AxisRange.Tests in 'Chart4D.AxisRange.Tests.pas',
  Chart4D.Mapper.Tests in 'Chart4D.Mapper.Tests.pas',
  Chart4D.Plot.Tests in 'Chart4D.Plot.Tests.pas',
  Chart4D.Histogram.Tests in 'Chart4D.Histogram.Tests.pas',
  Chart4D.Renderer.Tests in 'Chart4D.Renderer.Tests.pas',
  Chart4D.Invariants.Tests in 'Chart4D.Invariants.Tests.pas',
  Chart4D.Hover.Tests in 'Chart4D.Hover.Tests.pas',
  Chart4D.View.Tests in 'Chart4D.View.Tests.pas',
  Chart4D.Preview.Tests in 'Chart4D.Preview.Tests.pas',
  Chart4D.Style.Tests in 'Chart4D.Style.Tests.pas',
  Chart4D.Tooltip.Tests in 'Chart4D.Tooltip.Tests.pas',
  Chart4D.ValueLabels.Tests in 'Chart4D.ValueLabels.Tests.pas',
  Chart4D.ValueLabelOverlap.Tests in 'Chart4D.ValueLabelOverlap.Tests.pas',
  Chart4D.Borders.Tests in 'Chart4D.Borders.Tests.pas',
  Chart4D.HoverBorders.Tests in 'Chart4D.HoverBorders.Tests.pas',
  Chart4D.ValueLabelPlacement.Tests in 'Chart4D.ValueLabelPlacement.Tests.pas',
  Chart4D.CategoryLabels.Tests in 'Chart4D.CategoryLabels.Tests.pas',
  Chart4D.ValueAxisLabels.Tests in 'Chart4D.ValueAxisLabels.Tests.pas',
  Chart4D.SegmentLabels.Tests in 'Chart4D.SegmentLabels.Tests.pas',
  Chart4D.LegendLabels.Tests in 'Chart4D.LegendLabels.Tests.pas',
  Chart4D.Catalog.Tests in 'Chart4D.Catalog.Tests.pas',
  Chart4D.Tests.SvgSupport in 'Chart4D.Tests.SvgSupport.pas',
  Chart4D.Svg.Tests in 'Chart4D.Svg.Tests.pas',
  Chart4D.Svg.Canvas.Tests in 'Chart4D.Svg.Canvas.Tests.pas',
  Chart4D.Svg.Gdi.Tests in 'Chart4D.Svg.Gdi.Tests.pas',
  Chart4DDemo.Catalog in '..\Examples\Common\Chart4DDemo.Catalog.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
  Logger: ITestLogger;
  NUnitLogger: ITestLogger;

begin
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.UseRTTI := True;

    Logger := TDUnitXConsoleLogger.Create(True);
    Runner.AddLogger(Logger);

    NUnitLogger := TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile);
    Runner.AddLogger(NUnitLogger);

    Results := Runner.Execute;
    if not Results.AllPassed then
      System.ExitCode := EXIT_ERRORS;

    {$IFNDEF CI}
    System.Write('Done.. press <Enter> key to quit.');
    System.Readln;
    {$ENDIF}
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := EXIT_ERRORS;
    end;
  end;
end.
