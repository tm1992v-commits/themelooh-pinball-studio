' SPDX-License-Identifier: GPL-3.0-or-later
' Banco di controller.vbs, scatola nera: il fondale non si puo' creare (si lancia con --senza_plugin).
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
ExecuteGlobal GetTextFile("controller.vbs")
Const cGameName = "prova_tps"
Sub Nota(s) : Debug.Print s : End Sub
Sub Passo(ms) : End Sub
Sub Table1_Init()
	LoadEM
	Nota "senza fondale: B2SOn " & CStr(CBool(B2SOn)) & " [" & SoundFX("a", 0) & "] [" & SoundFX("a", 1) & "] [" & SoundFXDOF("b", 5, DOFPulse, DOFKnocker) & "]"
	DOF 101, DOFOn : DOF 102, DOFPulse
	If B2SOn Then Controller.Stop
	Nota "il tavolo continua"
End Sub
