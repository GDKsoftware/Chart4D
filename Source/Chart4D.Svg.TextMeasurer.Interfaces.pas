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
unit Chart4D.Svg.TextMeasurer.Interfaces;

/// <summary>
/// The text measuring the SVG canvas lays text out with. An SVG export has no font engine
/// of its own, so a host can plug in the metrics of the font its pages use.
/// </summary>

interface

uses
  System.Types,
  Chart4D.Canvas.Interfaces;

type
  /// <summary>
  /// Measures text for <c>TSvgChartCanvas</c>, in the convention of the GDI+ canvas: the
  /// box of <c>Measure</c> starts at the top of the line and is as high as one line, and
  /// <c>Ascent</c> says where the baseline lies inside it. <c>TSvgTableTextMeasurer</c> is
  /// the built-in one; a host can implement this on a real font engine as well.
  /// </summary>
  ISvgTextMeasurer = interface
    ['{8E0A3B6F-2C4D-4C1E-9F7A-5B2D61E4C0A9}']

    /// <summary>Returns the size <c>Text</c> takes in <c>TextStyle</c>, in pixels.</summary>
    function Measure(const Text: string; const TextStyle: TChartTextStyle): TSizeF;
    /// <summary>
    /// Returns the distance from the top of a line of text in <c>TextStyle</c> to its
    /// baseline, in pixels.
    /// </summary>
    function Ascent(const TextStyle: TChartTextStyle): Single;
    /// <summary>
    /// Returns the height of the ink of <c>Text</c> in <c>TextStyle</c>, from the top of its
    /// highest glyph to the bottom of its lowest, in pixels, as
    /// <c>IChartTextInkMeasurer.MeasureTextInkHeight</c> does. Return 0 when the ink is
    /// unknown: the renderer then spaces labels by their line height.
    /// </summary>
    function MeasureInkHeight(const Text: string; const TextStyle: TChartTextStyle): Single;
  end;

implementation

end.
