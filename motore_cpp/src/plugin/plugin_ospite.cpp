// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - plugin host (D1c1): the part of VUPIICS VPXPluginAPIImpl that lets FlexDMD (copied
// unchanged) start: MsgPluginManager, a «vpx» endpoint answering the GET_API messages (VPX: GetVpxInfo only,
// Media: nullptr, Scriptable: DynamicTypeLibrary) and FlexDMDPluginLoad. The Scriptable functions mirror
// VUPIICS src/core/VPXPluginAPIImpl.cpp lines 385-480 (same calls, same lowerCase map of COM overrides).
// Our own code, GPL-3.0-or-later.
#include "core/stdafx.h"

#include "plugin_ospite.h"

#include "plugins/MsgPlugin.h"
#include "plugins/MsgPluginManager.h"
#include "plugins/ScriptablePlugin.h"
#include "plugins/VPXPlugin.h"
#include "plugins/MediaPlugin.h"
#include "core/DynamicScript.h"
#include "plugins/ResURIResolver.h"

#include <cstdio>
#include <map>
#include <memory>
#include <string>

extern "C" void MSGPIAPI FlexDMDPluginLoad(const uint32_t sessionId, const MsgPluginAPI* api);
extern "C" void MSGPIAPI FlexDMDPluginUnload();

namespace {

struct Ospite {
   std::unique_ptr<MsgPI::MsgPluginManager> manager;
   std::shared_ptr<MsgPI::MsgPlugin> vpxPlugin;
   std::shared_ptr<MsgPI::MsgPlugin> flexdmdPlugin;
   unsigned int getVpxApiId = 0, getMediaApiId = 0, getScriptApiId = 0;
   DynamicTypeLibrary typeLibrary;
   VPXPluginAPI vpxApi {};
   ScriptablePluginAPI scriptApi {};
   std::map<std::string, const ScriptClassDef*> comOverrides;
   std::unique_ptr<PinballPlugin::ResURIResolver> resolver;
   unsigned int classi = 0;
};

Ospite* g_ospite = nullptr;
int g_usi = 0; // quanti MotoreVPX hanno avviato l'ospite (l'ospite si smonta quando torna a 0)

// --- VPX API: FlexDMD only calls GetVpxInfo (resources/AssetManager.cpp:270, mobile branch) ---
void MSGPIAPI GetVpxInfo(VPXInfo* info)
{
   static const char* const cartella = "";
   if (info)
   {
      info->path = cartella;
      info->prefPath = cartella;
   }
}

void MSGPIAPI OnGetVpxAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<VPXPluginAPI**>(msgData) = &g_ospite->vpxApi;
}

void MSGPIAPI OnGetMediaAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<MediaAPI**>(msgData) = nullptr; // FlexDMD: nullptr -> black video (actors/Video.cpp 29-37)
}

void MSGPIAPI OnGetScriptAPI(const unsigned int, void*, void* msgData)
{
   *static_cast<ScriptablePluginAPI**>(msgData) = &g_ospite->scriptApi;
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

   o->vpxApi.version = 1;
   o->vpxApi.GetVpxInfo = GetVpxInfo;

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

   o->manager = std::make_unique<MsgPI::MsgPluginManager>();
   const MsgPluginAPI& msgApi = o->manager->GetMsgAPI();

   o->vpxPlugin = o->manager->RegisterPlugin("vpx", "VPX", "TPS plugin host", "", "", "",
      [](const uint32_t, const MsgPluginAPI*) {}, []() {});
   o->vpxPlugin->Load(&msgApi);

   o->getVpxApiId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_MSG_GET_API);
   o->getMediaApiId = msgApi.GetMsgID(MEDIAPI_NAMESPACE, MEDIAPI_MSG_GET_API);
   o->getScriptApiId = msgApi.GetMsgID(SCRIPTPI_NAMESPACE, SCRIPTPI_MSG_GET_API);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getVpxApiId, &OnGetVpxAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getMediaApiId, &OnGetMediaAPI, nullptr);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->getScriptApiId, &OnGetScriptAPI, nullptr);

   o->flexdmdPlugin = o->manager->RegisterPlugin("FlexDMD", "FlexDMD", "FlexDMD", "", "", "", &FlexDMDPluginLoad, &FlexDMDPluginUnload);
   o->flexdmdPlugin->Load(&msgApi);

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
   if (o->flexdmdPlugin && o->flexdmdPlugin->IsLoaded())
      o->manager->UnloadPlugin(*o->flexdmdPlugin);
   msgApi.UnsubscribeMsg(o->getVpxApiId, &OnGetVpxAPI, nullptr);
   msgApi.ReleaseMsgID(o->getVpxApiId);
   msgApi.UnsubscribeMsg(o->getMediaApiId, &OnGetMediaAPI, nullptr);
   msgApi.ReleaseMsgID(o->getMediaApiId);
   msgApi.UnsubscribeMsg(o->getScriptApiId, &OnGetScriptAPI, nullptr);
   msgApi.ReleaseMsgID(o->getScriptApiId);
   g_ospite = nullptr;
   delete o;
   return 1;
}
