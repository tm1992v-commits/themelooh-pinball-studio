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
// P1b: table file of the running table, for VPXPluginAPI::GetTableInfo (VUPIICS: m_ptable->m_filename). Empty clears.
void plugin_ospite_imposta_tavolo(const char *percorso);
// D1c6: the default DMD frame as VUPIICS reads it (ResURIResolver::GetDisplayState with DefaultDmdUri).
// Returns 1 if a frame exists (dati/bytes are valid until the next call); 0 if no source or no frame.
// formato = CTLPI_DISPLAY_FORMAT_xxx (1 LUM32F float, 2 SRGB888 rgb bytes, 3 SRGB565 uint16).
int plugin_ospite_dmd(int *larghezza, int *altezza, int *formato, unsigned int *frame_id, const void **dati, int *bytes);

#ifdef __cplusplus
}
#endif

#endif
