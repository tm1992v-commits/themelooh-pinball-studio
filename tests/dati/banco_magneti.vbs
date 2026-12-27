' SPDX-License-Identifier: GPL-3.0-or-later
' Banco dei magneti, prova 2: nel tempo. Palline aggiunte e tolte, acceso e spento, conteggi, eventi, due magneti.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Dim ora, ma, mb, p1, p2, p3, visti : ora = 0
Set visti = CreateObject("Scripting.Dictionary")
Function Palla(x, y, vx, vy, i)
	Dim p : Set p = New CPalla
	p.ID = i : p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Function N(v) : N = FormatNumber(v, 6, -1, 0, 0) : End Function
Sub Guarda(nome, p)
	Dim t : t = N(p.X) & " " & N(p.Y) & " " & N(p.VelX) & " " & N(p.VelY)
	If visti(nome) <> t Then visti(nome) = t : Debug.Print ora & " " & nome & " " & t
End Sub
Sub Nota(t) : Debug.Print ora & " " & t : End Sub
Sub Table1_Init()
	SensA.X = 200 : SensA.Y = 300 : SensA.Radius = 70 : SensB.X = 500 : SensB.Y = 600 : SensB.Radius = 40
	Set ma = New cvpmMagnet : ma.InitMagnet SensA, 10 : ma.CreateEvents "ma"
	Set mb = New cvpmMagnet : mb.InitMagnet SensB, 20 : mb.CreateEvents "mb"
	Nota "presa " & CBool(ma.GrabCenter) & " " & CBool(mb.GrabCenter) & " acceso " & CBool(ma.MagnetOn) & " " & CBool(mb.MagnetOn)
	Set p1 = Palla(250, 300, 0, 0, 1) : Set p2 = Palla(180, 340, 3, -2, 2) : Set p3 = Palla(525, 600, -1, 0, 3)
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 20 : ma.AddBall p1 : Nota "dentro p1, spento"
		Case 60 : ma.MagnetOn = True : Nota "acceso"
		Case 120 : ma.AddBall p2 : Nota "dentro p2"
		Case 180 : ma.AddBall p1 : Nota "p1 aggiunta due volte"
		Case 220 : ma.RemoveBall p1 : Nota "p1 tolta una volta"
		Case 260 : ma.RemoveBall p1 : Nota "p1 tolta due volte"
		Case 300 : ma.MagnetOn = 0 : Nota "spento"
		Case 340 : ma.MagnetOn = 1 : ma.Strength = 25 : Nota "acceso, forza 25, presa " & CBool(ma.GrabCenter)
		Case 400 : ma.RemoveBall p2 : Nota "p2 tolta"
		Case 440 : ma.RemoveBall p2 : Nota "p2 tolta di nuovo"
		Case 500 : mb.MagnetOn = True : mb.AddBall p3 : Nota "mb con p3"
		Case 560 : p3.X = 515 : p3.VelX = 6 : p3.VelY = 1 : Nota "p3 spostata a 15"
		Case 620 : p3.X = 530 : p3.VelX = 6 : Nota "p3 spostata a 30"
		Case 680 : p3.X = -5 : Nota "p3 fuori dal tavolo"
		Case 720 : p3.X = 520 : p3.VelX = 2 : Nota "p3 rientrata"
		Case 780 : mb.GrabCenter = False : p3.X = 512 : p3.VelX = 1 : mb.AddBall p3 : Nota "senza presa"
		Case 840 : mb.X = 480 : Nota "centro spostato"
		Case 900 : mb.MagnetOn = False : mb.AttractBall p3 : Nota "attrazione diretta da spento"
	End Select
	If ms Mod 1 = 0 And ms < 1000 Then Guarda "p1", p1 : Guarda "p2", p2 : Guarda "p3", p3
End Sub
