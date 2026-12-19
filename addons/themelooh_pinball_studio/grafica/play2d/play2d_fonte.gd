# SPDX-License-Identifier: GPL-3.0-or-later
## Tradotto da VUPIICS src/renderer/Play2D.cpp (GPLv3+): lo STATO VIVO letto dalle decisioni di Play2D (passo G1a del
## piano PIANO_GRAFICA_COME_PLAY2D.md; nessun disegno). In C++ questi dati stanno in g_pplayer (tavolo, parti, palline)
## e nelle interfacce dello script (ReadProp/ReadBool/ReadFloat/ReadString, 2477-2521). Qui c'è una classe base con un
## metodo per ogni dato letto da FlipperAboveBall (2086-2099), PartState (2104-2121), StatePartOverBall (2126-2183, con
## ProjectBall 594-630), PezzoTrasparente (2200-2208), ProfonditaPunto (2213-2218), QuotaPezzo (2224-2274),
## ProfonditaPezzo (2278-2284), BumperPoseDistance (2351-2362), DrawParts (2369-2475) e ScriptPartFrame (2532-2628).
## Ogni metodo restituisce il predefinito che il C++ usa quando il dato manca: la classe base è la fonte «vuota»
## (nessun dato: tipo sconosciuto, parti a zero, script che non risponde, nessuna pallina). G2 collega qui il motore e
## lo script veri.
class_name Play2DFonte
extends RefCounted


## Play2D.cpp:2106,2130,2202,2230 (parte->GetItemType()): il tipo del pezzo del tavolo (ItemTypeEnum di VPX) come
## stringa: "bumper" (eItemBumper), "hittarget" (eItemHitTarget), "trigger" (eItemTrigger), "plunger" (eItemPlunger),
## "flipper" (eItemFlipper), "spinner" (eItemSpinner), "gate" (eItemGate), "primitive" (eItemPrimitive), "flasher"
## (eItemFlasher), "light" (eItemLight), "rubber" (eItemRubber), "ramp" (eItemRamp), "surface" (eItemSurface).
## Predefinito "altro": in C++ cade nei rami default (PartState 0, StatePartOverBall false, PezzoTrasparente false,
## QuotaPezzo superficie("")).
func tipo_pezzo(_nome: String) -> String:
	return "altro"


## Play2D.cpp:2282 (sp.part->GetCenter()): centro del pezzo nel piano del tavolo. Predefinito (0, 0).
func centro(_nome: String) -> Vector2:
	return Vector2.ZERO


## Play2D.cpp:2235,2241,2245 (m_d.m_vPosition di primitive e hittarget). Predefinito (0, 0, 0).
func posizione_pezzo(_nome: String) -> Vector3:
	return Vector3.ZERO


## Play2D.cpp:2235,2245 (m_d.m_vSize di primitive e hittarget: QuotaPezzo usa 0.5 * m_vSize.z). Predefinito (0, 0, 0).
func dimensione_pezzo(_nome: String) -> Vector3:
	return Vector3.ZERO


## Play2D.cpp:2088,2135,2136,2147,2229,2247-2272 (m_d.m_szSurface: nome della superficie su cui poggia il pezzo).
## Predefinito "": PinTable::GetSurfaceHeight("") è 0 (pintable.cpp:5745).
func superficie_pezzo(_nome: String) -> String:
	return ""


## Play2D.cpp:2229 (PinTable::GetSurfaceHeight(nome, x, y), 2088, 2135, 2147). Predefinito 0 (superficie mancante o
## vuota: pintable.cpp:5745,5755).
func altezza_superficie(_nome_superficie: String, _x: float, _y: float) -> float:
	return 0.0


## Play2D.cpp:2240,2354 (Bumper::m_d.m_heightScale: quanto sale il bumper sopra la superficie). Predefinito 0.
func altezza_scala_bumper(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2354 (Bumper::m_d.m_ringDropOffset: quanto scende l'anello, 0 = su; Bumper() lo azzera,
## bumper.cpp:59). Predefinito 0.
func scostamento_anello_bumper(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2253,2258,2260,2261 (m_d.m_height di spinner, gate, flasher, rubber). Predefinito 0.
func altezza_pezzo(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2265,2270 (m_d.m_heightbottom di ramp e surface). Predefinito 0.
func quota_bassa(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2265,2270 (m_d.m_heighttop di ramp e surface). Predefinito 0.
func quota_alta(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2205 (Primitive::m_d.m_alpha: PezzoTrasparente confronta alpha < 100). Predefinito 1.0, il default del
## campo in C++ (primitive.h:58).
func alpha_primitiva(_nome: String) -> float:
	return 1.0


## Play2D.cpp:2388-2391 (Flipper::GetHitFlipper() null se manca; HitFlipper::m_flipperMover.m_angleCur). Null quando
## manca HitFlipper: come il C++ che salta la paletta (2389-2390).
func angolo_paletta(_nome: String) -> Variant:
	return null


## Play2D.cpp:2395-2398 (Spinner::GetHitSpinner() null se manca; HitSpinner::m_spinnerMover.m_angle). Null se manca.
func angolo_spinner(_nome: String) -> Variant:
	return null


## Play2D.cpp:2402-2405 (Gate::GetHitGate() null se manca; HitGate::m_gateMover.m_angle). Null se manca.
func angolo_cancello(_nome: String) -> Variant:
	return null


## Play2D.cpp:2110-2111,2417-2418 (Bumper::GetHitCircle() null se manca; BumperHitCircle::m_bumperanim_ringAnimOffset).
## Predefinito 0: in C++ hc null dà 0 (2111) e l'anello del DrawParts resta 0 (2413,2417).
func anello_bumper(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2419-2420 (Bumper::GetSkirtRotXForExport2D / GetSkirtRotYForExport2D = m_rotx / m_roty in gradi).
## Predefinito (0, 0): bumper.h:196-197.
func gonna_bumper(_nome: String) -> Vector2:
	return Vector2.ZERO


## Play2D.cpp:2113 (HitTarget::GetAnimOffset = m_moveAnimationOffset). Predefinito 0.
func scostamento_bersaglio(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2114 (Trigger::GetAnimOffset = m_animHeightOffset). Predefinito 0.
func scostamento_trigger(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2117-2118 (Plunger::GetHitPlunger() null se manca; HitPlunger::m_plungerMover.m_pos). Predefinito 0: in
## C++ hp null dà 0 (2118).
func posizione_molla(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2147 (Plunger::m_d.m_v, per StatePartOverBall). Predefinito (0, 0).
func posizione_molla_xy(_nome: String) -> Vector2:
	return Vector2.ZERO


## Play2D.cpp:2147 (Plunger::m_d.m_stroke: la molla va da m_v.y - m_stroke a m_v.y). Predefinito 0.
func corsa_molla(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2491-2501 (ReadBool: proprietà dello script del pezzo, convertita a bool; se non c'è, predefinito).
func leggi_bool(_nome: String, _proprieta: String, predefinito: bool) -> bool:
	return predefinito


## Play2D.cpp:2502-2512 (ReadFloat: proprietà dello script del pezzo, convertita a float; se non c'è, predefinito).
func leggi_float(_nome: String, _proprieta: String, predefinito: float) -> float:
	return predefinito


## Play2D.cpp:2513-2521 (ReadString: proprietà dello script del pezzo; in C++ se manca o non è una stringa dà "").
## Predefinito: quello passato da chi chiama (ScriptPartFrame usa "").
func leggi_stringa(_nome: String, _proprieta: String, predefinito: String) -> String:
	return predefinito


## Play2D.cpp:2091,2162 (g_pplayer->m_vball): elenco delle palline, ognuna {pos: Vector3, raggio: float, visibile: bool}
## (ball->GetPosition(), ball->GetRadius(), ball->m_d.m_visible). Predefinito: nessuna pallina.
func palline() -> Array:
	return []


## Play2D.cpp:2278-2284 (g_pplayer != nullptr && g_pplayer->m_ptable != nullptr): c'è il tavolo? Predefinito true: una
## fonte esiste solo con il tavolo (senza tavolo il C++ dà 0 in QuotaPezzo 2227-2228 e ProfonditaPezzo 2280-2281).
func ha_tavolo() -> bool:
	return true


## Play2D.cpp:614-619 (ProjectBall, ramo senza camera della cottura: mvp.GetModelViewProj(0).MultiplyVector di p e di
## p + (r, 0, 0), con divisione per w, matrix.h:759-771): il punto in spazio clip. Restituisce Vector3(cx, cy, rx).
## Predefinito: matrice identità (nessuna vista viva collegata): cx = x, cy = y, rx = |r|.
func proietta_viva(pos: Vector3, raggio: float) -> Vector3:
	return Vector3(pos.x, pos.y, absf(raggio))


## ---- Luci e flasher (passo G1b): quello che DrawLightsPass (Play2D.cpp:2821-3065) e DrawFlashers (3165-3320) leggono
## dal pezzo vivo del tavolo (Light, Flasher). Predefiniti = i valori che il C++ dà quando il dato manca. --------------


## Play2D.cpp:2898,2950 (light->m_d.m_color, COLORREF = 0x00BBGGRR): colore vivo della luce. Predefinito RGB(255, 255, 0) =
## 0x00FFFF, il colore che Light::Load dà a una luce senza il proprio (light.cpp:811).
func luce_colore(_nome: String) -> int:
	return 0x00FFFF


## Play2D.cpp:2934,3108,3123 (light->m_d.m_intensity): intensità della luce nel .vpx (quella piena). Predefinito 10.0, il
## predefinito di Intensity (core/Settings_properties.inl:1123).
func luce_intensita(_nome: String) -> float:
	return 10.0


## Play2D.cpp:2934,3108,3123 (light->m_d.m_intensity_scale): scala dell'intensità. Predefinito 1.0 (light.cpp:103,
## Light::SetDefaults).
func luce_scala_intensita(_nome: String) -> float:
	return 1.0


## Play2D.cpp:2940,3108,3123 (light->m_currentIntensity): l'intensità viva della luce (quella che lo script accende).
## Predefinito 0.0: luce spenta (light.cpp:304, m_currentIntensity = m_intensity * m_intensity_scale * state).
func luce_intensita_viva(_nome: String) -> float:
	return 0.0


## Play2D.cpp:2986,3031 (light->m_d.m_vCenter): centro della luce nel piano del tavolo. Predefinito (0, 0).
func luce_centro(_nome: String) -> Vector2:
	return Vector2.ZERO


## Play2D.cpp:2986,3031 (light->m_d.m_bulbHaloHeight): quota dell'alone della luce sopra il piano. Predefinito 28.0, il
## predefinito di BulbHaloHeight (core/Settings_properties.inl:1135).
func luce_altezza_alone(_nome: String) -> float:
	return 28.0


## Play2D.cpp:3107,3122 (g_pplayer->m_ptable->GetLight(d.m_szLightmap) != nullptr): la luce indicata come lightmap di un
## flasher esiste nel tavolo? Predefinito false: in C++ senza quella luce la modulazione della lightmap si salta e
## l'alpha resta com'è (3107, 3122).
func luce_esiste(_nome: String) -> bool:
	return false


## Play2D.cpp:1299-1301,3177 (s_flashers: i pezzi del tavolo di tipo eItemFlasher, nell'ordine dei pezzi del tavolo):
## elenco dei nomi dei flasher del tavolo. Predefinito: nessun flasher.
func nomi_flasher() -> Array:
	return []


## Play2D.cpp:3103,3133,3180 (FlasherData::m_isVisible). Predefinito true (flasher.h:53).
func flasher_visibile(_nome: String) -> bool:
	return true


## Play2D.cpp:3103,3180 (Flasher::m_lockedByLS: il flasher è comandato da un light sequencer). Predefinito false
## (flasher.h:179).
func flasher_bloccato_ls(_nome: String) -> bool:
	return false


## Play2D.cpp:3103,3180 (Flasher::m_inPlayState: stato in partita del light sequencer). Predefinito false (flasher.h:180).
func flasher_in_play_state(_nome: String) -> bool:
	return false


## Play2D.cpp:3103,3133,3180 (FlasherData::m_renderMode): 0 = FLASHER, 1 = DMD, 2 = DISPLAY, 3 = ALPHASEG, 4 = EXT_RENDER
## (flasher.h:23-30). Predefinito 0 = FLASHER (flasher.h:31).
func flasher_modo_render(_nome: String) -> int:
	return 0


## Play2D.cpp:3103,3133,3180,3261 (FlasherData::m_color, COLORREF = 0x00BBGGRR). Predefinito RGB(50, 200, 50) = 0x32C832,
## il predefinito di Color (core/Settings_properties.inl:1006).
func flasher_colore(_nome: String) -> int:
	return 0x32C832


## Play2D.cpp:3105,3120,3135 ((float)FlasherData::m_alpha: in C++ è un intero). Predefinito 100.0, il predefinito di
## Opacity (core/Settings_properties.inl:1009).
func flasher_alpha(_nome: String) -> float:
	return 100.0


## Play2D.cpp:3106,3121 (FlasherData::m_szLightmap: nome della luce che comanda l'opacità del flasher). Predefinito ""
## (nessuna lightmap: la modulazione si salta).
func flasher_lightmap(_nome: String) -> String:
	return ""


## Play2D.cpp:3109,3124,3135 (FlasherData::m_intensity_scale). Predefinito 1.0 (flasher.cpp:81, Flasher::SetDefaults).
func flasher_scala_intensita(_nome: String) -> float:
	return 1.0


## Play2D.cpp:3182,3240 (FlasherData::m_height: quota del flasher, unità VPX). Predefinito 50.0, il predefinito di Height
## (core/Settings_properties.inl:1002).
func flasher_altezza(_nome: String) -> float:
	return 50.0


## Play2D.cpp:3262 (FlasherData::m_modulate_vs_add). Predefinito 0.9, il predefinito di ModulateVsAdd
## (core/Settings_properties.inl:1010).
func flasher_modula_vs_add(_nome: String) -> float:
	return 0.9


## Play2D.cpp:3282,3302-3310 (FlasherData::m_addBlend): 0 = AB_NONE (alpha semplice), 1 = AB_ADD, 2 = AB_ABSORB
## (flasher.h:59-64). Predefinito 0 = AB_NONE, il predefinito di AddBlend (core/Settings_properties.inl:1013).
func flasher_add_blend(_nome: String) -> int:
	return 0


## Play2D.cpp:3211 (FlasherData::m_szImageA): nome dell'immagine del flasher. Predefinito "", il predefinito di ImageA
## (core/Settings_properties.inl:1007).
func flasher_immagine(_nome: String) -> String:
	return ""


## Play2D.cpp:3211-3213 (g_pplayer->m_ptable->GetImage(d.m_szImageA) != nullptr): l'immagine del flasher esiste nel
## tavolo? Predefinito false: in C++ senza l'immagine il flasher vivo non si disegna (3212-3213).
func flasher_ha_immagine(_nome: String) -> bool:
	return false


## Play2D.cpp:3215-3216 (Flasher::GetPlay2DQuad, parts/flasher.cpp:960-976): i 4 angoli del quadro del flasher in unità
## del tavolo, nell'ordine dei punti del flasher: [Vector3, Vector3, Vector3, Vector3]. GetPlay2DQuad ruota i punti
## attorno al centro del loro riquadro (RotZ, RotY, RotX) e li alza di m_d.m_height: la stessa rotazione è già in TPS in
## importa_cottura.gd:872-891 (_flasher_ruota, F1b controllato), da applicare ai 4 punti del flasher. Predefinito [] =
## GetPlay2DQuad falso (il flasher non ha 4 punti, parts/flasher.cpp:962-963): il flasher vivo non si disegna
## (Play2D.cpp:3215-3216).
func flasher_quadro(_nome: String) -> Array:
	return []


## parts/flasher.cpp:906-926 (Flasher::RenderSetup, passato da DrawFlashers Play2D.cpp:3217-3236 con i vertici di
## GetPlay2DQuad 960-976): le 4 coordinate tu/tv dei vertici del flasher, nello stesso ordine dei 4 punti di
## flasher_quadro: [Vector2, Vector2, Vector2, Vector2]. ImageAlignment 1 (ImageModeWrap) = riquadro del flasher:
## (x - minX) / (maxX - minX), (y - minY) / (maxY - minY), con 0 se il riquadro è piatto (910-911); 0 (ImageModeWorld) =
## tavolo intero: x / (right - left), y / (bottom - top) (912-913, 923-924). Predefinito [] = nessuna uv (come
## flasher_quadro: senza i punti del flasher non ci sono uv e il flasher vivo non si disegna).
func flasher_uv(_nome: String) -> Array:
	return []
