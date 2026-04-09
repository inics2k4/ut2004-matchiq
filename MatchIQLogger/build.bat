@echo off
REM MatchIQLogger build script
REM Run from your UT2004\System\ directory or adjust UCC path below.
REM
REM Usage: Place the MatchIQLogger\ folder inside your UT2004 directory, then run:
REM   ucc make ini=..\MatchIQLogger\make.ini

set UCC=..\System\UCC.exe
%UCC% make ini=make.ini
