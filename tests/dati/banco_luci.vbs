' SPDX-License-Identifier: GPL-3.0-or-later
' Banco del collegamento luci: scatola nera, stesse domande al vecchio e al nuovo. Una, due, tre luci sullo stesso numero.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CLuce
	Public Name, TimerInterval, State
End Class
Sub Nota(s) : Debug.Print s : End Sub
Dim L1, L2, L3, L4, L5, L6, L7
Function Luce(nome, n) : Set Luce = New CLuce : Luce.Name = nome : Luce.TimerInterval = n : Luce.State = 0 : End Function
Sub Mostra(n)
	Dim s, x : s = "posto " & n & ": "
	If IsArray(Lights(n)) Then
		s = s & "gruppo di " & (UBound(Lights(n)) + 1)
		For Each x In Lights(n) : s = s & " " & x.Name : Next
	ElseIf IsObject(Lights(n)) Then
		s = s & "sola " & Lights(n).Name
	Else
		s = s & "vuoto " & IsEmpty(Lights(n))
	End If
	Nota s
End Sub
Sub Passo(ms) : End Sub
Sub Table1_Init()
	Set L1 = Luce("L1", 5) : Set L2 = Luce("L2", 12) : Set L3 = Luce("L3", 5) : Set L4 = Luce("L4", 40) : Set L5 = Luce("L5", 12) : Set L6 = Luce("L6", 12) : Set L7 = Luce("L7", 12)
	Nota "numeri " & LBound(Lights) & " - " & UBound(Lights)
	vpmMapLights Array(L1, L2, L3, L4, L5, L6, L7)
	Mostra 5 : Mostra 12 : Mostra 40 : Mostra 6
	Lights(40).State = 1 : Nota "L4 " & L4.State
	Lights(12)(2).State = 2 : Nota "L6 " & L6.State & " L5 " & L5.State
End Sub
