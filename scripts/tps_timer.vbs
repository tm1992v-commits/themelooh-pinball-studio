' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Timer comune dei tavoli: battito da 40 ms, eventi in lista collegata.

' Stato globale del timer.
Dim tps_testa
Dim tps_contatti
Dim tps_sospese
Dim tps_numero
Dim tps_battito
Dim tps_dentro
Dim tps_inAccensione

' Contenitore per copiare valori che possono essere oggetto.
Class tps_Valore
	Public v
End Class

' Copia un valore che può essere oggetto nel posto unico previsto.
Sub tps_Copia(destinazione, valore)
	If IsObject(valore) Then
		Set destinazione.v = valore
	Else
		destinazione.v = valore
	End If
End Sub

' Minimo un battito: un ritardo piccolo o negativo diventa 1.
Function tps_AlmenoUno(valore)
	If valore < 1 Then
		tps_AlmenoUno = 1
	Else
		tps_AlmenoUno = valore
	End If
End Function

' Guardia locale: azzera "dentro battito" anche quando un errore interrompe.
Class tps_GuardiaBattito
	Private Sub Class_Terminate()
		tps_dentro = False
	End Sub
End Class

Class tps_OggettoContatto
	Public chiave
	Public turno
	Public ultimoAcceso
	Public sospesi
	Public ultimoNumero
	Public prossimo
End Class

' Evento azione: testo, GetRef, oppure niente.
Class tps_EventoAzione
	Public battito
	Public numero
	Public cosa
	Public argomento
	Public prossimo
	Public Sub Esegui()
		If IsObject(cosa.v) Then
			Dim r
			Set r = cosa.v
			Call r(argomento.v)
		ElseIf VarType(cosa.v) = 8 Then
			If Len(cosa.v) > 0 Then
				ExecuteGlobal cosa.v & " " & argomento.v
			End If
		End If
	End Sub
End Class

' Evento accensione di un impulso.
Class tps_EventoAccensione
	Public battito
	Public numero
	Public contatto
	Public valoreContatto
	Public conAzione
	Public ritardo
	Public cosa
	Public prossimo
	Public Sub Esegui()
		Set tps_inAccensione = contatto
		Controller.Switch(valoreContatto.v) = True
		Set tps_inAccensione = Nothing
		If numero = contatto.ultimoNumero Then
			contatto.ultimoAcceso = True
		End If
		Dim ev
		Set ev = New tps_EventoSpegnimento
		ev.battito = tps_battito + 40
		ev.numero = numero
		Set ev.contatto = contatto
		Set ev.valoreContatto = valoreContatto
		ev.conAzione = conAzione
		Set ev.ritardo = ritardo
		Set ev.cosa = cosa
		Set ev.prossimo = Nothing
		tps_sospese = tps_sospese + 1
		tps_Inserisci ev
	End Sub
End Class

' Evento spegnimento di un impulso.
Class tps_EventoSpegnimento
	Public battito
	Public numero
	Public contatto
	Public valoreContatto
	Public conAzione
	Public ritardo
	Public cosa
	Public prossimo
	Public Sub Esegui()
		contatto.sospesi = contatto.sospesi - 1
		Controller.Switch(valoreContatto.v) = False
		Dim ev
		If conAzione Then
			Set ev = New tps_EventoAzione
			ev.battito = tps_battito + 40 * tps_AlmenoUno(ritardo.v \ 40)
			ev.numero = numero
			Set ev.cosa = cosa
			Set ev.argomento = valoreContatto
		Else
			Set ev = New tps_EventoFine
			ev.battito = tps_battito + 40
			ev.numero = numero
		End If
		Set ev.prossimo = Nothing
		tps_sospese = tps_sospese + 1
		tps_Inserisci ev
	End Sub
End Class

' Evento fine: tiene il posto della richiesta per un battito dopo lo spegnimento.
Class tps_EventoFine
	Public battito
	Public numero
	Public prossimo
	Public Sub Esegui()
	End Sub
End Class

' Inserisce un evento nella lista ordinata per battito e numero di richiesta.
Sub tps_Inserisci(ev)
	Dim corrente
	If tps_testa Is Nothing Then
		Set tps_testa = ev
		Exit Sub
	End If
	If tps_VienePrima(ev, tps_testa) Then
		Set ev.prossimo = tps_testa
		Set tps_testa = ev
		Exit Sub
	End If
	Set corrente = tps_testa
	Do While Not (corrente.prossimo Is Nothing)
		If tps_VienePrima(ev, corrente.prossimo) Then
			Exit Do
		End If
		Set corrente = corrente.prossimo
	Loop
	Set ev.prossimo = corrente.prossimo
	Set corrente.prossimo = ev
End Sub

Function tps_VienePrima(a, b)
	If a.battito < b.battito Then
		tps_VienePrima = True
	ElseIf a.battito > b.battito Then
		tps_VienePrima = False
	ElseIf a.numero < b.numero Then
		tps_VienePrima = True
	Else
		tps_VienePrima = False
	End If
End Function

' Trova o crea il piccolo oggetto del contatto.
Function tps_TrovaContatto(n)
	Dim chiave, c
	chiave = CStr(n)
	Set c = tps_contatti
	Do While Not (c Is Nothing)
		If c.chiave = chiave Then
			Set tps_TrovaContatto = c
			Exit Function
		End If
		Set c = c.prossimo
	Loop
	Set c = New tps_OggettoContatto
	c.chiave = chiave
	c.turno = 0
	c.ultimoAcceso = False
	c.sospesi = 0
	c.ultimoNumero = 0
	Set c.prossimo = tps_contatti
	Set tps_contatti = c
	Set tps_TrovaContatto = c
End Function

' Chiede un'azione con ritardo (AddTimer / AddTimer2).
Sub tps_ChiediAzione(ritardo, cosa, id)
	Dim b, bersaglio
	b = ritardo \ 40
	If tps_dentro Then
		If b <= 0 Then
			bersaglio = tps_battito
		Else
			bersaglio = tps_battito + 40 * b
		End If
	Else
		bersaglio = tps_battito + 40 * tps_AlmenoUno(b)
	End If
	If tps_sospese >= 50 Then
		Exit Sub
	End If
	tps_numero = tps_numero + 1
	Dim ev, wCosa, wArg
	Set ev = New tps_EventoAzione
	ev.battito = bersaglio
	ev.numero = tps_numero
	Set wCosa = New tps_Valore
	tps_Copia wCosa, cosa
	Set ev.cosa = wCosa
	Set wArg = New tps_Valore
	tps_Copia wArg, id
	Set ev.argomento = wArg
	Set ev.prossimo = Nothing
	tps_sospese = tps_sospese + 1
	tps_Inserisci ev
End Sub

' Chiede un impulso su un contatto.
Sub tps_ChiediImpulso(n, ritardo, cosa, conAzione)
	Dim c, turno
	Set c = tps_TrovaContatto(n)
	If c.sospesi >= 5 Then
		Exit Sub
	End If
	If tps_sospese >= 50 Then
		Exit Sub
	End If
	tps_numero = tps_numero + 1
	If c.sospesi = 0 Then
		turno = tps_battito
	ElseIf c.ultimoAcceso Then
		turno = c.turno + 40
	Else
		turno = c.turno + 80
	End If
	c.turno = turno
	c.ultimoAcceso = False
	c.sospesi = c.sospesi + 1
	c.ultimoNumero = tps_numero
	Dim ev, wN, wRit, wCosa
	Set ev = New tps_EventoAccensione
	ev.battito = turno
	ev.numero = tps_numero
	Set ev.contatto = c
	Set wN = New tps_Valore
	tps_Copia wN, n
	Set ev.valoreContatto = wN
	ev.conAzione = conAzione
	Set wRit = New tps_Valore
	tps_Copia wRit, ritardo
	Set ev.ritardo = wRit
	Set wCosa = New tps_Valore
	tps_Copia wCosa, cosa
	Set ev.cosa = wCosa
	Set ev.prossimo = Nothing
	tps_sospese = tps_sospese + 1
	tps_Inserisci ev
End Sub

' Esegue tutti gli eventi pronti, mescolando gli arretrati per numero di richiesta.
Sub tps_EseguiPronti()
	Dim scelto, precScelto, prec, cur
	Do While Not (tps_testa Is Nothing)
		If tps_testa.battito > tps_battito Then
			Exit Do
		End If
		Set scelto = Nothing
		Set precScelto = Nothing
		Set prec = Nothing
		Set cur = tps_testa
		Do While Not (cur Is Nothing)
			If cur.battito > tps_battito Then
				Exit Do
			End If
			If scelto Is Nothing Then
				Set scelto = cur
				Set precScelto = prec
			ElseIf cur.numero < scelto.numero Then
				Set scelto = cur
				Set precScelto = prec
			End If
			Set prec = cur
			Set cur = cur.prossimo
		Loop
		If precScelto Is Nothing Then
			Set tps_testa = scelto.prossimo
		Else
			Set precScelto.prossimo = scelto.prossimo
		End If
		Set scelto.prossimo = Nothing
		tps_sospese = tps_sospese - 1
		scelto.Esegui
	Loop
End Sub

' Oggetto chiamato dagli script dei tavoli.
Class tps_Timer
	Public Sub AddTimer(ritardo, cosa)
		tps_ChiediAzione ritardo, cosa, 0
	End Sub
	Public Sub AddTimer2(ritardo, cosa, id)
		tps_ChiediAzione ritardo, cosa, id
	End Sub
	Public Sub PulseSw(n)
		tps_ChiediImpulso n, 0, Empty, False
	End Sub
	Public Sub PulseSwitch(n, ritardo, cosa)
		tps_ChiediImpulso n, ritardo, cosa, True
	End Sub
	Public Default Property Get Chiamata(n, ritardo, cosa)
		Me.PulseSwitch n, ritardo, cosa
	End Property
End Class

' Avvio del Timer del tavolo: non azzera le richieste già fatte.
Sub PulseTimer_Init()
	Me.Interval = 40
	Me.Enabled = True
End Sub

' Un battito del Timer: esegue ciò che è pronto.
Sub PulseTimer_Timer()
	Dim g
	tps_dentro = True
	Set g = New tps_GuardiaBattito
	If Not (tps_inAccensione Is Nothing) Then
		tps_inAccensione.sospesi = tps_inAccensione.sospesi - 1
		Set tps_inAccensione = Nothing
	End If
	tps_battito = tps_battito + 40
	tps_EseguiPronti
	tps_dentro = False
	Set g = Nothing
End Sub

' Inizializzazione delle variabili globali e dell'oggetto vpmTimer.
Set tps_testa = Nothing
Set tps_contatti = Nothing
tps_sospese = 0
tps_numero = 0
tps_battito = 0
tps_dentro = False
Set tps_inAccensione = Nothing
Set vpmTimer = New tps_Timer
