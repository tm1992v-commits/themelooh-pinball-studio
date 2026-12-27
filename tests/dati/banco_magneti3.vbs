' SPDX-License-Identifier: GPL-3.0-or-later
' Banco dei magneti, prova 5: un magnete su piu' sensori, e intervallo del sensore pronto dopo InitMagnet.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Dim ma, mb
Sub Prova(cosa)
	On Error Resume Next
	Execute cosa : Debug.Print cosa & " | errore " & Err.Number : Err.Clear
End Sub
Sub Table1_Init()
	SensA.X = 200 : SensA.Y = 300 : SensA.Radius = 70 : SensB.X = 500 : SensB.Y = 600 : SensB.Radius = 40
	Set ma = New cvpmMagnet : Prova "ma.InitMagnet SensB, 20" : Prova "ma.CreateEvents ""ma""" : Debug.Print "intervallo " & SensB.TimerInterval
	Set mb = New cvpmMagnet : Prova "mb.InitMagnet Array(SensA, SensB), 14" : Prova "mb.CreateEvents ""mb"""
	Debug.Print mb.X & " " & mb.Y & " " & mb.Size & " " & CBool(mb.GrabCenter) & " " & mb.Strength & " intervallo " & SensA.TimerInterval
End Sub
Sub Passo(ms) : End Sub
