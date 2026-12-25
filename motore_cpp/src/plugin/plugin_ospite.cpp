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
#include <cmath>
#include <dlfcn.h>
#include <filesystem>
#include <deque>
#include <cfloat>
#include <cstring>
#include <algorithm>
#include <map>
#include <memory>
#include <string>
#include <vector>

// Q2 (18/12/2026): decodifica delle immagini per VPXPluginAPI::CreateTexture. VPX decodifica con stb_image il JPEG e con
// FreeImage il PNG (src/renderer/Texture.cpp 121-170, BaseTexture::CreateFromData); TPS non ha FreeImage e usa stb_image
// per entrambi (pubblico dominio, lo stesso che VUPIICS usa per il JPEG: VUPIICS/third-party/include/stb_image.h,
// copiato identico in src/plugin/stb_image.h).
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"


namespace {

// P1e-d: caricatore di librerie dei plugin (VUPIICS: SDLModuleLoader in player.cpp; qui dlopen/dlsym)
class LoaderDl final : public MsgPI::MsgModuleLoader
{
public:
   void* Link(const std::string& directory, const std::string& file) override
   {
      const std::string path = (std::filesystem::path(directory) / file).string();
      void* m = dlopen(path.c_str(), RTLD_NOW | RTLD_LOCAL);
      if (m == nullptr)
         fprintf(stderr, "[vpx] dlopen %s: %s\n", path.c_str(), dlerror());
      return m;
   }
   void Unlink(void* dynamicModule) override
   {
      // P1e-d: la libreria resta caricata (non dlclose): oggetti dei plugin possono essere ancora vivi nel ponte
      // dello script quando l'ospite si ferma/riparte (prima erano dentro libpinball_vpx, mai scaricati); dlopen
      // sulla stessa libreria restituisce lo stesso handle.
      (void)dynamicModule;
   }
   void* GetFunction(void* dynamicModule, const std::string& functionName) override
   {
      return dynamicModule != nullptr ? dlsym(dynamicModule, functionName.c_str()) : nullptr;
   }
};

struct Ospite {
   std::unique_ptr<MsgPI::MsgPluginManager> manager;
   std::shared_ptr<MsgPI::MsgPlugin> vpxPlugin;
   unsigned int getVpxApiId = 0, getMediaApiId = 0, getScriptApiId = 0, getLoggingApiId = 0;
   unsigned int getPagedUIApiId = 0;
   DynamicTypeLibrary typeLibrary;
   VPXPluginAPI vpxApi {};
   ScriptablePluginAPI scriptApi {};
   LoggingPluginAPI loggingApi {};
   MediaAPI mediaApi {}; // P1c: come VUPIICS; senza FFmpeg le funzioni rispondono «non disponibile»
   PagedUIPluginAPI pagedUIApi {}; // P1c: registro delle pagine, nessuna finestra
   std::map<unsigned int, std::map<std::string, std::string>> pagine; // endpoint -> (id -> nome)
   double tempoGioco = 0.0; // E14b: secondi di gioco (VUPIICS g_pplayer->m_time_sec), non l'orologio del PC
   std::map<std::string, const ScriptClassDef*> comOverrides;
   std::unique_ptr<PinballPlugin::ResURIResolver> resolver;
   unsigned int classi = 0;
   // Q2 (18/12/2026): renderer ancillari dei plugin per finestra, come VUPIICS Player::m_ancillaryWndRenderers
   // (src/core/player.h 351); riempiti da OnAuxRendererChanged (player.cpp 2941-2981).
   unsigned int getAuxRendererId = 0, onAuxRendererChgId = 0;
   std::vector<AncillaryRendererDef> renderAncillari[VPXWindowId::VPXWINDOW_Topper + 1];
};

Ospite* g_ospite = nullptr;
static std::string g_percorsoTavolo; // P1e-b: vale anche prima che l'ospite parta (GetTableInfo)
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
   if (g_percorsoTavolo.empty())
   {
      memset(info, 0, sizeof(VPXTableInfo));
      return;
   }
   info->path = g_percorsoTavolo.c_str();
   static std::string s_detto;
   if (s_detto != g_percorsoTavolo) // Q2: si stampa solo quando cambia (una riga, serve a capire quale file vede B2S)
   {
      s_detto = g_percorsoTavolo;
      fprintf(stderr, "[vpx] GetTableInfo: path=%s\n", s_detto.c_str());
   }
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

// --- Game state: come VPXPluginAPIImpl::GetGameTime (VPXPluginAPIImpl.cpp 207: g_pplayer->m_time_sec, secondi di
// gioco della fisica, non l'orologio del PC). E14b (20/12/2026): il tempo lo dà la fisica a ogni ms di gioco ---
double MSGPIAPI GetGameTime()
{
   if (g_ospite == nullptr)
      return 0.0;
   return g_ospite->tempoGioco;
}

// --- Rendering: P1c, texture in memoria (come BaseTexture, ma senza GPU: dati consultabili dal C++) ---
// H1 (19/12/2026): identità e versione della texture per la memoria del disegno del backglass: se una sequenza di
// DrawImage riceve le stesse texture (stesso id e stessa versione) con gli stessi argomenti, l'immagine che ne esce è
// identica a quella del fotogramma prima e non serve ridisegnarla.
static uint64_t g_id_texture = 0;

struct NostraTexture
{
   VPXTextureInfo info {};
   std::vector<uint8_t> dati;
   // Q2: la stessa immagine in RGBA8 (riga 0 in alto, come BaseTexture di VPX: Texture.cpp 372-415 «flipping upside
   // down») per il disegno su CPU, e la catena di mip (RGBA8) che serve al filtro SF_TRILINEAR predefinito di
   // tex_base_color (Shader.cpp 319). Si rifanno quando la texture cambia (UpdateTexture).
   std::vector<uint8_t> rgba;
   std::vector<std::vector<uint8_t>> mip; // mip[0] = rgba
   bool rgba_pronta = false;
   bool mip_pronte = false;
   uint64_t id = 0;       // H1: identificatore unico della texture (mai riusato)
   uint64_t versione = 0; // H1: cresce a ogni UpdateTexture (i pixel sono cambiati)
};

static void azzera_immagini(NostraTexture* tex)
{
   tex->rgba.clear();
   tex->mip.clear();
   tex->rgba_pronta = false;
   tex->mip_pronte = false;
}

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
   // Q2: come VPXPluginAPIImpl::CreateTexture (src/core/VPXPluginAPIImpl.cpp 293-302): decodifica l'immagine codificata
   // (i .directb2s di B2S portano le immagini in base64 dentro il file: B2SDataModel.cpp 80-103 le dà qui come PNG).
   // VPX usa stb_image per il JPEG e FreeImage per il PNG/TGA/BMP/EXR (Texture.cpp 121-170); qui stb_image per tutti
   // (PNG, JPEG, BMP, GIF, TGA, PSD, HDR, PIC, PNM): i PNG a 8 bit e i JPEG escono identici (RGBA a 8 bit).
   if (rawData == nullptr || size <= 0)
      return nullptr;
   int w = 0, h = 0, canali = 0;
   stbi_uc* const pixel = stbi_load_from_memory(rawData, size, &w, &h, &canali, 4);
   if (pixel == nullptr || w <= 0 || h <= 0)
   {
      static bool avvisato = false;
      if (!avvisato)
      {
         avvisato = true;
         fprintf(stderr, "[vpx] CreateTexture: immagine non decodificabile (%s): %d byte\n", stbi_failure_reason() ? stbi_failure_reason() : "?", size);
      }
      if (pixel != nullptr)
         stbi_image_free(pixel);
      return nullptr;
   }
   NostraTexture* const tex = new NostraTexture();
   tex->id = ++g_id_texture;
   tex->versione = 1;
   const size_t n = (size_t)w * (size_t)h * 4;
   tex->dati.assign(pixel, pixel + n);
   stbi_image_free(pixel);
   tex->info.width = (unsigned int)w;
   tex->info.height = (unsigned int)h;
   tex->info.format = VPXTEXFMT_sRGBA8;
   tex->info.data = tex->dati.data();
   return tex;
}
void MSGPIAPI UpdateTexture(VPXTexture* texture, int width, int height, VPXTextureFormat format, const void* image)
{
   if (texture == nullptr || width <= 0 || height <= 0 || image == nullptr)
      return;
   NostraTexture* tex = static_cast<NostraTexture*>(*texture);
   if (tex == nullptr)
   {
      tex = new NostraTexture();
      tex->id = ++g_id_texture;
      *texture = tex;
   }
   tex->versione++;
   const size_t n = (size_t)width * (size_t)height * (size_t)byte_per_pixel(format);
   tex->dati.resize(n);
   memcpy(tex->dati.data(), image, n);
   tex->info.width = (unsigned int)width;
   tex->info.height = (unsigned int)height;
   tex->info.format = format;
   tex->info.data = tex->dati.data();
   azzera_immagini(tex);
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

// --- Q2 (18/12/2026): renderer ancillari dei plugin (B2S) disegnati su CPU in un'immagine RGBA8 ---
// VPX disegna la finestra Backglass (omodale EMBEDDED dentro il tavolo in Play2D) chiamando il Render del plugin con
// un VPXRenderContext2D (Renderer::RenderAncillaryWindow, src/renderer/Renderer.cpp 2239-2330; contesto:
// GetAncillaryRenderContext 2223-2236). TPS non ha GPU nel motore: lo stesso contesto disegna in un'immagine RGBA8
// della misura chiesta, che il gioco mette nel riquadro schermo.backglass della cottura. Le funzioni del contesto
// sono tradotte una per una da Renderer::DrawImage (Renderer.cpp 1598-1652).

// H1 (19/12/2026): una chiamata DrawImage messa in fila dal renderer durante il suo Render. Il disegno vero
// (raster su CPU) si fa dopo, una volta sola, e solo se la fila di questo fotogramma è diversa da quella del
// fotogramma prima (stessi argomenti, stesse texture e stesse versioni): due file uguali danno la stessa immagine.
struct ChiamataImmagine
{
   NostraTexture* tex = nullptr;
   uint64_t texId = 0, texVersione = 0;
   float tintR = 0, tintG = 0, tintB = 0, alpha = 0;
   float texX = 0, texY = 0, texW = 0, texH = 0;
   float pivotX = 0, pivotY = 0, rotation = 0;
   float srcX = 0, srcY = 0, srcW = 0, srcH = 0;
   bool uguale(const ChiamataImmagine& o) const
   {
      return texId == o.texId && texVersione == o.texVersione && tintR == o.tintR && tintG == o.tintG && tintB == o.tintB
         && alpha == o.alpha && texX == o.texX && texY == o.texY && texW == o.texW && texH == o.texH
         && pivotX == o.pivotX && pivotY == o.pivotY && rotation == o.rotation && srcX == o.srcX && srcY == o.srcY
         && srcW == o.srcW && srcH == o.srcH;
   }
};

struct DisegnoCPU
{
   VPXRenderContext2D ctx {};
   int larghezza = 0, altezza = 0;
   std::vector<uint8_t> pixel; // RGBA8, riga 0 in alto, alfa NON premoltiplicato
   // Renderer.cpp 1585-1592 (AddAncillaryContent): area usata dal disegno, in parti 0..1 dell'uscita
   float limiti[4] = { FLT_MAX, FLT_MAX, -FLT_MAX, -FLT_MAX };
   int chiamate = 0; // quante volte il renderer ha chiamato DrawImage (diagnostica)
   int dipinti = 0; // pixel fusi nell'immagine (diagnostica)
   std::vector<ChiamataImmagine> registro; // H1: le chiamate DrawImage di questo fotogramma
};

// Riga 0 in alto: i byte per pixel della texture come VPX li dà all'indice del contesto (VPXTextureFormat,
// plugins/VPXPlugin.h 52-58). BW32F = un float di luminanza (0..1), sRGB8 = 3 byte, sRGBA8 = 4 byte, sRGB565 = 16 bit
// (5-6-5, come BaseTexture::Convert in Sampler.cpp 640-646 e DmdVista.gd 110-120).
static bool prepara_rgba(NostraTexture* const tex)
{
   if (tex->rgba_pronta)
      return !tex->rgba.empty();
   const size_t n = (size_t)tex->info.width * (size_t)tex->info.height;
   if (n == 0)
      return false;
   const std::vector<uint8_t>& d = tex->dati;
   tex->rgba.assign(n * 4, 255);
   bool ok = true;
   switch (tex->info.format)
   {
   case VPXTEXFMT_sRGBA8:
      if (d.size() < n * 4)
         ok = false;
      else
         memcpy(tex->rgba.data(), d.data(), n * 4);
      break;
   case VPXTEXFMT_sRGB8:
      if (d.size() < n * 3)
         ok = false;
      else
         for (size_t i = 0; i < n; i++)
         {
            tex->rgba[i * 4 + 0] = d[i * 3 + 0];
            tex->rgba[i * 4 + 1] = d[i * 3 + 1];
            tex->rgba[i * 4 + 2] = d[i * 3 + 2];
            tex->rgba[i * 4 + 3] = 255;
         }
      break;
   case VPXTEXFMT_sRGB565:
      if (d.size() < n * 2)
         ok = false;
      else
         for (size_t i = 0; i < n; i++)
         {
            const unsigned int v = (unsigned int)d[i * 2] | ((unsigned int)d[i * 2 + 1] << 8);
            tex->rgba[i * 4 + 0] = (uint8_t)((((v >> 11) & 0x1F) * 255) / 31);
            tex->rgba[i * 4 + 1] = (uint8_t)((((v >> 5) & 0x3F) * 255) / 63);
            tex->rgba[i * 4 + 2] = (uint8_t)(((v & 0x1F) * 255) / 31);
            tex->rgba[i * 4 + 3] = 255;
         }
      break;
   case VPXTEXFMT_BW32F:
      if (d.size() < n * 4)
         ok = false;
      else
         for (size_t i = 0; i < n; i++)
         {
            float lum = 0.f;
            memcpy(&lum, d.data() + i * 4, 4);
            const uint8_t g = (uint8_t)std::lround(std::min(1.f, std::max(0.f, lum)) * 255.f);
            tex->rgba[i * 4 + 0] = g;
            tex->rgba[i * 4 + 1] = g;
            tex->rgba[i * 4 + 2] = g;
            tex->rgba[i * 4 + 3] = 255;
         }
      break;
   default:
      ok = false;
      break;
   }
   if (!ok)
      tex->rgba.clear();
   tex->rgba_pronta = true;
   return ok;
}

// Catena di mip in RGBA8 (media 2x2 dei texel, come glGenerateMipmap di Sampler.cpp 688): il filtro predefinito di
// tex_base_color in Renderer::DrawImage è SF_TRILINEAR (Shader.cpp 319), quindi quando il backglass è rimpicciolito
// (1920x1080 in un riquadro di 240x133) si campiona fra due livelli di mip invece di saltare i texel.
static void prepara_mip(NostraTexture* const tex)
{
   if (tex->mip_pronte)
      return;
   tex->mip.clear();
   if (!prepara_rgba(tex))
   {
      tex->mip_pronte = true;
      return;
   }
   int w = (int)tex->info.width, h = (int)tex->info.height;
   tex->mip.push_back(tex->rgba);
   while (w > 1 || h > 1)
   {
      const int nw = std::max(1, w / 2), nh = std::max(1, h / 2);
      const std::vector<uint8_t>& src = tex->mip.back();
      // Q2 (18/12/2026): la somma va in int, non in uint8_t: con uint8_t 4x255 andava in overflow (1020 -> 252, /4 = 63)
      // e ogni livello di mip usciva nero e semitrasparente (il backglass reso veniva quasi nero, alfa max 63).
      std::vector<uint32_t> somma((size_t)nw * (size_t)nh * 4, 0);
      std::vector<uint8_t> dst((size_t)nw * (size_t)nh * 4, 0);
      // media di tutti i texel di origine che cadono nel texel di destinazione (2x2, o 2x1 / 1x2 in coda se dispari)
      for (int y = 0; y < h; y++)
         for (int x = 0; x < w; x++)
         {
            const int dx = std::min(nw - 1, x / 2), dy = std::min(nh - 1, y / 2);
            const size_t o = ((size_t)dy * (size_t)nw + (size_t)dx) * 4;
            const uint8_t* const p = &src[((size_t)y * (size_t)w + (size_t)x) * 4];
            for (int c = 0; c < 4; c++)
               somma[o + c] += p[c];
         }
      // quante sorgenti per texel (2 in una dimensione, 1 se quella dimensione è già a 1)
      const int cx = w > 1 ? 2 : 1, cy = h > 1 ? 2 : 1;
      const int div = cx * cy;
      for (size_t i = 0; i < dst.size(); i++)
         dst[i] = (uint8_t)((somma[i] + (uint32_t)div / 2) / (uint32_t)div);
      tex->mip.push_back(std::move(dst));
      w = nw;
      h = nh;
   }
   tex->mip_pronte = true;
}

// Un campione bilineare (o per punto) di un livello di mip: fx,fy in texel del livello, con i centri a i+0,5;
// indirizzi limitati al bordo (SA_CLAMP, Shader.cpp 319). Esce rgba in 0..1.
static inline void campiona_livello(const std::vector<uint8_t>& px, const int w, const int h, const float fx, const float fy,
   const bool per_punto, float out[4])
{
   if (per_punto)
   {
      const int ix = std::min(w - 1, std::max(0, (int)floorf(fx)));
      const int iy = std::min(h - 1, std::max(0, (int)floorf(fy)));
      const uint8_t* const p = &px[((size_t)iy * (size_t)w + (size_t)ix) * 4];
      for (int c = 0; c < 4; c++)
         out[c] = p[c] * (1.f / 255.f);
      return;
   }
   const float x0 = fx - 0.5f, y0 = fy - 0.5f;
   const float fxo = floorf(x0), fyo = floorf(y0);
   const int ix = (int)fxo, iy = (int)fyo;
   const float tx = x0 - fxo, ty = y0 - fyo;
   const int xa = std::min(w - 1, std::max(0, ix)), xb = std::min(w - 1, std::max(0, ix + 1));
   const int ya = std::min(h - 1, std::max(0, iy)), yb = std::min(h - 1, std::max(0, iy + 1));
   const uint8_t* const p00 = &px[((size_t)ya * (size_t)w + (size_t)xa) * 4];
   const uint8_t* const p10 = &px[((size_t)ya * (size_t)w + (size_t)xb) * 4];
   const uint8_t* const p01 = &px[((size_t)yb * (size_t)w + (size_t)xa) * 4];
   const uint8_t* const p11 = &px[((size_t)yb * (size_t)w + (size_t)xb) * 4];
   for (int c = 0; c < 4; c++)
   {
      const float a = p00[c] + (p10[c] - p00[c]) * tx;
      const float b = p01[c] + (p11[c] - p01[c]) * tx;
      out[c] = (a + (b - a) * ty) * (1.f / 255.f);
   }
}

// Fusione alfa normale dello stato di render di Renderer::DrawImage (Renderer.cpp 1608-1613: RS_FALSE per la Z,
// SRCBLEND = SRC_ALPHA, DESTBLEND = INVSRC_ALPHA, BLENDOP = BLENDOP_ADD) in uno spazio a 8 bit non premoltiplicato:
//   rgb = rgb_sorgente · alfa + rgb_sotto · (1 - alfa)      (identico a VPX)
//   alfa = alfa_sorgente + alfa_sotto · (1 - alfa_sorgente) ("over": in VPX l'alfa del bersaglio non serve a
//     mostrare l'immagine, qui sì, perché il riquadro viene fuso sopra il tavolo; un backglass opaco resta opaco
//     anche dove un bulbo a mezza luce è disegnato sopra)
static inline void fondi(uint8_t* const dst, const float r, const float g, const float b, const float a)
{
   if (a <= 0.f)
      return;
   const float inv = 1.f - a;
   const float v[4] = { r * a + (dst[0] * (1.f / 255.f)) * inv, g * a + (dst[1] * (1.f / 255.f)) * inv,
      b * a + (dst[2] * (1.f / 255.f)) * inv, a + (dst[3] * (1.f / 255.f)) * inv };
   for (int c = 0; c < 4; c++)
      dst[c] = (uint8_t)std::lround(std::min(1.f, std::max(0.f, v[c])) * 255.f);
}

struct Vertice
{
   float x, y; // pixel dell'immagine di uscita (riga 0 in alto)
   float u, v; // texel della texture (riga 0 in alto)
};

// Un triangolo del quad, con i gradienti di u,v costanti (la trasformazione di DrawImage è affine: nessuna
// prospettiva). Test a centro pixel come la GPU; campionamento per punto o trilineare come il filtro di VPX.
static void triangolo(DisegnoCPU* const d, NostraTexture* const tex, const Vertice& a, const Vertice& b, const Vertice& c,
   const float tr, const float tg, const float tb, const float alfa, const bool per_punto)
{
   const Vertice* p0 = &a;
   const Vertice* p1 = &b;
   const Vertice* p2 = &c;
   float det = (p1->y - p2->y) * (p0->x - p2->x) + (p2->x - p1->x) * (p0->y - p2->y);
   if (det == 0.f)
      return;
   if (det < 0.f)
   {
      std::swap(p1, p2);
      det = -det;
   }
   const float inv = 1.f / det;
   // λ0 = ((p1.y - p2.y)(x - p2.x) + (p2.x - p1.x)(y - p2.y)) / det, e così per gli altri due
   const float l0x = (p1->y - p2->y) * inv, l0y = (p2->x - p1->x) * inv;
   const float l1x = (p2->y - p0->y) * inv, l1y = (p0->x - p2->x) * inv;
   const float l2x = (p0->y - p1->y) * inv, l2y = (p1->x - p0->x) * inv;
   // costanti: λ0 e λ1 valgono 0 nel vertice p2, λ2 vale 1 in p2 (λ0+λ1+λ2 = 1 ovunque: e' questo il +1 che mancava)
   const float c0 = -l0x * p2->x - l0y * p2->y, c1 = -l1x * p2->x - l1y * p2->y;
   const float c2 = 1.f - l2x * p2->x - l2y * p2->y;
   // livelli di mip (GPU: log2 del numero di texel per pixel; qui i gradienti sono costanti su tutto il triangolo)
   const float dudx = l0x * p0->u + l1x * p1->u + l2x * p2->u, dudy = l0y * p0->u + l1y * p1->u + l2y * p2->u;
   const float dvdx = l0x * p0->v + l1x * p1->v + l2x * p2->v, dvdy = l0y * p0->v + l1y * p1->v + l2y * p2->v;
   float lod = 0.f;
   int liv0 = 0, liv1 = 0;
   float fraz = 0.f;
   const float bw = (float)tex->info.width, bh = (float)tex->info.height;
   if (!per_punto)
   {
      prepara_mip(tex);
      const float m = std::max(std::max(fabsf(dudx), fabsf(dudy)), std::max(fabsf(dvdx), fabsf(dvdy)));
      lod = m > 0.f ? log2f(m) : 0.f;
      const int ultimo = (int)tex->mip.size() - 1;
      const float l = std::min((float)ultimo, std::max(0.f, lod));
      liv0 = (int)floorf(l);
      liv1 = std::min(ultimo, liv0 + 1);
      fraz = l - (float)liv0;
   }
   const int x0 = std::max(0, (int)floorf(std::min(p0->x, std::min(p1->x, p2->x))));
   const int y0 = std::max(0, (int)floorf(std::min(p0->y, std::min(p1->y, p2->y))));
   const int x1 = std::min(d->larghezza - 1, (int)ceilf(std::max(p0->x, std::max(p1->x, p2->x))));
   const int y1 = std::min(d->altezza - 1, (int)ceilf(std::max(p0->y, std::max(p1->y, p2->y))));
   for (int y = y0; y <= y1; y++)
      for (int x = x0; x <= x1; x++)
      {
         const float px = x + 0.5f, py = y + 0.5f;
         const float w0 = l0x * px + l0y * py + c0;
         const float w1 = l1x * px + l1y * py + c1;
         const float w2 = l2x * px + l2y * py + c2;
         if (w0 < 0.f || w1 < 0.f || w2 < 0.f)
            continue;
         const float u = w0 * p0->u + w1 * p1->u + w2 * p2->u;
         const float v = w0 * p0->v + w1 * p1->v + w2 * p2->v;
         float c[4];
         if (per_punto)
            campiona_livello(tex->rgba, (int)tex->info.width, (int)tex->info.height, u, v, true, c);
         else
         {
            const int w0m = std::max(1, (int)tex->info.width >> liv0), h0m = std::max(1, (int)tex->info.height >> liv0);
            const int w1m = std::max(1, (int)tex->info.width >> liv1), h1m = std::max(1, (int)tex->info.height >> liv1);
            float c0v[4], c1v[4];
            campiona_livello(tex->mip[liv0], w0m, h0m, u * ((float)w0m / bw), v * ((float)h0m / bh), false, c0v);
            if (liv1 == liv0 || fraz <= 0.f)
               for (int k = 0; k < 4; k++)
                  c[k] = c0v[k];
            else
            {
               campiona_livello(tex->mip[liv1], w1m, h1m, u * ((float)w1m / bw), v * ((float)h1m / bh), false, c1v);
               for (int k = 0; k < 4; k++)
                  c[k] = c0v[k] + (c1v[k] - c0v[k]) * fraz;
            }
         }
         // BasicShader.glfx 686-691: color = staticColor_Alpha * texture(tex_base_color, tex0)
         const float al = c[3] * alfa;
         if (al <= 0.f)
            continue;
         d->dipinti++;
         fondi(&d->pixel[((size_t)y * (size_t)d->larghezza + (size_t)x) * 4], c[0] * tr, c[1] * tg, c[2] * tb, al);
      }
}

// Renderer::DrawImage (src/renderer/Renderer.cpp 1598-1652), prima parte: la chiamata del renderer si mette in
// fila con tutti i suoi argomenti; il disegno vero lo fa `disegna_immagine_ora` dopo, solo se la fila è cambiata.
static void MSGPIAPI DisegnaImmagine(VPXRenderContext2D* const ctx, const VPXTexture texture, const float tintR, const float tintG,
   const float tintB, const float alpha, const float texX, const float texY, const float texW, const float texH, const float pivotX,
   const float pivotY, const float rotation, const float srcX, const float srcY, const float srcW, const float srcH)
{
   if (ctx == nullptr || ctx->rendererData == nullptr)
      return;
   DisegnoCPU* const d = static_cast<DisegnoCPU*>(ctx->rendererData);
   d->chiamate++;
   NostraTexture* const tex = static_cast<NostraTexture*>(texture);
   ChiamataImmagine c;
   c.tex = tex;
   if (tex != nullptr)
   {
      c.texId = tex->id;
      c.texVersione = tex->versione;
   }
   c.tintR = tintR; c.tintG = tintG; c.tintB = tintB; c.alpha = alpha;
   c.texX = texX; c.texY = texY; c.texW = texW; c.texH = texH;
   c.pivotX = pivotX; c.pivotY = pivotY; c.rotation = rotation;
   c.srcX = srcX; c.srcY = srcY; c.srcW = srcW; c.srcH = srcH;
   d->registro.push_back(c);
   if (alpha <= 0.f) // Renderer.cpp 1601: fusione alfa, alfa 0 = non si vede
      return;
   // Renderer.cpp 1603 -> AddAncillaryContent (Renderer.cpp 1585-1592); la rotazione non entra, come in VPX
   if (ctx->srcWidth > 0.f && ctx->srcHeight > 0.f)
   {
      d->limiti[0] = std::min(d->limiti[0], srcX / ctx->srcWidth);
      d->limiti[1] = std::min(d->limiti[1], srcY / ctx->srcHeight);
      d->limiti[2] = std::max(d->limiti[2], (srcX + srcW) / ctx->srcWidth);
      d->limiti[3] = std::max(d->limiti[3], (srcY + srcH) / ctx->srcHeight);
   }
}

// Renderer::DrawImage, seconda parte: il disegno su CPU di una chiamata messa in fila (stesso codice di prima).
static void disegna_immagine_ora(DisegnoCPU* const d, const ChiamataImmagine& c)
{
   VPXRenderContext2D* const ctx = &d->ctx;
   if (c.alpha <= 0.f)
      return;
   NostraTexture* const tex = c.tex;
   if (tex == nullptr || ctx->srcWidth <= 0.f || ctx->srcHeight <= 0.f || c.texW <= 0.f || c.texH <= 0.f)
      return;
   if (!prepara_rgba(tex))
      return;
   const float tw = (float)tex->info.width, th = (float)tex->info.height;
   const float tintR = c.tintR, tintG = c.tintG, tintB = c.tintB, alpha = c.alpha;
   const float texX = c.texX, texY = c.texY, texW = c.texW, texH = c.texH;
   const float pivotX = c.pivotX, pivotY = c.pivotY, rotation = c.rotation;
   const float srcX = c.srcX, srcY = c.srcY, srcW = c.srcW, srcH = c.srcH;

   // Renderer.cpp 1624-1627: rettangolo di destinazione in parti 0..1 dell'uscita
   const float vx1 = srcX / ctx->srcWidth;
   const float vy1 = srcY / ctx->srcHeight;
   const float vx2 = vx1 + srcW / ctx->srcWidth;
   const float vy2 = vy1 + srcH / ctx->srcHeight;

   // Renderer.cpp 1630-1643: i quattro vertici del quad. VPX chiama ty = 1 - texY/texH perché la sua v cresce
   // all'indietro, ma la texture in memoria ha la riga 0 in alto (Texture.cpp 372-415): il texel (texX, texY) è
   // l'angolo in alto a sinistra del quad, che è quello che B2S vuole (locX/locY dall'alto).
   Vertice q[4] = {
      { vx2, vy1, texX + texW, texY },        // alto-destra
      { vx2, vy2, texX + texW, texY + texH }, // basso-destra
      { vx1, vy1, texX, texY },               // alto-sinistra
      { vx1, vy2, texX, texY + texH }         // basso-sinistra
   };
   if (rotation != 0.f)
   {
      // Renderer.cpp 1635-1643: perno in coordinate della texture, rotazione in gradi; la matrice è
      // T(-p)·S(srcWidth,srcHeight)·RotZ·S(1/srcWidth,1/srcHeight)·T(p) (math/matrix.h 316-322 SetRotateZ e 759-771
      // MultiplyVector: x' = x·cos - y·sin, y' = x·sin + y·cos, y cresce in basso quindi positivo = orario sullo schermo)
      const float px = vx1 + (vx2 - vx1) * ((pivotX - texX) / texW);
      const float py = vy1 + (vy2 - vy1) * ((pivotY - texY) / texH);
      const float ang = rotation * (float)(M_PI / 180.0);
      const float cs = cosf(ang), sn = sinf(ang);
      const float sw = ctx->srcWidth, sh = ctx->srcHeight;
      for (Vertice& v : q)
      {
         const float x = (v.x - px) * sw, y = (v.y - py) * sh;
         const float rx = x * cs - y * sn, ry = x * sn + y * cs;
         v.x = px + rx / sw;
         v.y = py + ry / sh;
      }
   }
   // [0..1] -> pixel dell'immagine: VPX mappa il quadrato [0..1] sull'area di uscita (Renderer.cpp 1937-1940, matOutput)
   // e il contesto ha outWidth/outHeight = questa immagine (GetAncillaryRenderContext 2223-2236)
   for (Vertice& v : q)
   {
      v.x *= ctx->outWidth;
      v.y *= ctx->outHeight;
   }
   // Renderer.cpp 1616-1622: SF_NONE (per punto) quando il disegno è 2D e la destinazione è esattamente 1:1 con la
   // texture; altrimenti il filtro predefinito di tex_base_color: SF_TRILINEAR, clamp/clamp (Shader.cpp 319)
   const bool per_punto = ctx->is2D != 0
      && (srcW * ctx->outWidth == ctx->srcWidth * tw) && (srcH * ctx->outHeight == ctx->srcHeight * th);
   triangolo(d, tex, q[2], q[0], q[1], tintR, tintG, tintB, alpha, per_punto);
   triangolo(d, tex, q[1], q[3], q[2], tintR, tintG, tintB, alpha, per_punto);
}

// I due disegni dei display (DMD e a segmenti) non sono tradotti: in VUPIICS sono passaggi GPU con shader dedicati
// (Renderer::DrawDisplay Renderer.cpp 1725-1776 -> DMDShader.hlsl, Renderer::DrawSegDisplay 1780-1816 con
// Renderer::SetupSegmentRenderer 1080-1120: atlante SDF dei segmenti, vetro, plasma/LED). In TPS la finestra che si
// rende è solo la Backglass della cottura e, fra i .directb2s dei tavoli di studio (VPC_DATI_tavoli_studio), quella
// finestra usa solo DrawImage (sfondo, bulbi, rulli d'immagine): DrawSegDisplay serve ai punteggi Dream7LED/RenderedLED
// (es. Gremlins «Victory», ma col Parent="DMD" cioè nella finestra ScoreView) e DrawDisplay al DMD sovrapposto
// (<Displays><DMD>, documento dell'overlay). Restano vuoti, mai finti: chi li chiama non riceve pixel.
static void MSGPIAPI DisegnaDisplay(VPXRenderContext2D* const ctx, const VPXDisplayRenderStyle style, const VPXTexture glassTex,
   const float glassTintR, const float glassTintG, const float glassTintB, const float glassRoughness, const float glassAreaX,
   const float glassAreaY, const float glassAreaW, const float glassAreaH, const float glassAmbientR, const float glassAmbientG,
   const float glassAmbientB, const VPXTexture dispTex, const float dispTintR, const float dispTintG, const float dispTintB,
   const float brightness, const float alpha, const float dispPadL, const float dispPadT, const float dispPadR, const float dispPadB,
   const float srcX, const float srcY, const float srcW, const float srcH)
{
   // da fare: DrawDisplay (DMD/CRT/LCD) — vedi il commento sopra
   (void)ctx; (void)style; (void)glassTex; (void)glassTintR; (void)glassTintG; (void)glassTintB; (void)glassRoughness;
   (void)glassAreaX; (void)glassAreaY; (void)glassAreaW; (void)glassAreaH; (void)glassAmbientR; (void)glassAmbientG;
   (void)glassAmbientB; (void)dispTex; (void)dispTintR; (void)dispTintG; (void)dispTintB; (void)brightness; (void)alpha;
   (void)dispPadL; (void)dispPadT; (void)dispPadR; (void)dispPadB; (void)srcX; (void)srcY; (void)srcW; (void)srcH;
   static bool avvisato = false;
   if (!avvisato)
   {
      avvisato = true;
      fprintf(stderr, "[vpx] DrawDisplay non tradotto (DMD sovrapposto al backglass): il riquadro resta senza quel display\n");
   }
}

static void MSGPIAPI DisegnaSegmenti(VPXRenderContext2D* const ctx, const VPXSegDisplayRenderStyle style, const VPXSegDisplayHint shapeHint,
   const VPXTexture glassTex, const float glassTintR, const float glassTintG, const float glassTintB, const float glassRoughness,
   const float glassAreaX, const float glassAreaY, const float glassAreaW, const float glassAreaH, const float glassAmbientR,
   const float glassAmbientG, const float glassAmbientB, const SegElementType type, const float* const state, const float dispTintR,
   const float dispTintG, const float dispTintB, const float brightness, const float alpha, const float dispPadL, const float dispPadT,
   const float dispPadR, const float dispPadB, const float srcX, const float srcY, const float srcW, const float srcH)
{
   // da fare: DrawSegDisplay (punteggi a segmenti/LED) — vedi il commento sopra
   (void)ctx; (void)style; (void)shapeHint; (void)glassTex; (void)glassTintR; (void)glassTintG; (void)glassTintB;
   (void)glassRoughness; (void)glassAreaX; (void)glassAreaY; (void)glassAreaW; (void)glassAreaH; (void)glassAmbientR;
   (void)glassAmbientG; (void)glassAmbientB; (void)type; (void)state; (void)dispTintR; (void)dispTintG; (void)dispTintB;
   (void)brightness; (void)alpha; (void)dispPadL; (void)dispPadT; (void)dispPadR; (void)dispPadB; (void)srcX; (void)srcY;
   (void)srcW; (void)srcH;
   static bool avvisato = false;
   if (!avvisato)
   {
      avvisato = true;
      fprintf(stderr, "[vpx] DrawSegDisplay non tradotto (punteggio a segmenti/LED): il riquadro resta senza quel punteggio\n");
   }
}

// Player::OnAuxRendererChanged (src/core/player.cpp 2941-2981): raccoglie i renderer annunciati dai plugin per ogni
// finestra con due giri di VPXPI_MSG_GET_AUX_RENDERER (prima il numero, poi i dati). TPS non ha le impostazioni delle
// priorità: valgono tutte 0, quindi stable_sort non cambia l'ordine ricevuto e nessun renderer viene tolto. Non c'è
// il renderer «builtin» della ScoreView (è Renderer::RenderBuiltInDisplay, un metodo del renderer GPU di VPX): in TPS
// il DMD arriva da ResURIResolver e non da questo contesto.
void MSGPIAPI OnAuxRendererChanged(const unsigned int, void*, void*)
{
   if (g_ospite == nullptr || !g_ospite->manager || !g_ospite->vpxPlugin)
      return;
   const MsgPluginAPI& msgApi = g_ospite->manager->GetMsgAPI();
   for (int i = 0; i <= VPXWindowId::VPXWINDOW_Topper; i++)
   {
      const VPXWindowId window = (VPXWindowId)i;
      GetAncillaryRendererMsg msg { window, 0, 0, nullptr };
      msgApi.BroadcastMsg(g_ospite->vpxPlugin->m_endpointId, g_ospite->getAuxRendererId, &msg);
      std::vector<AncillaryRendererDef>& elenco = g_ospite->renderAncillari[window];
      elenco.resize(msg.count);
      if (msg.count > 0)
      {
         msg = { window, msg.count, 0, elenco.data() };
         msgApi.BroadcastMsg(g_ospite->vpxPlugin->m_endpointId, g_ospite->getAuxRendererId, &msg);
         elenco.resize(std::min(elenco.size(), (size_t)msg.count));
      }
   }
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

// P1e-d: cartella bin/plugins accanto a libpinball_vpx (dove SConstruct mette <nome>/plugin-<nome>.so + plugin.cfg)
static std::string cartella_plugin()
{
   Dl_info info {};
   if (dladdr(reinterpret_cast<void*>(&plugin_ospite_avvia), &info) != 0 && info.dli_fname != nullptr)
      return (std::filesystem::path(info.dli_fname).parent_path() / "plugins").string();
   return "";
}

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

   // P1e-d: come VUPIICS (player.cpp:207-219): ScanPluginFolder sulla cartella delle librerie dei plugin, poi Load
   // di ognuno (per ora abilitati tutti; le impostazioni Plugin.<id>.Enable non ci sono ancora in TPS).
   auto loader = std::make_shared<LoaderDl>();
   const std::string dirPlugin = cartella_plugin();
   // 18/12 (Opus): le librerie dei plugin (SDL3, libpupdmd, libpinmame) si trovano col RUNPATH $ORIGIN/../.. di ogni
   // plugin (prima era scritto male e serviva un pre-caricamento globale, tolto).

   if (!dirPlugin.empty())
      o->manager->ScanPluginFolder(loader, dirPlugin, [](MsgPI::MsgPlugin&) {});
   for (const auto& plugin : o->manager->GetPlugins())
      plugin->Load(&msgApi);

   // Q2 (18/12/2026): come VUPIICS Player (src/core/player.cpp 423-426): iscrizione a VPXPI_EVT_AUX_RENDERER_CHG e
   // prima raccolta dei renderer ancillari già annunciati (i plugin che ne hanno uno lo annunciano alla creazione
   // dell'oggetto: B2SServer.cpp 365-366; da qui in poi si aggiorna da sola a ogni loro cambio).
   o->getAuxRendererId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_MSG_GET_AUX_RENDERER);
   o->onAuxRendererChgId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_EVT_AUX_RENDERER_CHG);
   msgApi.SubscribeMsg(o->vpxPlugin->m_endpointId, o->onAuxRendererChgId, OnAuxRendererChanged, nullptr);
   OnAuxRendererChanged(o->onAuxRendererChgId, nullptr, nullptr);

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

// E14b (20/12/2026): secondi di gioco per VPXPluginAPI::GetGameTime (VUPIICS Player::GetGameTime: m_time_sec).
extern "C" void plugin_ospite_imposta_tempo_gioco(double secondi)
{
   if (g_ospite != nullptr)
      g_ospite->tempoGioco = secondi;
}

extern "C" void plugin_ospite_imposta_tavolo(const char* percorso)
{
   g_percorsoTavolo = (percorso != nullptr) ? percorso : "";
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

extern "C" int plugin_ospite_ha_backglass(void)
{
   if (g_ospite == nullptr)
      return 0;
   return g_ospite->renderAncillari[VPXWindowId::VPXWINDOW_Backglass].empty() ? 0 : 1;
}

// H1 (19/12/2026): la memoria del disegno del backglass si butta quando l'ospite si ferma (le texture dei plugin
// spariscono: gli id non valgono più e il primo fotogramma dopo un avvio deve dirsi «cambiato»).
static bool g_backglassDaAzzera = false;

extern "C" int plugin_ospite_disegna_backglass(int larghezza, int altezza, unsigned char* pixel, int* cambiato)
{
   if (cambiato != nullptr)
      *cambiato = 0;
   if (g_ospite == nullptr || larghezza <= 0 || altezza <= 0 || pixel == nullptr)
      return 0;
   const std::vector<AncillaryRendererDef>& renderers = g_ospite->renderAncillari[VPXWindowId::VPXWINDOW_Backglass];
   if (renderers.empty())
      return 0;

   // Renderer::RenderAncillaryWindow (Renderer.cpp 2239-2330) nella parte che conta qui: contesto 2D della misura
   // dell'uscita (GetAncillaryRenderContext 2223-2236), poi il primo renderer che disegna vince (2296-2300). La
   // finestra è in modo EMBEDDED in Play2D: VPX non la pulisce con un clear (2244: solo OM_WINDOW), ma qui
   // l'immagine parte trasparente perché è un bersaglio nuovo (lo stesso effetto: nero con alfa 0).
   DisegnoCPU d;
   d.larghezza = larghezza;
   d.altezza = altezza;
   d.ctx.window = VPXWindowId::VPXWINDOW_Backglass;
   d.ctx.srcWidth = (float)larghezza;
   d.ctx.srcHeight = (float)altezza;
   d.ctx.is2D = 1;
   d.ctx.outWidth = (float)larghezza;
   d.ctx.outHeight = (float)altezza;
   d.ctx.DrawImage = DisegnaImmagine;
   d.ctx.DrawDisplay = DisegnaDisplay;
   d.ctx.DrawSegDisplay = DisegnaSegmenti;
   d.ctx.rendererData = &d;

   bool reso = false;
   const char* chi = "";
   for (const AncillaryRendererDef& renderer : renderers)
   {
      reso = renderer.Render != nullptr && renderer.Render(&d.ctx, renderer.context) != 0;
      if (reso)
      {
         chi = renderer.id != nullptr ? renderer.id : "?";
         break;
      }
   }

   // H1: memoria fra i fotogrammi. Il renderer gira SEMPRE come in VPX (animazioni e ROM si aggiornano lì), ma qui
   // ha solo messo in fila le chiamate DrawImage; il raster su CPU (la parte che costa diversi ms) si fa solo se la
   // fila è diversa da quella dell'ultimo fotogramma disegnato (stessi argomenti, stesse texture e versioni).
   // I buffer si riusano (nessuna allocazione a ogni fotogramma).
   static std::vector<uint8_t> s_ultima;            // l'ultima immagine uscita
   static std::vector<uint8_t> s_lavoro;            // buffer di lavoro (riusato)
   static std::vector<ChiamataImmagine> s_registro; // le chiamate dell'ultimo fotogramma disegnato
   static bool s_registroValido = false;
   static bool s_ultimoReso = false;
   static int s_ultimaL = 0, s_ultimaA = 0;
   static int s_ultimiDipinti = 0;
   if (g_backglassDaAzzera)
   {
      g_backglassDaAzzera = false;
      s_registroValido = false;
      s_ultimoReso = false;
      s_ultimaL = s_ultimaA = 0;
      s_registro.clear();
      s_ultima.clear();
   }
   const size_t bytes = (size_t)larghezza * (size_t)altezza * 4;
   int cambiata = 0;

   if (!reso)
   {
      // nessun renderer disegna: finestra vuota (trasparente), come Renderer.cpp 2296-2300
      s_registro.clear();
      if (!s_registroValido || s_ultimoReso || s_ultimaL != larghezza || s_ultimaA != altezza || s_ultima.size() != bytes)
      {
         s_ultima.assign(bytes, 0);
         memset(pixel, 0, bytes);
         cambiata = 1;
      }
      s_registroValido = true;
      s_ultimoReso = false;
      s_ultimaL = larghezza;
      s_ultimaA = altezza;
      s_ultimiDipinti = 0;
   }
   else
   {
      bool stessaFila = s_registroValido && s_ultimoReso && s_ultimaL == larghezza && s_ultimaA == altezza
         && s_registro.size() == d.registro.size();
      if (stessaFila)
         for (size_t i = 0; i < s_registro.size(); i++)
            if (!s_registro[i].uguale(d.registro[i]))
            {
               stessaFila = false;
               break;
            }
      if (!stessaFila)
      {
         s_lavoro.assign(bytes, 0);
         d.pixel.swap(s_lavoro); // d.pixel è il buffer azzerato riusato; s_lavoro tiene quello vecchio
         for (const ChiamataImmagine& c : d.registro)
            disegna_immagine_ora(&d, c);
         s_ultimiDipinti = d.dipinti;
         if (s_ultima.size() != bytes || memcmp(s_ultima.data(), d.pixel.data(), bytes) != 0)
         {
            cambiata = 1;
            s_ultima.assign(d.pixel.begin(), d.pixel.end());
            memcpy(pixel, d.pixel.data(), bytes);
         }
         s_lavoro.swap(d.pixel); // il buffer grande torna in s_lavoro per il prossimo fotogramma
         s_registro = d.registro;
         s_registroValido = true;
         s_ultimoReso = true;
         s_ultimaL = larghezza;
         s_ultimaA = altezza;
      }
   }
   if (cambiato != nullptr)
      *cambiato = cambiata;

   // Q2 diagnosi: si stampa solo quando cambia chi risponde (una riga per cambio, non a ogni fotogramma)
   {
      static std::string s_ultimo;
      const std::string ora = std::string(reso ? "reso=1 " : "reso=0 ") + chi + " chiamate=" + std::to_string(d.chiamate)
         + " pixel=" + std::to_string(reso ? s_ultimiDipinti : 0);
      if (ora != s_ultimo)
      {
         s_ultimo = ora;
         fprintf(stderr, "[vpx] backglass finestra Backglass: %s (renderer raccolti: %zu)\n", ora.c_str(), renderers.size());
      }
   }
   return reso ? 1 : 0;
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
   // Q2: si smette di ascoltare VPXPI_EVT_AUX_RENDERER_CHG PRIMA di scaricare i plugin, così i loro distruttori
   // (B2SServer::~B2SServer, B2SServer.cpp 397-400) non ci fanno ri-interrogare un plugin mentre lo si distrugge.
   msgApi.UnsubscribeMsg(o->onAuxRendererChgId, OnAuxRendererChanged, nullptr);
   msgApi.ReleaseMsgID(o->onAuxRendererChgId);
   msgApi.ReleaseMsgID(o->getAuxRendererId);
   // D1c5: OnGameEnd prima di scaricare i plugin (player.cpp:1142 OnGameEnd, player.cpp:1523 UnloadPlugins)
   const unsigned int onEndId = msgApi.GetMsgID(VPXPI_NAMESPACE, VPXPI_EVT_ON_GAME_END);
   msgApi.BroadcastMsg(o->vpxPlugin->m_endpointId, onEndId, nullptr);
   msgApi.ReleaseMsgID(onEndId);
   // P1e-d: come VUPIICS (player.cpp:1523 -> MsgPluginManager::UnloadPlugins, MsgPluginManager.cpp:498-503:
   // ognuno nell'ordine di m_plugins), poi ResURIResolver e flush dei callback differiti (player.cpp:1562)
   o->manager->UnloadPlugins();
   o->resolver.reset();
   msgApi.FlushPendingCallbacks(o->vpxPlugin->m_endpointId);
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
   g_backglassDaAzzera = true;
   return 1;
}
