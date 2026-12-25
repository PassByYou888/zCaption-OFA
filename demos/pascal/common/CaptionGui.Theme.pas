unit CaptionGui.Theme;
{ Shared visual identity for the zCaption-zCaption-OFA demo suite: Lantern Vermilion palette.
  The header backdrop is a standard LCL TPaintBox declared in each .lfm; this
  unit only supplies its OnPaint drawing so every repository carries a distinct
  gradient and accent composition.  Decorative shapes stay low-contrast and
  hug the right edge so the title, purpose text and repository badge remain
  easy to read. }

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses
  Classes, SysUtils, Types, Graphics, ExtCtrls, CaptionDemo.Kit;

const
  CC_BG = 15398394;
  CC_CARD = 16055551;
  CC_INK = 1843770;
  CC_MUTED = 6056582;
  CC_BORDER = 12113640;
  CC_HEAD1 = 1710704;
  CC_HEAD2 = 2634922;
  CC_ACCENT = 7388392;
  CC_HEAD_TEXT = 15136511;
  CC_HEAD_BODY = 12903162;
  CC_HEAD_SOFT = 9885434;

function ThemeName: string;
procedure PaintCapHeader(APaint: TPaintBox; AStyle: Integer);

implementation

function ThemeName: string;
begin
  Result := 'Lantern Vermilion';
end;

procedure PaintCapHeader(APaint: TPaintBox; AStyle: Integer);
var
  W, H: Integer;
  C: TCanvas;
  Soft, Softer, Tint: TColor;
begin
  if APaint = nil then Exit;
  W := APaint.Width;
  H := APaint.Height;
  if (W <= 0) or (H <= 0) then Exit;
  C := APaint.Canvas;
  FillGradientH(C, Rect(0, 0, W, H), CC_HEAD1, CC_HEAD2);
  Soft := BlendColor(CC_HEAD2, CC_ACCENT, 0.16);
  Softer := BlendColor(CC_HEAD1, CC_ACCENT, 0.08);
  Tint := BlendColor(CC_HEAD2, CC_ACCENT, 0.28);
  case Abs(AStyle) mod 4 of
    0:
      begin
        { stacked caption cards hugging the right edge }
        FillRoundRect(C, Rect(W - 300, -120, W + 110, 270), 60, Soft, Soft, 0);
        FillRoundRect(C, Rect(W - 450, 74, W - 210, 226), 30, Softer, Softer, 0);
        FillRoundRect(C, Rect(W - 78, 112, W - 22, 168), 26, Tint, Tint, 0);
      end;
    1:
      begin
        { concentric lens rings - compare / gallery boards }
        FillRoundRect(C, Rect(W - 250, -120, W + 110, 240), 180, Softer, Softer, 0);
        FillRoundRect(C, Rect(W - 205, -60, W + 60, 205), 135, Soft, Soft, 0);
        FillRoundRect(C, Rect(W - 140, 20, W - 20, 140), 60, Tint, Tint, 0);
      end;
    2:
      begin
        { soft quote columns - word boards / albums }
        FillRoundRect(C, Rect(W - 330, -90, W - 244, H + 90), 44, Softer, Softer, 0);
        FillRoundRect(C, Rect(W - 222, -110, W - 130, H + 80), 46, Soft, Soft, 0);
        FillRoundRect(C, Rect(W - 104, -80, W + 16, H + 70), 54, Softer, Softer, 0);
        FillRoundRect(C, Rect(W - 380, 30, W - 330, 40), 5, Tint, Tint, 0);
      end;
    3:
      begin
        { diagonal accent stripes }
        FillRoundRect(C, Rect(W - 320, 44, W + 60, 54), 5, Tint, Tint, 0);
        FillRoundRect(C, Rect(W - 380, 78, W + 40, 86), 4, Softer, Softer, 0);
        FillRoundRect(C, Rect(W - 280, 104, W + 60, 112), 4, Tint, Tint, 0);
        FillRoundRect(C, Rect(W - 260, -60, W - 120, 60), 30, Soft, Soft, 0);
      end;
  end;
  { crisp brand edge: 8px accent rail + 3px base line }
  C.Brush.Color := CC_ACCENT;
  C.FillRect(Rect(0, 0, 8, H));
  C.FillRect(Rect(0, H - 3, W, H));
  C.Brush.Style := bsClear;
end;

end.
