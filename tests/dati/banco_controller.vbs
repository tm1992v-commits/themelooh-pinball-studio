' SPDX-License-Identifier: GPL-3.0-or-later
' Banco di controller.vbs, scatola nera: valori e risposte prima e dopo LoadEM, senza fondale di prova.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
ExecuteGlobal GetTextFile("controller.vbs")
Const cGameName = "prova_tps"
Sub Nota(s) : Debug.Print s : End Sub
Sub Passo(ms) : End Sub
Sub Stato(t)
	Dim i, s
	Nota t & " B2SOn " & CStr(CBool(B2SOn)) & " oggetto " & IsObject(Controller) & " B2SOff " & CStr(B2SOff)
	For i = 0 To 9 : s = s & " [" & SoundFX("suono" & i, i) & "]" : Next
	Nota t & " SoundFX" & s
	s = "" : For i = 1 To 9 : s = s & " " & CStr(DOFeffects(i)) : Next
	Nota t & " effetti" & s & " fine " & UBound(DOFeffects)
End Sub
Sub Table1_Init()
	Nota "categorie " & DOFContactors & DOFKnocker & DOFChimes & DOFBell & DOFGear & DOFShaker & DOFFlippers & DOFTargets & DOFDropTargets
	Nota "stati " & DOFOff & DOFOn & DOFPulse
	Stato "prima"
	DOF 101, DOFOn : DOF 102, DOFPulse
	LoadEM
	Stato "dopo"
	Nota "SoundFXDOF [" & SoundFXDOF("a", 101, DOFOn, DOFContactors) & "] [" & SoundFXDOF("b", 122, DOFPulse, DOFKnocker) & "]"
	DOF 101, DOFOff
	If B2SOn Then Controller.B2SSetData 50, 1
	If B2SOn Then Controller.Stop
	Nota "fine"
End Sub
