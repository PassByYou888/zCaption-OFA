program _1828_OFA_FastSnap;
{ _1828_OFA_FastSnap - zCaption-OFA FastSnap (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFAFastSnap;
{$R *.res}

var
  OFAFastSnapForm: TOFAFastSnap;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 快拍连击 / FastSnap';
  Application.CreateForm(TOFAFastSnap, OFAFastSnapForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
