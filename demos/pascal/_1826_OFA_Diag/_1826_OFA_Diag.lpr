program _1826_OFA_Diag;
{ _1826_OFA_Diag - zCaption-OFA Diag (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFADiag;
{$R *.res}

var
  OFADiagForm: TOFADiag;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 服务体检 / Diag';
  Application.CreateForm(TOFADiag, OFADiagForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
