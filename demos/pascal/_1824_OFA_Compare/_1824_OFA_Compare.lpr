program _1824_OFA_Compare;
{ _1824_OFA_Compare - zCaption-OFA Compare (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFACompare;
{$R *.res}

var
  OFACompareForm: TOFACompare;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 同图多模型对比 / Compare';
  Application.CreateForm(TOFACompare, OFACompareForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
