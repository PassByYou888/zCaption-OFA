program _1821_OFA_Studio;
{ _1821_OFA_Studio - zCaption-OFA Studio (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFAStudio;
{$R *.res}

var
  OFAStudioForm: TOFAStudio;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 单图描述工作台 / Studio';
  Application.CreateForm(TOFAStudio, OFAStudioForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
