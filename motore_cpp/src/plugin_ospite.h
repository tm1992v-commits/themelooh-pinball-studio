// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - plugin host of VUPIICS (MsgPluginManager + FlexDMD and the plugins without external
// libraries). Plain C interface so the Godot code (motore_vpx.cpp) and the Wine headers of the host never meet.
// Our own code, GPL-3.0-or-later.
#ifndef PLUGIN_OSPITE_H
#define PLUGIN_OSPITE_H

#ifdef __cplusplus
extern "C" {
#endif

// Starts MsgPluginManager, the «vpx» endpoint (VPXPluginAPI, MediaAPI, ScriptableAPI, LoggingAPI) and the plugins
// (FlexDMD, HelloScript, HelloWorld, WMP, UpscaleDMD, AlphaDMD, Nixie) with the same Load/Unload of VUPIICS.
// Returns the number of script classes the plugins registered (0 if the host could not be started). Idempotent.
int plugin_ospite_avvia(void);
// Unloads the plugins and releases the host. Returns 1 if it was running.
int plugin_ospite_ferma(void);
// Creates a plugin COM object as VUPIICS VPXPluginAPIImpl::CreateCOMPluginObject does: returns an IDispatch*
// with one reference (NULL if no plugin registered that class). Release it with plugin_ospite_rilascia.
void *plugin_ospite_crea(const char *classe);
void plugin_ospite_rilascia(void *oggetto);
// D1c5: deferred plugin callbacks of the MsgPluginManager (ProcessAsyncCallbacks, as VUPIICS calls once per frame).
void plugin_ospite_processa(void);
// E14b (20/12/2026): game time in seconds for VPXPluginAPI::GetGameTime (VUPIICS Player::GetGameTime returns
// g_pplayer->m_time_sec, the physics time, NOT the wall clock): the plugins follow the game and not the PC clock,
// so a run is repeatable. Called by the physics at every millisecond of game time.
void plugin_ospite_imposta_tempo_gioco(double secondi);
// P1b: table file of the running table, for VPXPluginAPI::GetTableInfo (VUPIICS: m_ptable->m_filename). Empty clears.
void plugin_ospite_imposta_tavolo(const char *percorso);
// D1c6: the default DMD frame as VUPIICS reads it (ResURIResolver::GetDisplayState with DefaultDmdUri).
// Returns 1 if a frame exists (dati/bytes are valid until the next call); 0 if no source or no frame.
// formato = CTLPI_DISPLAY_FORMAT_xxx (1 LUM32F float, 2 SRGB888 rgb bytes, 3 SRGB565 uint16).
int plugin_ospite_dmd(int *larghezza, int *altezza, int *formato, unsigned int *frame_id, const void **dati, int *bytes);
// Q2 (18/12/2026): ancillary renderers of the Backglass window announced by the plugins (VPXPI_MSG_GET_AUX_RENDERER,
// collected as VUPIICS Player::OnAuxRendererChanged, player.cpp 2941-2981; the B2S plugin announces one). Returns 1 if
// there is at least one (so the game only asks for a frame when a renderer exists).
int plugin_ospite_ha_backglass(void);
// Q2: renders the Backglass window like VUPIICS Renderer::RenderAncillaryWindow (Renderer.cpp 2239-2330) into an RGBA8
// CPU image of the given size: pixel = larghezza*altezza*4 bytes, row 0 at the top, straight (not premultiplied) alpha,
// cleared to transparent. Returns 1 if a renderer drew (the return value of AncillaryRendererDef::Render), 0 if none
// drew or there is no renderer; *cambiato = 1 if the image differs from the previous call with the same size.
int plugin_ospite_disegna_backglass(int larghezza, int altezza, unsigned char *pixel, int *cambiato);

#ifdef __cplusplus
}
#endif

#endif
