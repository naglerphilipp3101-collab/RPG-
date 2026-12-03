@echo off
rem Importiert die Weltdaten (welt_daten) neu in Terrain3D: Boeden nach Biom-Regeln, Kiesbett unter Fluessen, Wege und Kopfstein.
set GODOT="C:\Users\Philipp\Desktop\Godot\Godot_v4.7.2-stable_win64.exe"
rem Neue Bodenscans (Weg, Kopfstein) einmalig umwandeln, wenn die Poly-Haven-Scans da sind
if not exist "%~dp0assets\welt\texturen_scan\kopfstein_albedo_hoehe.png" if exist "%~dp0assets\scans\cobblestone_floor_08" (
	echo Bodenscans werden umgewandelt ...
	%GODOT% --headless --path "%~dp0." -s res://tests/scans_umwandeln.gd
)
echo Weltimport laeuft, das dauert ein paar Minuten ...
%GODOT% --headless --path "%~dp0." -s res://tests/welt_importieren.gd
echo.
echo Fertig. Dieses Fenster kann geschlossen werden.
pause
