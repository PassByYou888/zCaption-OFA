program _1827_OFA_WordBoard;
{ _1827_OFA_WordBoard - zCaption-OFA WordBoard (Lazarus + FPC + LCL).
  UI is defined in the paired .lfm design file; this program only boots it.
  Command line: --auto  --endpoint=ipc:caption  --shot=<png path> }
{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils, Interfaces, Forms, CapOFAWordBoard;
{$R *.res}

var
  OFAWordBoardForm: TOFAWordBoard;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Initialize;
  Application.Title := 'OFA Lantern · 描述词板 / WordBoard';
  Application.CreateForm(TOFAWordBoard, OFAWordBoardForm);
  Application.Run;
  ExitCode := GDemoExitCode;
end.
