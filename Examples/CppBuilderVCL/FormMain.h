//---------------------------------------------------------------------------
#ifndef FormMainH
#define FormMainH
//---------------------------------------------------------------------------
#include <System.Classes.hpp>
#include <Vcl.Controls.hpp>
#include <Vcl.StdCtrls.hpp>
#include <Vcl.ExtCtrls.hpp>
#include <Vcl.Forms.hpp>
#include <Chart4D.VCL.hpp>
//---------------------------------------------------------------------------
class TFormMain : public TForm
{
__published:
	TPanel *PanelToolbar;
	TButton *ButtonOrientation;
	TLabel *LabelHover;
	TChart4D *Chart;
	void __fastcall FormCreate(TObject *Sender);
	void __fastcall ButtonOrientationClick(TObject *Sender);
	void __fastcall ChartDataPointHover(TObject *Sender, const TChartHitInfo &Info);
public:
	__fastcall TFormMain(TComponent* Owner);
};
//---------------------------------------------------------------------------
extern PACKAGE TFormMain *FormMain;
//---------------------------------------------------------------------------
#endif
