//---------------------------------------------------------------------------
#ifndef FormMainH
#define FormMainH
//---------------------------------------------------------------------------
#include <System.Classes.hpp>
#include <FMX.Controls.hpp>
#include <FMX.Controls.Presentation.hpp>
#include <FMX.Forms.hpp>
#include <FMX.Layouts.hpp>
#include <FMX.StdCtrls.hpp>
#include <FMX.Types.hpp>
#include <Chart4D.FMX.hpp>
//---------------------------------------------------------------------------
class TFormMain : public TForm
{
__published:
	TLayout *LayoutToolbar;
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
