// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - plugin host (D1c1 + P1b): the part of VUPIICS VPXPluginAPIImpl that lets the plugins (copied
// unchanged) start: MsgPluginManager, a «vpx» endpoint answering the GET_API messages (VPX: GetVpxInfo/GetTableInfo/
// PushNotification/UpdateNotification, the rest empty with «da fare»; Media: nullptr; Scriptable: DynamicTypeLibrary;
// Logging: log print), and Load/Unload of FlexDMD and the plugins without external libraries. The Scriptable
// functions mirror VUPIICS src/core/VPXPluginAPIImpl.cpp lines 385-480 (same calls, same lowerCase map of overrides).
// Our own code, GPL-3.0-or-later.
#include "core/stdafx.h"

#include "plugin_ospite.h"

#include "plugins/MsgPlugin.h"
#include "plugins/MsgPluginManager.h"
#include "plugins/ScriptablePlugin.h"
#include "plugins/VPXPlugin.h"
#include "plugins/MediaPlugin.h"
#include "plugins/LoggingPlugin.h"
#include "plugins/PagedUIPlugin.h"
#include "core/DynamicScript.h"
#include "plugins/ResURIResolver.h"

#include <chrono>
#include <cstdio>
#include <deque>
#include <cstring>
#include <map>
#include <memory>
#include <string>
#include <vector>

extern "C" void MSGPIAPI FlexDMDPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI FlexDMDPluginUnload();
extern "C" void MSGPIAPI HelloScriptPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI HelloScriptPluginUnload();
extern "C" void MSGPIAPI HelloWorldPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI HelloWorldPluginUnload();
extern "C" void MSGPIAPI WMPPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI WMPPluginUnload();
extern "C" void MSGPIAPI UpscaleDMDPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI UpscaleDMDPluginUnload();
extern "C" void MSGPIAPI AlphaDMDPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI AlphaDMDPluginUnload();
extern "C" void MSGPIAPI NixiePluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI NixiePluginUnload();
extern "C" void MSGPIAPI PUPPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI PUPPluginUnload();
extern "C" void MSGPIAPI B2SPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI B2SPluginUnload();

namespace {

struct Ospite {
   std::unique_ptr<MsgPI::MsgPluginManager> manager;
   std::shared_ptr<MsgPI::MsgPlugin> vpxPlugin;
   std::shared_ptr<MsgPI::MsgPlugin> flexdmdPlugin;
   std::vector<std::shared_ptr<MsgPI::MsgPlugin>> plugins; // P1b: gli altri plugin, in ordine di carico
   unsigned int getVpxApiId = 0, getMediaApiId = 0, getScriptApiId = 0, getLoggingApiId = 0;
   unsigned int getPagedUIApiId = 0;
   DynamicTypeLibrary typeLibrary;
   VPXPluginAPI vpxApi {};
   ScriptablePluginAPI scriptApi {};
   LoggingPluginAPI loggingApi {};
   MediaAPI mediaApi {}; // P1c: come VUPIICS; senza FFmpeg le funzioni rispondono «non disponibile»
   PagedUIPluginAPI pagedUIApi {}; // P1c: registro delle pagine, nessuna finestra
   std::map<unsigned int, std::map<std::string, std::string>> pagine; // endpoint -> (id -> nome)
   std::chrono::steady_clock::time_point avvio = std::chrono::steady_clock::now();
   std::map<std::string, const ScriptClassDef*> comOverrides;
   std::unique_ptr<PinballPlugin::ResURIResolver> resolver;
   unsigned int classi = 0;
   std::string percorsoTavolo; // P1b: file .vpx del tavolo (VUPIICS: m_ptable->m_filename)
};

Ospite* g_ospite = nullptr;
int g_usi = 0; // quanti MotoreVPX hanno avviato l'ospite (l'ospite si smonta quando torna a 0)

// --- VPX API: GetVpxInfo/GetTableInfo/PushNotification come VPXPluginAPIImpl.cpp (righe 25-85, 520-545) ---
void MSGPIAPI GetVpxInfo(VPXInfo* info)
{
   static const char* const cartella = "";
   if (info)
   {
      info->path = cartella;
      info->prefPath = cartella;
   }
}

void MSGPIAPI GetTableInfo(VPXTableInfo* info)
{
   // VPXPluginAPIImpl.cpp:38-55: solo in partita (qui: solo se il GDScript ha dato il percorso del .vpx)
   if (info == nullptr)
      return;
   if (g_ospite == nullptr || g_ospite->percorsoTavolo.empty())
   {
      memset(info, 0, sizeof(VPXTableInfo));
      return;
   }
   info->path = g_ospite->percorsoTavolo.c_str();
   // da fare: larghezza/altezza del tavolo (m_ptable->m_right/m_bottom) non passate dal GDScript
   info->tableWidth = 0.f;
   info->tableHeight = 0.f;
}

unsigned int MSGPIAPI PushNotification(const char* msg, const int lengthMs)
{
   // VUPIICS lo mette nella LiveUI; TPS non ha finestre: va nel log (come il resto dell'ospite)
   (void)lengthMs;
   fprintf(stderr, "[vpx] PushNotification: %s\n", msg ? msg : "");
   return 0;
}

unsigned int MSGPIAPI UpdateNotification(const unsigned int handle, const char* msg, const int lengthMs)
{
   (void)handle;
   (void)lengthMs;
   fprintf(stderr, "[vpx] PushNotification: %s\n", msg ? msg : "");
   return 0;
}

// --- View management: da fare (TPS non ha viste 3D); come VPXPluginAPIImpl senza partita mette a zero ---
void MSGPIAPI DisableStaticPrerendering(const int disable) { (void)disable; } // da fare: prerendering statico
void MSGPIAPI GetActiveViewSetup(VPXViewSetupDef* view)
{
   // da fare: vista attiva (VPXPluginAPIImpl.cpp:64-70: senza partita azzera la struttura)
   if (view != nullptr)
      memset(view, 0, sizeof(VPXViewSetupDef));
}
void MSGPIAPI SetActiveViewSetup(VPXViewSetupDef* view) { (void)view; } // da fare: vista attiva

// --- Input management: da fare (i tasti li gestisce script_tavolo_vpx.gd) ---
void MSGPIAPI GetInputState(VPXInputState* state)
{
   if (state != nullptr)
      memset(state, 0, sizeof(VPXInputState)); // da fare: stato dei tasti verso i plugin
}
void MSGPIAPI SetInputState(VPXInputState* state) { (void)state; } // da fare: input dai plugin (RemoteControl)

// --- Game state: come VPXPluginAPIImpl::GetGameTime (secondi dall'avvio della partita; qui dall'avvio dell'ospite) ---
double MSGPIAPI GetGameTime()
{
   if (g_ospite == nullptr)
      return 0.0;
   return std::chrono::duration<double>(std::chrono::steady_clock::now() - g_ospite->avvio).count();
}

// --- Rendering: P1c, texture in memoria (come BaseTexture, ma senza GPU: dati consultabili dal C++) ---
struct NostraTexture
{
   VPXTextureInfo info {};
   std::vector<uint8_t> dati;
};

static int byte_per_pixel(VPXTextureFormat format)
{
   switch (format)
   {
   case VPXTEXFMT_BW32F: return 4;
   case VPXTEXFMT_sRGB8: return 3;
   case VPXTEXFMT_sRGBA8: return 4;
   case VPXTEXFMT_sRGB565: return 2;
   default: return 4;
   }
}

VPXTexture MSGPIAPI CreateTexture(uint8_t* rawData, int size)
{
   // da fare: decodifica di immagini codificate (webp, exr…): serve un decodificatore, TPS non ce l'ha
   (void)rawData; (void)size;
   return nullptr;
}
void MSGPIAPI UpdateTexture(VPXTexture* texture, int width, int height, VPXTextureFormat format, const void* image)
{
   if (texture == nullptr || width <= 0 || height <= 0 || image == nullptr)
      return;
   NostraTexture* tex = static_cast<NostraTexture*>(*texture);
   if (tex == nullptr)
   {
      tex = new NostraTexture();
      *texture = tex;
   }
   const size_t n = (size_t)width * (size_t)height * (size_t)byte_per_pixel(format);
   tex->dati.resize(n);
   memcpy(tex->dati.data(), image, n);
   tex->info.width = (unsigned int)width;
   tex->info.height = (unsigned int)height;
   tex->info.format = format;
   tex->info.data = tex->dati.data();
}
VPXTextureInfo* MSGPIAPI GetTextureInfo(VPXTexture texture)
{
   NostraTexture* tex = static_cast<NostraTexture*>(texture);
   return tex ? &tex->info : nullptr;
}
void MSGPIAPI DeleteTexture(VPXTexture texture)
{
   delete static_cast<NostraTexture*>(texture);
}
void MSGPIAPI RunScript(const char* script) { (void)script; } // da fare: script da un plugin
int MSGPIAPI MediaGetFramePixels(Media media, MediaFrame frame, const uint8_t** data, unsigned int* width, unsigned int* height);
void MSGPIAPI UpdateTextureFromFrame(Media media, MediaFrame frame, VPXTexture* texture)
{
   // come VPXPluginAPIImpl::MediaUpdateTextureFromFrame, con la MediaAPI dell'ospite (che senza decodifica dà errore)
   if (media == nullptr || frame == nullptr || texture == nullptr)
      return;
   const uint8_t* data = nullptr;
   unsigned int w = 0, h = 0;
   if (MediaGetFramePixels(media, frame, &data, &w, &h) == 0)
      UpdateTexture(texture, (int)w, (int)h, VPXTEXFMT_sRGBA8, data);
}

// --- MediaAPI: come VPXPluginAPIImpl (MediaOpen…), ma senza decodificatore: risponde «non disponibile» ---
Media MSGPIAPI MediaOpen(const char* path, unsigned int flags)
{
   (void)flags;
   // da fare: decodifica video/audio (FFmpeg: libavcodec/format/util/swscale sono in third-party/runtime-libs, ma la
   // classe VPX::MediaPlayer non e' compilata qui). Risponde nullptr = nessun media: FlexDMD fa video nero.
   static bool avvisato = false;
   if (!avvisato)
   {
      avvisato = true;
      fprintf(stderr, "[vpx] MediaAPI: decodifica non disponibile (nessun FFmpeg collegato): %s\n", path ? path : "");
   }
   return nullptr;
}
void MSGPIAPI MediaGetInfo(Media media, MediaInfo* info)
{
   (void)media;
   if (info != nullptr)
      memset(info, 0, sizeof(MediaInfo));
}
int MSGPIAPI MediaRead(Media media, MediaOutput* output) { (void)media; (void)output; return -1; }
int MSGPIAPI MediaSeek(Media media, double position) { (void)media; (void)position; return -1; }
void MSGPIAPI MediaSetVideoFrameSize(Media media, unsigned int width, unsigned int height) { (void)media; (void)width; (void)height; }
void MSGPIAPI MediaReleaseFrame(Media media, MediaFrame frame) { (void)media; (void)frame; }
int MSGPIAPI MediaGetFramePixels(Media media, MediaFrame frame, const uint8_t** data, unsigned int* width, unsigned int* height)
{
   (void)media; (void)frame; (void)data; (void)width; (void)height;
   return -1;
}
void MSGPIAPI MediaClose(Media media) { (void)media; }

// --- PagedUI: P1c, registro delle pagine dei plugin (nessuna finestra: le pagine si potranno mostrare dopo) ---
void MSGPIAPI RegisterSheet(const uint32_t endpointId, const PagedUISheetDef* sheet)
{
   if (g_ospite == nullptr || sheet == nullptr || sheet->id == nullptr)
      return;
   g_ospite->pagine[endpointId][sheet->id] = sheet->name ? sheet->name : "";
}
void MSGPIAPI UnregisterSheet(const uint32_t endpointId, const char* sheetId)
{
   if (g_ospite == nullptr || sheetId == nullptr)
      return;
   auto it = g_ospite->pagine.find(endpointId);
   if (it != g_ospite->pagine.end())
      it->second.erase(sheetId);
}
void MSGPIAPI RequestSheetRefresh(const uint32_t endpointId, const char* sheetId) { (void)endpointId; (void)sheetId; } // da fare: finestra pagine

void MSGPIAPI OnGetVpxAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<VPXPluginAPI**>(msgData) = &g_ospite->vpxApi;
}

void MSGPIAPI OnGetMediaAPI(const unsigned int, void*, void* msgData)
{
   // P1c: MediaAPI dell'ospite (senza decodifica: Open->nullptr, FlexDMD fa video nero come con nullptr)
   *static_cast<MediaAPI**>(msgData) = &g_ospite->mediaApi;
}

void MSGPIAPI OnGetPagedUIAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<PagedUIPluginAPI**>(msgData) = &g_ospite->pagedUIApi;
}

void MSGPIAPI OnGetScriptAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<ScriptablePluginAPI**>(msgData) = &g_ospite->scriptApi;
}

// --- Logging API: come VPXPluginAPIImpl::PluginLog (VPXPluginAPIImpl.cpp:362-381) ma stampa su stderr ---
void MSGPIAPI PluginLog(const char* source, const char* func, int line, unsigned int level, const char* message)
{
   const char* tipo = "INFO ";
   switch (level)
   {
   case LPI_LVL_DEBUG: tipo = "DEBUG"; break;
   case LPI_LVL_INFO: tipo = "INFO "; break;
   case LPI_LVL_WARN: tipo = "WARN "; break;
   case LPI_LVL_ERROR: tipo = "ERROR"; break;
   default: tipo = "ERROR"; message = "Invalid plugin log message level"; break;
   }
   fprintf(stderr, "[vpx] %s %s:%s(%d) %s\n", tipo, (source && *source) ? source : "", func ? func : "", line,
      message ? message : "");
}

void MSGPIAPI OnGetLoggingAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<LoggingPluginAPI**>(msgData) = &g_ospite->loggingApi;
}

// --- Scriptable API: same behaviour as VPXPluginAPIImpl (VPXPluginAPIImpl.cpp:385-478) ---
void MSGPIAPI RegisterScriptClass(ScriptClassDef* classDef)
{
   if (g_ospite == nullptr)
      return;
   ++g_ospite->classi;
   g_ospite->typeLibrary.RegisterScriptClass(classDef);
}

void MSGPIAPI RegisterScriptTypeAlias(const char* name, const char* aliasedType)
{
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.RegisterScriptTypeAlias(name, aliasedType);
}

void MSGPIAPI RegisterScriptArray(ScriptArrayDef* arrayDef)
{
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.RegisterScriptArray(arrayDef);
}

void MSGPIAPI SubmitTypeLibrary(const unsigned int endpointId)
{
   (void)endpointId;
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.ResolveAllClasses();
}

void MSGPIAPI OnScriptError(unsigned int type, const char* message)
{
   if (g_ospite == nullptr)
      return;
   static const char* const typeNames[] = { "Failure", "Invalid argument", "Null pointer", "Not implemented" };
   const char* const typeName = type < (unsigned int)(sizeof(typeNames) / sizeof(typeNames[0])) ? typeNames[type] : "Unknown error";
   const std::string text = (message && *message) ? std::string(message) : (std::string("Plugin reported an error: ") + typeName);
   fprintf(stderr, "[vpx] Script error reported by plugin (%s): %s\n", typeName, text.c_str());
   g_ospite->typeLibrary.ReportCallError(text);
}

ScriptClassDef* MSGPIAPI GetClassDef(const char* typeName)
{
   if (g_ospite == nullptr)
      return nullptr;
   return g_ospite->typeLibrary.ResolveClass(typeName);
}

void MSGPIAPI UnregisterScriptClass(ScriptClassDef* classDef)
{
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.UnregisterScriptClass(classDef);
}

void MSGPIAPI UnregisterScriptTypeAlias(const char* name)
{
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.UnregisterScriptTypeAlias(name);
}

void MSGPIAPI UnregisterScriptArray(ScriptArrayDef* arrayDef)
{
   if (g_ospite == nullptr)
      return;
   g_ospite->typeLibrary.UnregisterScriptArray(arrayDef);
}

void MSGPIAPI SetCOMObjectOverride(const char* className, const ScriptClassDef* classDef)
{
   if (g_ospite == nullptr)
      return;
   const std::string classId(lowerCase(className));
   if (classDef == nullptr)
      g_ospite->comOverrides.erase(classId);
   else
      g_ospite->comOverrides[classId] = classDef;
}

} // namespace

static void assicura_ospite();

extern "C" int plugin_ospite_avvia(void)
{
   assicura_ospite();
   if (g_ospite == nullptr)
      return 0;
   ++g_usi;
   return (int)g_ospite->classi;
}

static void assicura_ospite(void)
{
   if (g_ospite != nullptr)
      return;
   Ospite* const o = new Ospite();
   g_ospite = o;

   // VPXPluginAPI: stessa tabella di VPXPlugin.h, funzioni TPS dove si può, vuote con «da fare» le altre
   o->vpxApi.version = 1;
   o->vpxApi.GetVpxInfo = GetVpxInfo;
   o->vpxApi.GetTableInfo = GetTableInfo;
   o->vpxApi.PushNotification = PushNotification;
   o->vpxApi.UpdateNotification = UpdateNotification;
   o->vpxApi.DisableStaticPrerendering = DisableStaticPrerendering;
   o->vpxApi.GetActiveViewSetup = GetActiveViewSetup;
   o->vpxApi.SetActiveViewSetup = SetActiveViewSetup;
   o->vpxApi.GetInputState = GetInputState;
   o->vpxApi.SetInputState = SetInputState;
   o->vpxApi.GetGameTime = GetGameTime;
   o->vpxApi.CreateTexture = CreateTexture;
   o->vpxApi.UpdateTexture = UpdateTexture;
   o->vpxApi.GetTextureInfo = GetTextureInfo;
   o->vpxApi.DeleteTexture = DeleteTexture;
   o->vpxApi.RunScript = RunScript;
   o->vpxApi.UpdateTextureFromFrame = UpdateTextureFromFrame;

   o->scriptApi.version = 1;
   o->scriptApi.RegisterScriptClass = RegisterScriptClass;
   o->scriptApi.RegisterScriptTypeAlias = RegisterScriptTypeAlias;
   o->scriptApi.RegisterScriptArrayType = RegisterScriptArray;
   o->scriptApi.SubmitTypeLibrary = SubmitTypeLibrary;
   o->scriptApi.UnregisterScriptClass = UnregisterScriptClass;
   o->scriptApi.UnregisterScriptTypeAlias = UnregisterScriptTypeAlias;
   o->scriptApi.UnregisterScriptArrayType = UnregisterScriptArray;
   o->scriptApi.OnError = OnScriptError;
   o->scriptApi.SetCOMObjectOverride = SetCOMObjectOverride;
   o->scriptApi.GetClassDef = GetClassDef;

   o->loggingApi.version = 1;
   o->loggingApi.Log = PluginLog;

   o->mediaApi.version = 1;
   o->mediaApi.Open = MediaOpen;
   o->mediaApi.GetInfo = MediaGetInfo;
   o->mediaApi.Read = MediaRead;
   o->mediaApi.Seek = MediaSeek;
   o->mediaApi.SetVideoFrameSize = MediaSetVideoFrameSize;
   o->mediaApi.ReleaseFrame = MediaReleaseFrame;
   o->mediaApi.GetFramePixels = MediaGetFramePixels;
   o->mediaApi.Close = MediaClose;

   o->pagedUIApi.version = 1;
   o->pagedUIApi.RegisterSheet = RegisterSheet;
   o->pagedUIApi.UnregisterSheet = UnregisterSheet;
   o->pagedUIApi.RequestSheetRefresh = RequestSheetRefresh;
   o->avvio = std::chrono::steady_clock::now();

   o->manager = std::make_unique<MsgPI::MsgPluginManager>();
   const MsgPluginAPI& msgApi = o->manager->GetMsgAPI();

   o->vpxPlugin = o->manager->RegisterPlugin("vpx", "VPX", "TPS plugin host", "", "", "",
      [](const uint32_t, const MsgPluginAPI*) {}, []() {});
   o->vpxPlugin->Load(&msgApi);

   o->getVpxApiId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_MSG_GET_API);
   o->getMediaApiId = msgApi.GetMsgID(MEDIAPI_NAMESPACE, MEDIAPI_MSG_GET_API);
   o->getScriptApiId = msgApi.GetMsgID(SCRIPTPI_NAMESPACE, SCRIPTPI_MSG_GET_API);
   o->getLoggingApiId = msgApi.GetMsgID(LOGPI_NAMESPACE, LOGPI_MSG_GET_API);
   o->getPagedUIApiId = msgApi.GetMsgID(PAGEDUIPI_NAMESPACE, PAGEDUIPI_MSG_GET_API);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getVpxApiId, &OnGetVpxAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getMediaApiId, &OnGetMediaAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getScriptApiId, &OnGetScriptAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getLoggingApiId, &OnGetLoggingAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getPagedUIApiId, &OnGetPagedUIAPI, nullptr);

   // P1b: plugin copiati identici da VUPIICS/plugins/, con gli stessi id/nome/Load/Unload di plugin.cfg e della
   // make/CMakeLists_plugin_*.txt. FlexDMD per primo (come prima), poi quelli senza librerie esterne.
   o->flexdmdPlugin = o->manager->RegisterPlugin("FlexDMD", "FlexDMD", "A plugin to create DMD from script",
      "VPX dev team", "1.0", "https://github.com/vpinball/vpinball", &FlexDMDPluginLoad, &FlexDMDPluginUnload);
   o->flexdmdPlugin->Load(&msgApi);
   struct Voce { const char* id; const char* nome; const char* desc; const char* link; void (*load)(uint32_t, const MsgPluginAPI*); void (*unload)(); };
   static const Voce voci[] = {
      { "HelloScript", "Hello Script", "Show how to expose plugin to script", "https://github.com/vpinball/vpinball", &HelloScriptPluginLoad, &HelloScriptPluginUnload },
      { "HelloWorld", "Hello World", "Just a Hello World", "https://github.com/vpinball/vpinball", &HelloWorldPluginLoad, &HelloWorldPluginUnload },
      { "WMP", "WMP", "WMP audio support (bloodm, ag)", "https://github.com/vpinball/vpinball", &WMPPluginLoad, &WMPPluginUnload },
      { "UpscaleDMD", "DMD Upscaler", "Upscale DMD output either to a regular LCD/CRT display or a high res DMD", "", &UpscaleDMDPluginLoad, &UpscaleDMDPluginUnload },
      { "AlphaDMD", "AlphaDMD", "Render alphanumeric segment displays on a DMD", "", &AlphaDMDPluginLoad, &AlphaDMDPluginUnload },
      { "Nixie", "Nixie", "Renders layouts of score displays (DMD, segments, images) on ancillary windows", "https://github.com/vpinball/vpinball", &NixiePluginLoad, &NixiePluginUnload },
      { "PUP", "Pin Up Player", "Pin Up Player renderer", "", &PUPPluginLoad, &PUPPluginUnload },
      { "B2S", "B2S", "B2S renderer (Backglass Second Screen)", "", &B2SPluginLoad, &B2SPluginUnload },
   };
   for (const Voce& v : voci)
   {
      std::shared_ptr<MsgPI::MsgPlugin> pl = o->manager->RegisterPlugin(v.id, v.nome, v.desc, "VPX dev team", "1.0", v.link, v.load, v.unload);
      pl->Load(&msgApi);
      o->plugins.push_back(pl);
   }

   // D1c6: ResURIResolver del Player (player.cpp:125): legge il DMD di default (DefaultDmdUri) dai sorgenti pubblicati
   // dai plugin (FlexDMD) con i messaggi del ControllerPlugin, esattamente come VUPIICS.
   o->resolver = std::make_unique<PinballPlugin::ResURIResolver>(msgApi, o->vpxPlugin->m_endpointId, true, true, true);

   // D1c5: OnGameStart (player.cpp:1040 -> VPXPluginAPIImpl::OnGameStart, VPXPluginAPIImpl.cpp:548)
   const unsigned int onStartId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_EVT_ON_GAME_START);
   msgApi.BroadcastMsg(o->vpxPlugin->m_endpointId, onStartId, nullptr);
   msgApi.ReleaseMsgID(onStartId);
}

extern "C" void *plugin_ospite_crea(const char* classe)
{
   if (classe == nullptr)
      return nullptr;
   assicura_ospite(); // il plugin deve essere caricato prima di creare i suoi oggetti
   if (g_ospite == nullptr)
      return nullptr;
   // Stesso comportamento di VPXPluginAPIImpl::CreateCOMPluginObject (VPXPluginAPIImpl.cpp:510-540)
   const std::string className(lowerCase(classe));
   const auto& overrideEntry = g_ospite->comOverrides.find(className);
   if (overrideEntry == g_ospite->comOverrides.end())
      return nullptr;
   const ScriptClassDef* const classDef = overrideEntry->second;
   if (classDef->CreateObject == nullptr)
      return nullptr;
   void* const pScriptObject = classDef->CreateObject();
   if (pScriptObject == nullptr)
      return nullptr;
   DynamicDispatch* const dd = new DynamicDispatch(&g_ospite->typeLibrary, classDef, pScriptObject);
   PSC_RELEASE(classDef, pScriptObject);
   return dd;
}

extern "C" void plugin_ospite_rilascia(void* oggetto)
{
   if (oggetto != nullptr)
      static_cast<DynamicDispatch*>(oggetto)->Release();
}

extern "C" void plugin_ospite_processa(void)
{
   if (g_ospite != nullptr && g_ospite->manager)
      g_ospite->manager->ProcessAsyncCallbacks();
}

extern "C" void plugin_ospite_imposta_tavolo(const char* percorso)
{
   if (g_ospite == nullptr)
      return; // l'ospite non è ancora partito: nessun plugin chiederà GetTableInfo
   g_ospite->percorsoTavolo = (percorso != nullptr) ? percorso : "";
}

extern "C" int plugin_ospite_dmd(int* larghezza, int* altezza, int* formato, unsigned int* frame_id, const void** dati, int* bytes)
{
   if (g_ospite == nullptr || !g_ospite->resolver)
      return 0;
   const PinballPlugin::ResURIResolver::DisplayState dmd = g_ospite->resolver->GetDisplayState(PinballPlugin::ResURIResolver::DefaultDmdUri);
   if (dmd.source == nullptr || dmd.state.frame == nullptr || dmd.source->width == 0 || dmd.source->height == 0)
      return 0;
   int bpp = 4;
   if (dmd.source->frameFormat == CTLPI_DISPLAY_FORMAT_SRGB888)
      bpp = 3;
   else if (dmd.source->frameFormat == CTLPI_DISPLAY_FORMAT_SRGB565)
      bpp = 2;
   if (larghezza) *larghezza = (int)dmd.source->width;
   if (altezza) *altezza = (int)dmd.source->height;
   if (formato) *formato = (int)dmd.source->frameFormat;
   if (frame_id) *frame_id = dmd.state.frameId;
   if (dati) *dati = dmd.state.frame;
   if (bytes) *bytes = (int)dmd.source->width * (int)dmd.source->height * bpp;
   return 1;
}

extern "C" int plugin_ospite_ferma(void)
{
   if (g_ospite == nullptr)
      return 0;
   if (g_usi > 0)
      --g_usi;
   if (g_usi > 0)
      return 0;
   Ospite* const o = g_ospite;
   const MsgPluginAPI& msgApi = o->manager->GetMsgAPI();
   // D1c5: OnGameEnd prima di scaricare i plugin (player.cpp:1142 OnGameEnd, player.cpp:1523 UnloadPlugins)
   const unsigned int onEndId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_EVT_ON_GAME_END);
   msgApi.BroadcastMsg(o->vpxPlugin->m_endpointId, onEndId, nullptr);
   msgApi.ReleaseMsgID(onEndId);
   o->resolver.reset();
   // P1b: gli altri plugin in ordine inverso di carico, poi FlexDMD
   for (auto it = o->plugins.rbegin(); it != o->plugins.rend(); ++it)
      if (*it && (*it)->IsLoaded())
         o->manager->UnloadPlugin(**it);
   o->plugins.clear();
   if (o->flexdmdPlugin && o->flexdmdPlugin->IsLoaded())
      o->manager->UnloadPlugin(*o->flexdmdPlugin);
   msgApi.UnsubscribeMsg(o->getVpxApiId, &OnGetVpxAPI, nullptr);
   msgApi.ReleaseMsgID(o->getVpxApiId);
   msgApi.UnsubscribeMsg(o->getMediaApiId, &OnGetMediaAPI, nullptr);
   msgApi.ReleaseMsgID(o->getMediaApiId);
   msgApi.UnsubscribeMsg(o->getScriptApiId, &OnGetScriptAPI, nullptr);
   msgApi.ReleaseMsgID(o->getScriptApiId);
   msgApi.UnsubscribeMsg(o->getLoggingApiId, &OnGetLoggingAPI, nullptr);
   msgApi.ReleaseMsgID(o->getLoggingApiId);
   msgApi.UnsubscribeMsg(o->getPagedUIApiId, &OnGetPagedUIAPI, nullptr);
   msgApi.ReleaseMsgID(o->getPagedUIApiId);
   g_ospite = nullptr;
   delete o;
   return 1;
}
