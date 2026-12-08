//---------------------------------------------------------------------------
#include <vcl.h>
#pragma hdrstop

#include "FormMain.h"
//---------------------------------------------------------------------------
#pragma package(smart_init)
// The linker takes a last name part of three letters, such as VCL, for a file
// extension, so the object file of the unit is named in full.
#pragma link "Chart4D.VCL.o"
#pragma resource "*.dfm"
TFormMain *FormMain;
//---------------------------------------------------------------------------
__fastcall TFormMain::TFormMain(TComponent* Owner)
	: TForm(Owner)
{
}
//---------------------------------------------------------------------------
void __fastcall TFormMain::FormCreate(TObject *Sender)
{
	Chart->Plot->Categories = DynamicArray<UnicodeString>{
		L"Sweden", L"Spain", L"Belgium", L"Netherlands"};
	Chart->Plot->AddSeries(L"2020", DynamicArray<double>{94.5, 93.2, 91.5, 91.3});
}
//---------------------------------------------------------------------------
void __fastcall TFormMain::ButtonOrientationClick(TObject *Sender)
{
	if (Chart->Orientation == TChartOrientation::Horizontal)
		Chart->Orientation = TChartOrientation::Vertical;
	else
		Chart->Orientation = TChartOrientation::Horizontal;
}
//---------------------------------------------------------------------------
void __fastcall TFormMain::ChartDataPointHover(TObject *Sender, const TChartHitInfo &Info)
{
	if (Info.HasHit)
		LabelHover->Caption = Format(L"%s: %.1f%%", ARRAYOFCONST((Info.CategoryLabel, Info.Value)));
	else
		LabelHover->Caption = L"";
}
//---------------------------------------------------------------------------
