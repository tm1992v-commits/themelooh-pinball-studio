// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - PRO editor GDExtension: shapes of the VPX pieces from the GPL extract (ramp for now).
// Godot headers first, then the VPX headers (names like Vector/Material do not clash because we use godot::).
#include "geometria_vpx.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>

#include <algorithm>
#include <cmath>
#include <memory>
#include <string>

#include "core/stdafx.h"
#include "parts/ball.h"
#include "parts/bumper.h"
#include "parts/decal.h"
#include "parts/dispreel.h"
#include "parts/flasher.h"
#include "parts/light.h"
#include "parts/lightseq.h"
#include "parts/textbox.h"
#include "parts/timer.h"
#include "parts/flipper.h"
#include "parts/gate.h"
#include "parts/hittarget.h"
#include "parts/kicker.h"
#include "meshes/bulbLightMesh.h"
#include "meshes/bulbSocketMesh.h"
#include "parts/plunger.h"
#include "parts/primitive.h"
#include "parts/ramp.h"
#include "parts/rubber.h"
#include "parts/spinner.h"
#include "parts/surface.h"
#include "parts/trigger.h"
#include "disegno/BallWinUIPart.h"
#include "disegno/BumperWinUIPart.h"
#include "disegno/DecalWinUIPart.h"
#include "disegno/DispReelWinUIPart.h"
#include "disegno/FlasherWinUIPart.h"
#include "disegno/LightWinUIPart.h"
#include "disegno/LightSeqWinUIPart.h"
#include "disegno/TextboxWinUIPart.h"
#include "disegno/TimerWinUIPart.h"
#include "disegno/FlipperWinUIPart.h"
#include "disegno/GateWinUIPart.h"
#include "disegno/HitTargetWinUIPart.h"
#include "disegno/KickerWinUIPart.h"
#include "disegno/PlungerWinUIPart.h"
#include "disegno/PrimitiveWinUIPart.h"
#include "disegno/RampWinUIPart.h"
#include "disegno/RubberWinUIPart.h"
#include "disegno/SpinnerWinUIPart.h"
#include "disegno/SurfaceWinUIPart.h"
#include "disegno/TriggerWinUIPart.h"
#include <godot_cpp/variant/rect2.hpp>

static std::string da_godot(const godot::String &s)
{
   return s.utf8().get_data();
}

// reads the drag points of a piece (ramp, surface, rubber)
static void leggi_punti(DragPointCurve &curva, const godot::Dictionary &d)
{
   const godot::Array punti = d.get("dragpoints", godot::Array());
   bool hoUltimo = false;
   float ultimoX = 0.f, ultimoY = 0.f;
   for (int i = 0; i < punti.size(); i++)
   {
      const godot::Dictionary p = punti[i];
      const godot::Dictionary c = p.get("center", godot::Dictionary());
      const float x = (float)c.get("x", 0.0);
      const float y = (float)c.get("y", 0.0);
      const float z = (float)p.get("position_z", 0.0);
      const bool smooth = (bool)p.get("smooth", false);
      if (hoUltimo)
      {
         const float dx = x - ultimoX;
         const float dy = y - ultimoY;
         if (std::sqrt(dx * dx + dy * dy) < 0.001f)
            continue;
      }
      std::unique_ptr<DragPoint> dp = std::make_unique<DragPoint>(&curva, x, y, z, smooth);
      dp->m_slingshot = (bool)p.get("slingshot", false);
      dp->SetAutoTextureCoordinate((bool)p.get("auto_texture", true));
      dp->SetTextureCoordinateU((float)p.get("texture_coordinate", 0.0));
      curva.PushPoint(std::move(dp));
      ultimoX = x;
      ultimoY = y;
      hoUltimo = true;
   }
}

// common fields of the piece data (BaseProperty): image, material, visible
static void leggi_base(BaseProperty &b, const godot::Dictionary &d)
{
   b.m_szImage = da_godot((godot::String)d.get("image", godot::String()));
   b.m_szMaterial = da_godot((godot::String)d.get("material", godot::String()));
   b.m_visible = (bool)d.get("visible", true);
}

static void leggi_rampa(Ramp &r, const godot::Dictionary &d)
{
   const RampData def;
   r.m_name = da_godot((godot::String)d.get("name", godot::String()));
   r.m_d.m_heightbottom = (float)d.get("height_bottom", def.m_heightbottom);
   r.m_d.m_heighttop = (float)d.get("height_top", def.m_heighttop);
   r.m_d.m_widthbottom = (float)d.get("width_bottom", def.m_widthbottom);
   r.m_d.m_widthtop = (float)d.get("width_top", def.m_widthtop);
   int tipo = (int)d.get("type", (int)def.m_type);
   if (tipo < 0 || tipo > 5)
      tipo = 0;
   r.m_d.m_type = (RampType)tipo;
   r.m_d.m_imagealignment = (RampImageAlignment)(int)d.get("alignment", (int)def.m_imagealignment);
   r.m_d.m_szImage = da_godot((godot::String)d.get("image", godot::String(def.m_szImage.c_str())));
   r.m_d.m_imageWalls = (bool)d.get("image_walls", def.m_imageWalls);
   r.m_d.m_szMaterial = da_godot((godot::String)d.get("material", godot::String()));
   r.m_d.m_visible = (bool)d.get("visible", def.m_visible);
   r.m_d.m_wireDiameter = (float)d.get("radius", def.m_wireDiameter);
   r.m_d.m_wireDistanceX = (float)d.get("wire_distance_x", def.m_wireDistanceX);
   r.m_d.m_wireDistanceY = (float)d.get("wire_distance_y", def.m_wireDistanceY);
   r.m_d.m_leftwallheight = (float)d.get("left_wall_height", def.m_leftwallheight);
   r.m_d.m_rightwallheight = (float)d.get("right_wall_height", def.m_rightwallheight);
   r.m_d.m_leftwallheightvisible = (float)d.get("left_wall_height_visible", def.m_leftwallheightvisible);
   r.m_d.m_rightwallheightvisible = (float)d.get("right_wall_height_visible", def.m_rightwallheightvisible);

   leggi_punti(r.m_curve, d);
}

static void leggi_superficie(Surface &s, const godot::Dictionary &d)
{
   SurfaceData def{};
   def.m_heightbottom = 0.f;
   def.m_heighttop = 54.f;
   def.m_sideVisible = true;
   def.m_topBottomVisible = true;
   def.m_visible = true;
   s.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(s.m_d, d);
   s.m_d.m_szSideImage = da_godot((godot::String)d.get("side_image", godot::String()));
   s.m_d.m_szTopMaterial = da_godot((godot::String)d.get("top_material", godot::String()));
   s.m_d.m_szSideMaterial = da_godot((godot::String)d.get("side_material", godot::String()));
   s.m_d.m_heightbottom = (float)d.get("height_bottom", def.m_heightbottom);
   s.m_d.m_heighttop = (float)d.get("height_top", def.m_heighttop);
   s.m_d.m_sideVisible = (bool)d.get("side_visible", def.m_sideVisible);
   s.m_d.m_topBottomVisible = (bool)d.get("visible", def.m_topBottomVisible);
   s.m_d.m_isBottomSolid = (bool)d.get("is_bottom_solid", false);
   s.m_d.m_droppable = (bool)d.get("droppable", false);
   leggi_punti(s.m_curve, d);
}

static void leggi_ball(Ball &b, const godot::Dictionary &d)
{
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   b.m_hitBall.m_d.m_pos.x = (float)c.get("x", 0.0);
   b.m_hitBall.m_d.m_pos.y = (float)c.get("y", 0.0);
   b.m_hitBall.m_d.m_radius = (float)d.get("radius", 25.0);
}

static void leggi_decal(Decal &dc, const godot::Dictionary &d)
{
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   dc.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   dc.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   dc.m_d.m_width = (float)d.get("width", 0.0);
   dc.m_d.m_height = (float)d.get("height", 0.0);
   dc.m_d.m_rotation = (float)d.get("rotation", 0.0);
   dc.m_realwidth = dc.m_d.m_width;
   dc.m_realheight = dc.m_d.m_height;
   dc.m_desktopBackdrop = (bool)d.get("desktop_backdrop", false);
}

static void leggi_dispreel(DispReel &r, const godot::Dictionary &d)
{
   const godot::Dictionary v1 = d.get("v1", godot::Dictionary());
   r.m_d.m_v1.x = (float)v1.get("x", 0.0);
   r.m_d.m_v1.y = (float)v1.get("y", 0.0);
   const godot::Dictionary v2 = d.get("v2", godot::Dictionary());
   r.m_d.m_v2.x = (float)v2.get("x", 0.0);
   r.m_d.m_v2.y = (float)v2.get("y", 0.0);
   r.m_d.m_backcolor = (COLORREF)(uint32_t)(int64_t)d.get("back_color", 0);
   r.m_d.m_width = (float)d.get("width", 0.0);
   r.m_d.m_height = (float)d.get("height", 0.0);
   r.m_d.m_reelcount = (int)(double)d.get("reel_count", 0.0);
   r.m_d.m_reelspacing = (float)d.get("reel_spacing", 0.0);
   r.m_d.m_transparent = (bool)d.get("transparent", false);
}

static void leggi_flasher(Flasher &f, const godot::Dictionary &d)
{
   FlasherData def{};
   def.m_displayTexture = false;
   def.m_imagealignment = ImageModeWorld;
   def.m_renderMode = FlasherData::RenderMode::FLASHER;
   f.m_d.m_displayTexture = (bool)d.get("ui_show_texture", def.m_displayTexture);
   f.m_d.m_imagealignment = (RampImageAlignment)(int)d.get("alignment", (int)def.m_imagealignment);
   f.m_d.m_renderMode = (FlasherData::RenderMode)(int)d.get("render_mode", (int)def.m_renderMode);
   f.m_d.m_szImageA = da_godot((godot::String)d.get("image", godot::String()));
   leggi_punti(f.m_curve, d);
}

static void leggi_light(Light &l, const godot::Dictionary &d)
{
   LightData def{};
   def.m_color = RGB(255, 255, 255);
   def.m_color2 = RGB(255, 255, 255);
   def.m_falloff = 50.f;
   def.m_meshRadius = 20.f;
   def.m_showBulbMesh = false;
   l.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(l.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   l.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   l.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   l.m_d.m_color = (COLORREF)(uint32_t)(int64_t)d.get("color", (int64_t)def.m_color);
   l.m_d.m_color2 = (COLORREF)(uint32_t)(int64_t)d.get("color2", (int64_t)def.m_color2);
   l.m_d.m_falloff = (float)d.get("radius", def.m_falloff);
   l.m_d.m_meshRadius = (float)d.get("mesh_radius", def.m_meshRadius);
   l.m_d.m_showBulbMesh = (bool)d.get("show_bulb_mesh", def.m_showBulbMesh);
   l.m_d.m_shape = ShapeCustom; // the new table format has no other shapes
   leggi_punti(l.m_curve, d);
}

static void leggi_lightseq(LightSeq &ls, const godot::Dictionary &d)
{
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   ls.m_d.m_v.x = (float)c.get("x", 0.0);
   ls.m_d.m_v.y = (float)c.get("y", 0.0);
   ls.m_d.m_vCenter.x = (float)d.get("center_x", 0.0);
   ls.m_d.m_vCenter.y = (float)d.get("center_y", 0.0);
}

static void leggi_textbox(Textbox &tb, const godot::Dictionary &d)
{
   const godot::Dictionary v1 = d.get("v1", godot::Dictionary());
   tb.m_d.m_v1.x = (float)v1.get("x", 0.0);
   tb.m_d.m_v1.y = (float)v1.get("y", 0.0);
   const godot::Dictionary v2 = d.get("v2", godot::Dictionary());
   tb.m_d.m_v2.x = (float)v2.get("x", 0.0);
   tb.m_d.m_v2.y = (float)v2.get("y", 0.0);
   tb.m_d.m_backcolor = (COLORREF)(uint32_t)(int64_t)d.get("back_color", 0);
   tb.m_d.m_transparent = (bool)d.get("transparent", false);
}

static void leggi_timer(Timer &t, const godot::Dictionary &d)
{
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   t.m_d.m_v.x = (float)c.get("x", 0.0);
   t.m_d.m_v.y = (float)c.get("y", 0.0);
}

static void leggi_gomma(Rubber &r, const godot::Dictionary &d)
{
   RubberData def{};
   def.m_height = 35.f;
   def.m_hitHeight = 35.f;
   def.m_thickness = 10;
   def.m_staticRendering = true;
   def.m_visible = true;
   r.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(r.m_d, d);
   r.m_d.m_height = (float)d.get("height_top", def.m_height);
   r.m_d.m_hitHeight = (float)d.get("hit_height", def.m_hitHeight);
   r.m_d.m_thickness = (int)d.get("thickness", def.m_thickness);
   r.m_d.m_rotX = (float)d.get("rot_x", def.m_rotX);
   r.m_d.m_rotY = (float)d.get("rot_y", def.m_rotY);
   r.m_d.m_rotZ = (float)d.get("rot_z", def.m_rotZ);
   r.m_d.m_staticRendering = (bool)d.get("static_rendering", def.m_staticRendering);
   leggi_punti(r.m_curve, d);
}

static void leggi_paletta(Flipper &f, const godot::Dictionary &d)
{
   FlipperData def{};
   def.m_StartAngle = -120.5f;
   def.m_EndAngle = -70.f;
   def.m_BaseRadius = 20.589f;
   def.m_EndRadius = 11.765f;
   def.m_FlipperRadiusMax = 117.65f;
   def.m_height = 50.f;
   def.m_rubberthickness = 5.883f;
   def.m_rubberheight = 17.647f;
   def.m_rubberwidth = 23.53f;
   def.m_visible = true;
   f.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(f.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   f.m_d.m_Center.x = (float)c.get("x", 0.0);
   f.m_d.m_Center.y = (float)c.get("y", 0.0);
   f.m_d.m_StartAngle = (float)d.get("start_angle", def.m_StartAngle);
   f.m_d.m_EndAngle = (float)d.get("end_angle", def.m_EndAngle);
   f.m_d.m_BaseRadius = (float)d.get("base_radius", def.m_BaseRadius);
   f.m_d.m_EndRadius = (float)d.get("end_radius", def.m_EndRadius);
   f.m_d.m_FlipperRadiusMax = (float)d.get("flipper_radius_max", def.m_FlipperRadiusMax);
   f.m_d.m_FlipperRadius = f.m_d.m_FlipperRadiusMax;
   f.m_d.m_height = (float)d.get("height", def.m_height);
   f.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   f.m_d.m_szRubberMaterial = da_godot((godot::String)d.get("rubber_material", godot::String()));
   f.m_d.m_rubberthickness = (float)d.get("rubber_thickness", def.m_rubberthickness);
   f.m_d.m_rubberheight = (float)d.get("rubber_height", def.m_rubberheight);
   f.m_d.m_rubberwidth = (float)d.get("rubber_width", def.m_rubberwidth);
   if (d.has("posa"))
      f.m_d.m_StartAngle = (float)d.get("posa", def.m_StartAngle);
}

static void leggi_bumper(Bumper &b, const godot::Dictionary &d)
{
   BumperData def{};
   def.m_heightScale = 90.f;
   def.m_orientation = 90.f;
   def.m_radius = 45.f;
   def.m_capVisible = true;
   def.m_baseVisible = true;
   def.m_ringVisible = true;
   def.m_skirtVisible = true;
   b.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(b.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   b.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   b.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   b.m_d.m_radius = (float)d.get("radius", def.m_radius);
   b.m_d.m_heightScale = (float)d.get("height_scale", def.m_heightScale);
   b.m_d.m_orientation = (float)d.get("orientation", def.m_orientation);
   b.m_d.m_szBaseMaterial = da_godot((godot::String)d.get("base_material", godot::String()));
   b.m_d.m_szSkirtMaterial = da_godot((godot::String)d.get("skirt_material", godot::String()));
   b.m_d.m_szRingMaterial = da_godot((godot::String)d.get("ring_material", godot::String()));
   b.m_d.m_szCapMaterial = da_godot((godot::String)d.get("material", godot::String()));
   b.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   b.m_d.m_capVisible = (bool)d.get("cap_visible", def.m_capVisible);
   b.m_d.m_baseVisible = (bool)d.get("base_visible", def.m_baseVisible);
   b.m_d.m_ringVisible = (bool)d.get("ring_visible", def.m_ringVisible);
   b.m_d.m_skirtVisible = (bool)d.get("skirt_visible", def.m_skirtVisible);
}

static void leggi_gate(Gate &gt, const godot::Dictionary &d)
{
   GateData def{};
   def.m_length = 100.f;
   def.m_height = 50.f;
   def.m_rotation = -90.f;
   def.m_angleMin = 0.f;
   def.m_angleMax = 1.5707963f;
   gt.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(gt.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   gt.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   gt.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   gt.m_d.m_length = (float)d.get("length", def.m_length);
   gt.m_d.m_height = (float)d.get("height", def.m_height);
   gt.m_d.m_rotation = (float)d.get("rotation", def.m_rotation);
   gt.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   int tipo = (int)d.get("type", (int)def.m_type);
   if (tipo < 1 || tipo > 4)
      tipo = (int)GateWireW;
   gt.m_d.m_type = (GateType)tipo;
   gt.m_d.m_showBracket = (bool)d.get("show_bracket", true);
   gt.m_d.m_angleMin = (float)d.get("angle_min", def.m_angleMin);
   gt.m_d.m_angleMax = (float)d.get("angle_max", def.m_angleMax);
   gt.m_d.m_twoWay = (bool)d.get("two_way", false);
}

static void leggi_spinner(Spinner &s, const godot::Dictionary &d)
{
   SpinnerData def{};
   def.m_length = 80.f;
   def.m_height = 60.f;
   def.m_rotation = 0.f;
   def.m_angleMin = 0.f;
   def.m_angleMax = 0.f;
   s.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(s.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   s.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   s.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   s.m_d.m_length = (float)d.get("length", def.m_length);
   s.m_d.m_height = (float)d.get("height", def.m_height);
   s.m_d.m_rotation = (float)d.get("rotation", def.m_rotation);
   s.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   s.m_d.m_showBracket = (bool)d.get("show_bracket", true);
   s.m_d.m_angleMin = (float)d.get("angle_min", def.m_angleMin);
   s.m_d.m_angleMax = (float)d.get("angle_max", def.m_angleMax);
}

static void leggi_hittarget(HitTarget &h, const godot::Dictionary &d)
{
   HitTargetData def{};
   def.m_vSize = Vertex3Ds(32.f, 32.f, 32.f);
   def.m_targetType = DropTargetBeveled;
   h.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(h.m_d, d);
   const godot::Dictionary p = d.get("position", godot::Dictionary());
   h.m_d.m_vPosition.x = (float)p.get("x", 0.0);
   h.m_d.m_vPosition.y = (float)p.get("y", 0.0);
   h.m_d.m_vPosition.z = (float)p.get("z", 0.0);
   const godot::Dictionary s = d.get("size", godot::Dictionary());
   h.m_d.m_vSize.x = (float)s.get("x", def.m_vSize.x);
   h.m_d.m_vSize.y = (float)s.get("y", def.m_vSize.y);
   h.m_d.m_vSize.z = (float)s.get("z", def.m_vSize.z);
   h.m_d.m_rotZ = (float)d.get("rot_z", 0.0);
   int tipo = (int)d.get("target_type", (int)def.m_targetType);
   if (tipo < 1 || tipo > 9)
      tipo = (int)DropTargetBeveled;
   h.m_d.m_targetType = (TargetType)tipo;
}

static void leggi_kicker(Kicker &k, const godot::Dictionary &d)
{
   KickerData def{};
   def.m_radius = 25.f;
   def.m_kickertype = KickerHoleSimple;
   def.m_orientation = 0.f;
   k.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(k.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   k.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   k.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   k.m_d.m_radius = (float)d.get("radius", def.m_radius);
   k.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   int tipo = (int)d.get("type", (int)def.m_kickertype);
   if (tipo < (int)KickerInvisible || tipo > (int)KickerCup2)
      tipo = (int)KickerHoleSimple;
   k.m_d.m_kickertype = (KickerType)tipo;
   k.m_d.m_orientation = (float)d.get("orientation", def.m_orientation);
}

static void leggi_trigger(Trigger &t, const godot::Dictionary &d)
{
   TriggerData def{};
   def.m_radius = 25.f;
   def.m_shape = TriggerWireA;
   def.m_scaleX = 1.f;
   def.m_scaleY = 1.f;
   def.m_wireThickness = 0.f;
   def.m_hit_height = 50.f;
   def.m_animSpeed = 1.f;
   def.m_enabled = true;
   t.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(t.m_d, d);
   const godot::Dictionary c = d.get("center", godot::Dictionary());
   t.m_d.m_vCenter.x = (float)c.get("x", 0.0);
   t.m_d.m_vCenter.y = (float)c.get("y", 0.0);
   t.m_d.m_radius = (float)d.get("radius", def.m_radius);
   t.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
   int forma = (int)d.get("shape", (int)def.m_shape);
   if (forma < (int)TriggerNone || forma > (int)TriggerInder)
      forma = (int)TriggerWireA;
   t.m_d.m_shape = (TriggerShape)forma;
   t.m_d.m_rotation = (float)d.get("rotation", 0.0);
   t.m_d.m_scaleX = (float)d.get("scale_x", def.m_scaleX);
   t.m_d.m_scaleY = (float)d.get("scale_y", def.m_scaleY);
   t.m_d.m_wireThickness = (float)d.get("wire_thickness", def.m_wireThickness);
   t.m_d.m_hit_height = def.m_hit_height;
   t.m_d.m_animSpeed = def.m_animSpeed;
   t.m_d.m_enabled = (bool)d.get("enabled", def.m_enabled);
   leggi_punti(t.m_curve, d);
}

static void leggi_primitive(Primitive &p, const godot::Dictionary &d)
{
   PrimitiveData def{};
   p.m_name = da_godot((godot::String)d.get("name", godot::String()));
   leggi_base(p.m_d, d);
   const godot::Dictionary pos = d.get("position", godot::Dictionary());
   p.m_d.m_vPosition.x = (float)pos.get("x", 0.0);
   p.m_d.m_vPosition.y = (float)pos.get("y", 0.0);
   p.m_d.m_vPosition.z = (float)pos.get("z", 0.0);
   const godot::Dictionary sz = d.get("size", godot::Dictionary());
   p.m_d.m_vSize.x = (float)sz.get("x", def.m_vSize.x);
   p.m_d.m_vSize.y = (float)sz.get("y", def.m_vSize.y);
   p.m_d.m_vSize.z = (float)sz.get("z", def.m_vSize.z);
   p.m_d.m_Sides = (int)d.get("sides", def.m_Sides);
   if (p.m_d.m_Sides < 3)
      p.m_d.m_Sides = 3;
   p.m_d.m_use3DMesh = (bool)d.get("use_mesh", def.m_use3DMesh);
   p.m_d.m_drawTexturesInside = (bool)d.get("draw_textures_inside", def.m_drawTexturesInside);
   p.m_d.m_aRotAndTra[0] = (float)d.get("prim_rot1_x", 0.0);
   p.m_d.m_aRotAndTra[1] = (float)d.get("prim_rot1_y", 0.0);
   p.m_d.m_aRotAndTra[2] = (float)d.get("prim_rot1_z", 0.0);
   p.m_d.m_aRotAndTra[3] = (float)d.get("prim_trans_x", 0.0);
   p.m_d.m_aRotAndTra[4] = (float)d.get("prim_trans_y", 0.0);
   p.m_d.m_aRotAndTra[5] = (float)d.get("prim_trans_z", 0.0);
   p.m_d.m_aRotAndTra[6] = (float)d.get("prim_rot2_x", 0.0);
   p.m_d.m_aRotAndTra[7] = (float)d.get("prim_rot2_y", 0.0);
   p.m_d.m_aRotAndTra[8] = (float)d.get("prim_rot2_z", 0.0);
}

static void leggi_plunger(Plunger &p, const godot::Dictionary &d)
{
	PlungerData def{};
	def.m_height = 20.f;
	def.m_width = 25.f;
	def.m_stroke = 80.f;
	def.m_parkPosition = 0.1666667f;
	def.m_animFrames = 1;
	def.m_rodDiam = 0.6f;
	def.m_ringGap = 2.f;
	def.m_ringDiam = 0.94f;
	def.m_ringWidth = 3.f;
	def.m_springDiam = 0.77f;
	def.m_springGauge = 1.38f;
	def.m_springLoops = 8.f;
	def.m_springEndLoops = 2.5f;
	def.m_zAdjust = 0.f;
	def.m_szTipShape = "0 .34; 2 .6; 3 .64; 5 .7; 7 .84; 8 .88; 9 .9; 11 .92; 14 .92; 39 .84";
	def.m_type = PlungerTypeModern;
	p.m_name = da_godot((godot::String)d.get("name", godot::String()));
	leggi_base(p.m_d, d);
	const godot::Dictionary c = d.get("center", godot::Dictionary());
	p.m_d.m_v.x = (float)c.get("x", 0.0);
	p.m_d.m_v.y = (float)c.get("y", 0.0);
	p.m_d.m_szSurface = da_godot((godot::String)d.get("surface", godot::String()));
	int tipo = (int)d.get("type", (int)def.m_type);
	if (tipo < (int)PlungerTypeModern || tipo > (int)PlungerTypeCustom)
		tipo = (int)PlungerTypeModern;
	p.m_d.m_type = (PlungerType)tipo;
	p.m_d.m_height = (float)d.get("height", def.m_height);
	p.m_d.m_width = (float)d.get("width", def.m_width);
	p.m_d.m_stroke = (float)d.get("stroke", def.m_stroke);
	p.m_d.m_parkPosition = (float)d.get("park_position", def.m_parkPosition);
	p.m_d.m_zAdjust = (float)d.get("z_adjust", def.m_zAdjust);
	p.m_d.m_animFrames = (int)d.get("anim_frames", def.m_animFrames);
	p.m_d.m_szTipShape = da_godot((godot::String)d.get("tip_shape", godot::String(def.m_szTipShape.c_str())));
	p.m_d.m_rodDiam = (float)d.get("rod_diam", def.m_rodDiam);
	p.m_d.m_ringGap = (float)d.get("ring_gap", def.m_ringGap);
	p.m_d.m_ringDiam = (float)d.get("ring_diam", def.m_ringDiam);
	p.m_d.m_ringWidth = (float)d.get("ring_width", def.m_ringWidth);
	p.m_d.m_springDiam = (float)d.get("spring_diam", def.m_springDiam);
	p.m_d.m_springGauge = (float)d.get("spring_gauge", def.m_springGauge);
	p.m_d.m_springLoops = (float)d.get("spring_loops", def.m_springLoops);
	p.m_d.m_springEndLoops = (float)d.get("spring_end_loops", def.m_springEndLoops);
}

// copies pezzo["mesh_dati"] (the arrays of forma: vertici, normali, uv, indici) into the mesh of the primitive
static bool leggi_mesh_primitive(Primitive &p, const godot::Dictionary &d)
{
   const godot::Dictionary md = d.get("mesh_dati", godot::Dictionary());
   const godot::PackedVector3Array ver = md.get("vertici", godot::PackedVector3Array());
   const godot::PackedInt32Array idx = md.get("indici", godot::PackedInt32Array());
   if (ver.size() == 0 || idx.size() < 3)
      return false;
   const godot::PackedVector3Array nor = md.get("normali", godot::PackedVector3Array());
   const godot::PackedVector2Array uv = md.get("uv", godot::PackedVector2Array());
   p.m_mesh.m_vertices.resize((size_t)ver.size());
   for (int64_t i = 0; i < ver.size(); i++)
   {
      Vertex3D_NoTex2 &v = p.m_mesh.m_vertices[(size_t)i];
      const godot::Vector3 a = ver[i];
      v.x = a.x;
      v.y = a.y;
      v.z = a.z;
      if (i < nor.size())
      {
         const godot::Vector3 b = nor[i];
         v.nx = b.x;
         v.ny = b.y;
         v.nz = b.z;
      }
      else
         v.nx = v.ny = v.nz = 0.f;
      if (i < uv.size())
      {
         const godot::Vector2 c = uv[i];
         v.tu = c.x;
         v.tv = c.y;
      }
      else
         v.tu = v.tv = 0.f;
   }
   p.m_mesh.m_indices.resize((size_t)idx.size());
   for (int64_t i = 0; i < idx.size(); i++)
      p.m_mesh.m_indices[(size_t)i] = (unsigned int)idx[i];
   return true;
}

// rotates the vertices of one piece (the moving part: "...Wire" or "...Plate") around the horizontal axis in the
// direction of "rotation", through (cx, cy, cz): Rz(rot) * RotX(-posa) * Rz(-rot), as VPX moves its moving parts
static void ruota_parte_mobile(ObjLoader &loader, const std::string &nome, float cx, float cy, float cz, float rot_gradi, float posa_gradi)
{
   if (posa_gradi == 0.f)
      return;
   const float r = (float)ANGTORAD(rot_gradi);
   const float a = (float)ANGTORAD(posa_gradi);
   const float cr = std::cos(r), sr = std::sin(r);
   const float ca = std::cos(a), sa = std::sin(a);
   auto applica = [&](float &x, float &y, float &z, bool posizione) {
      const float px = posizione ? x - cx : x;
      const float py = posizione ? y - cy : y;
      const float pz = posizione ? z - cz : z;
      const float x1 = px * cr + py * sr; // Rz(-rot)
      const float y1 = -px * sr + py * cr;
      const float y2 = y1 * ca + pz * sa; // RotX(-posa)
      const float z2 = -y1 * sa + pz * ca;
      const float x3 = x1 * cr - y2 * sr; // Rz(rot)
      const float y3 = x1 * sr + y2 * cr;
      x = x3 + (posizione ? cx : 0.f);
      y = y3 + (posizione ? cy : 0.f);
      z = z2 + (posizione ? cz : 0.f);
   };
   for (ObjLoader::Pezzo &p : loader.m_pezzi)
      if (p.nome == nome)
         for (Vertex3D_NoTex2 &v : p.vertici)
         {
            applica(v.x, v.y, v.z, true);
            applica(v.nx, v.ny, v.nz, false);
         }
}

namespace godot {

GeometriaVPX::GeometriaVPX()
{
}

GeometriaVPX::~GeometriaVPX()
{
}

void GeometriaVPX::_bind_methods()
{
	ClassDB::bind_method(D_METHOD("tavolo", "t"), &GeometriaVPX::tavolo);
	ClassDB::bind_method(D_METHOD("forma", "pezzo"), &GeometriaVPX::forma);
	ClassDB::bind_method(D_METHOD("disegno", "pezzo", "passata"), &GeometriaVPX::disegno);
	ClassDB::bind_method(D_METHOD("contorno", "pezzo", "precisione"), &GeometriaVPX::contorno);
	ClassDB::bind_static_method("GeometriaVPX", D_METHOD("filtra_ambiente", "rgb", "w", "h", "w2", "h2", "potenza"), &GeometriaVPX::filtra_ambiente);
	ClassDB::bind_method(D_METHOD("altezza_superficie", "nome", "x", "y"), &GeometriaVPX::altezza_superficie);
	ClassDB::bind_static_method("GeometriaVPX", D_METHOD("distanze", "forme", "camera"), &GeometriaVPX::distanze);
}

void GeometriaVPX::tavolo(const Dictionary &t)
{
	m_tavolo = std::make_unique<PinTable>();
	m_tavolo->m_left = (float)t.get("left", 0.0);
	m_tavolo->m_top = (float)t.get("top", 0.0);
	m_tavolo->m_right = (float)t.get("right", 952.0);
	m_tavolo->m_bottom = (float)t.get("bottom", 2162.0);

	const Array materiali = t.get("materiali", Array());
	for (int i = 0; i < materiali.size(); i++)
	{
		const Dictionary d = materiali[i];
		std::unique_ptr<::Material> m = std::make_unique<::Material>();
		m->m_name = da_godot((String)d.get("name", String("dummyMaterial")));
		m->m_metal = ((int)d.get("type", 0)) == 1;
		m->m_fWrapLighting = (float)d.get("wrap_lighting", m->m_fWrapLighting);
		m->m_fRoughness = (float)d.get("roughness", m->m_fRoughness);
		m->m_fGlossyImageLerp = (float)d.get("glossy_image_lerp", m->m_fGlossyImageLerp);
		m->m_fThickness = (float)d.get("thickness", m->m_fThickness);
		m->m_fEdge = (float)d.get("edge", m->m_fEdge);
		m->m_fEdgeAlpha = (float)d.get("edge_alpha", m->m_fEdgeAlpha);
		m->m_fOpacity = (float)d.get("opacity", m->m_fOpacity);
		m->m_cBase = (uint32_t)(int64_t)d.get("base_color", (int64_t)m->m_cBase);
		m->m_cGlossy = (uint32_t)(int64_t)d.get("glossy_color", (int64_t)m->m_cGlossy);
		m->m_cClearcoat = (uint32_t)(int64_t)d.get("clearcoat_color", (int64_t)m->m_cClearcoat);
		m->m_bOpacityActive = (bool)d.get("is_opacity_active", m->m_bOpacityActive);
		m_tavolo->m_materiali.push_back(std::move(m));
	}

	const Array immagini = t.get("immagini", Array());
	for (int i = 0; i < immagini.size(); i++)
	{
		std::unique_ptr<Texture> tx = std::make_unique<Texture>();
		tx->m_szName = da_godot((String)immagini[i]);
		m_tavolo->m_immagini.push_back(std::move(tx));
	}

	// surfaces and ramps: height lookup for the pieces that rest on them (surface -> height_top, ramp -> its height)
	const Array superfici = t.get("superfici", Array());
	auto muri = std::make_shared<std::vector<std::shared_ptr<Surface>>>();
	auto rampe = std::make_shared<std::vector<std::shared_ptr<Ramp>>>();
	for (int i = 0; i < superfici.size(); i++)
	{
		const Dictionary p = superfici[i];
		const String tipo = p.get("$type", String());
		if (tipo == "surface")
		{
			std::shared_ptr<Surface> s = std::make_shared<Surface>();
			s->m_ptable = m_tavolo.get();
			leggi_superficie(*s, p);
			if (s->m_curve.GetPoints().size() >= 2)
				muri->push_back(s);
		}
		else if (tipo == "ramp")
		{
			std::shared_ptr<Ramp> r = std::make_shared<Ramp>();
			r->m_ptable = m_tavolo.get();
			leggi_rampa(*r, p);
			if (r->m_curve.GetPoints().size() >= 2)
				rampe->push_back(r);
		}
	}
	m_tavolo->m_altezza_superficie = [muri, rampe](const std::string &nome, float x, float y) -> float {
		// as PinTable::GetSurfaceHeight: names ignore the case, "tps_z=<height>" gives the height directly
		if (nome.rfind("tps_z=", 0) == 0)
			return strtof(nome.c_str() + 6, nullptr);
		for (const std::shared_ptr<Surface> &s : *muri)
			if (godot::String::utf8(s->m_name.c_str()).nocasecmp_to(godot::String::utf8(nome.c_str())) == 0)
				return s->m_d.m_heighttop;
		for (const std::shared_ptr<Ramp> &r : *rampe)
			if (godot::String::utf8(r->m_name.c_str()).nocasecmp_to(godot::String::utf8(nome.c_str())) == 0)
				return r->GetSurfaceHeight(x, y);
		return 0.f;
	};
}

Dictionary GeometriaVPX::forma(const Dictionary &pezzo)
{
	Dictionary out;
	Array forme;
	const String tipo = pezzo.get("$type", String());
	if (tipo != "ramp" && tipo != "surface" && tipo != "rubber" && tipo != "flipper" && tipo != "bumper" && tipo != "gate" && tipo != "spinner" && tipo != "hittarget"
	    && tipo != "kicker" && tipo != "trigger" && tipo != "primitive" && tipo != "plunger" && tipo != "light")
	{
		out["errore"] = String("tipo non ancora gestito: ") + tipo;
		out["forme"] = forme;
		return out;
	}
	if (!m_tavolo)
		m_tavolo = std::make_unique<PinTable>();
	ObjLoader loader;
	if (tipo == "ramp")
	{
		Ramp r;
		r.m_ptable = m_tavolo.get();
		leggi_rampa(r, pezzo);
		if (r.m_curve.GetPoints().size() < 2)
		{
			out["errore"] = String("rampa con meno di 2 punti");
			out["forme"] = forme;
			return out;
		}
		r.ExportMesh(loader);
		// Ramp::Render leaves the image off the walls when image_walls is off: the floor is the first part of the indices
		const size_t piano = (size_t)(r.m_numVertices / 2 - 1) * 6;
		if (!r.m_d.m_szImage.empty() && !r.m_d.m_imageWalls && !r.IsHabitrail() && loader.m_pezzi.size() == 1 && loader.m_pezzi[0].indici.size() > piano)
		{
			ObjLoader::Pezzo muri = loader.m_pezzi[0];
			loader.m_pezzi[0].indici.resize(piano);
			muri.indici.erase(muri.indici.begin(), muri.indici.begin() + (ptrdiff_t)piano);
			loader.m_pezzi.push_back(muri);
		}
	}
	else if (tipo == "surface")
	{
		Surface s;
		s.m_ptable = m_tavolo.get();
		leggi_superficie(s, pezzo);
		if (s.m_curve.GetPoints().size() < 2)
		{
			out["errore"] = String("muro con meno di 2 punti");
			out["forme"] = forme;
			return out;
		}
		// Surface::Render draws the sides and the top with their own material and image; the OBJ export of VPX writes one
		// object with the material of the top only. So the two parts are exported one at a time (28/12/2026)
		const bool fianchi = s.m_d.m_sideVisible, tetto = s.m_d.m_topBottomVisible;
		for (int parte = 0; parte < 2; parte++)
		{
			if (!(parte == 0 ? fianchi : tetto))
				continue;
			s.m_d.m_sideVisible = parte == 0;
			s.m_d.m_topBottomVisible = parte == 1;
			const size_t prima = loader.m_pezzi.size();
			s.ExportMesh(loader);
			for (size_t i = prima; i < loader.m_pezzi.size(); i++)
			{
				loader.m_pezzi[i].materiale = parte == 0 ? s.m_d.m_szSideMaterial : s.m_d.m_szTopMaterial;
				loader.m_pezzi[i].immagine = parte == 0 ? s.m_d.m_szSideImage : s.m_d.m_szImage;
			}
		}
	}
	else if (tipo == "rubber")
	{
		Rubber r;
		r.m_ptable = m_tavolo.get();
		leggi_gomma(r, pezzo);
		if (r.m_curve.GetPoints().size() < 2)
		{
			out["errore"] = String("gomma con meno di 2 punti");
			out["forme"] = forme;
			return out;
		}
		r.ExportMesh(loader);
	}
	else if (tipo == "flipper")
	{
		Flipper f;
		f.m_ptable = m_tavolo.get();
		leggi_paletta(f, pezzo);
		f.ExportMesh(loader);
	}
	else if (tipo == "bumper")
	{
		Bumper b;
		b.m_ptable = m_tavolo.get();
		leggi_bumper(b, pezzo);
		b.ExportMesh(loader);
		// optional "posa": z shift of the ring shape only (negative = down)
		if (pezzo.has("posa"))
		{
			const float posa = (float)pezzo.get("posa", 0.0);
			for (ObjLoader::Pezzo &p : loader.m_pezzi)
				if (p.nome.size() >= 4 && p.nome.compare(p.nome.size() - 4, 4, "Ring") == 0)
					for (Vertex3D_NoTex2 &v : p.vertici)
						v.z += posa;
		}
	}
	else if (tipo == "gate")
	{
		Gate gt;
		gt.m_ptable = m_tavolo.get();
		leggi_gate(gt, pezzo);
		gt.ExportMesh(loader);
		// Gate::Render scales the wire by m_length, the OBJ export of VPX does not (it writes a wire 1 unit wide):
		// what the player sees is the judge, so the scale is applied here (28/12/2026)
		const float gz = gt.m_baseHeight + gt.m_d.m_height;
		for (ObjLoader::Pezzo &p : loader.m_pezzi)
			if (p.nome == gt.m_name + "Wire")
				for (Vertex3D_NoTex2 &v : p.vertici)
				{
					v.x = gt.m_d.m_vCenter.x + (v.x - gt.m_d.m_vCenter.x) * gt.m_d.m_length;
					v.y = gt.m_d.m_vCenter.y + (v.y - gt.m_d.m_vCenter.y) * gt.m_d.m_length;
					v.z = gz + (v.z - gz) * gt.m_d.m_length;
				}
			else // the bracket has no image and VPX leaves its coordinates unwritten: whatever was in memory (28/12/2026)
				for (Vertex3D_NoTex2 &v : p.vertici)
					v.tu = v.tv = 0.f;
		// optional "posa": angle of the moving wire in degrees; a two way gate turns the other way (Gate::Render)
		if (pezzo.has("posa"))
			ruota_parte_mobile(loader, gt.m_name + "Wire", gt.m_d.m_vCenter.x, gt.m_d.m_vCenter.y, gz, gt.m_d.m_rotation,
			    (float)pezzo.get("posa", 0.0) * (gt.m_d.m_twoWay ? -1.f : 1.f));
	}
	else if (tipo == "spinner")
	{
		Spinner sp;
		sp.m_ptable = m_tavolo.get();
		leggi_spinner(sp, pezzo);
		// optional "posa": angle of the moving plate in degrees. The original UpdatePlate clamps its angle between the two
		// limits: with both limits on the wanted angle it turns the plate by itself
		if (pezzo.has("posa"))
			sp.m_d.m_angleMin = sp.m_d.m_angleMax = (float)pezzo.get("posa", 0.0);
		sp.ExportMesh(loader);
	}
	else if (tipo == "light")
	{
		// only the bulb (glass and socket): Light::RenderSetup, parts/light.cpp 304-348. Its two materials are fixed (materiali_pro.gd)
		if ((bool)pezzo.get("show_bulb_mesh", false))
		{
			const Dictionary c = pezzo.get("center", Dictionary());
			const float x = (float)c.get("x", 0.0), y = (float)c.get("y", 0.0), r = (float)pezzo.get("mesh_radius", 20.0);
			const float z = m_tavolo->GetSurfaceHeight(da_godot((String)pezzo.get("surface", String())), x, y);
			const std::string nome = da_godot((String)pezzo.get("name", String()));
			auto metti = [&](const char *fine, const char *materiale, const Vertex3D_NoTex2 *v, unsigned int nv, const WORD *ind, unsigned int ni)
			{
				ObjLoader::Pezzo p;
				p.nome = nome + fine;
				p.materiale = materiale;
				p.vertici.assign(v, v + nv);
				for (Vertex3D_NoTex2 &q : p.vertici)
				{
					q.x = q.x * r + x;
					q.y = q.y * r + y;
					q.z = q.z * r + z;
				}
				p.indici.assign(ind, ind + ni);
				loader.m_pezzi.push_back(p);
			};
			metti("Zoccolo", "::zoccolo", bulbSocket, bulbSocketNumVertices, bulbSocketIndices, bulbSocketNumFaces);
			metti("Vetro", "::vetro", bulbLight, bulbLightNumVertices, bulbLightIndices, bulbLightNumFaces);
		}
	}
	else if (tipo == "kicker")
	{
		Kicker k;
		k.m_ptable = m_tavolo.get();
		leggi_kicker(k, pezzo);
		k.ExportMesh(loader);
	}
	else if (tipo == "trigger")
	{
		Trigger tr;
		tr.m_ptable = m_tavolo.get();
		leggi_trigger(tr, pezzo);
		tr.ExportMesh(loader);
		// optional "posa": z shift of the trigger vertices (negative = down)
		if (pezzo.has("posa"))
		{
			const float posa = (float)pezzo.get("posa", 0.0);
			for (ObjLoader::Pezzo &p : loader.m_pezzi)
				for (Vertex3D_NoTex2 &v : p.vertici)
					v.z += posa;
		}
	}
	else if (tipo == "plunger")
	{
		Plunger pl;
		pl.m_ptable = m_tavolo.get();
		leggi_plunger(pl, pezzo);
		// RenderSetup builds all the frames of the stroke: the 0th is the tip at center.y, the last at center.y - stroke.
		// "posa" is the tip y in VPX units; without it the parked position y - stroke + park_position * stroke
		Plunger::Renderer renderer;
		pl.RenderSetup(&renderer);
		const int cframes = pl.m_cframes;
		const float corsa = pl.m_d.m_stroke;
		const float y = pl.m_d.m_v.y;
		const float posa = pezzo.has("posa") ? (float)pezzo.get("posa", 0.0) : y - corsa + pl.m_d.m_parkPosition * corsa;
		int fotogramma = 0;
		if (cframes > 1 && corsa != 0.f)
			fotogramma = (int)((posa - y) / (-corsa) * (float)(cframes - 1) + 0.5f);
		fotogramma = std::max(0, std::min(fotogramma, cframes - 1));
		if (pl.m_meshBuffer && pl.m_meshBuffer->m_vb && pl.m_meshBuffer->m_ib)
		{
			ObjLoader::Pezzo p;
			p.nome = pl.m_name;
			const int v0 = fotogramma * pl.m_vtsPerFrame;
			const int i0 = fotogramma * pl.m_indicesPerFrame;
			const std::vector<Vertex3D_NoTex2> &vv = pl.m_meshBuffer->m_vb->m_vert;
			const std::vector<unsigned int> &ii = pl.m_meshBuffer->m_ib->m_ind;
			if (v0 >= 0 && v0 + pl.m_vtsPerFrame <= (int)vv.size())
				p.vertici.assign(vv.begin() + v0, vv.begin() + v0 + pl.m_vtsPerFrame);
			if (i0 >= 0 && i0 + pl.m_indicesPerFrame <= (int)ii.size())
			{
				p.indici.resize((size_t)pl.m_indicesPerFrame);
				for (int i = 0; i < pl.m_indicesPerFrame; i++)
					p.indici[(size_t)i] = ii[(size_t)(i0 + i)] - (unsigned int)v0;
			}
			loader.m_pezzi.push_back(std::move(p));
		}
	}
	else if (tipo == "primitive")
	{
		Primitive pr;
		pr.m_ptable = m_tavolo.get();
		leggi_primitive(pr, pezzo);
		if (pr.m_d.m_use3DMesh)
		{
			if (!leggi_mesh_primitive(pr, pezzo))
			{
				out["errore"] = String("primitiva senza mesh");
				out["forme"] = forme;
				return out;
			}
		}
		else
			pr.CalculateBuiltinOriginal();
		pr.ExportMesh(loader);
	}
	else // hittarget
	{
		HitTarget h;
		h.m_ptable = m_tavolo.get();
		leggi_hittarget(h, pezzo);
		h.ExportMesh(loader);
		// optional "posa": drop targets move in z (negative = down), the others tilt around X by posa degrees before
		// rot_z and the translation (Size * RotX(posa) * RotZ * Translate, as HitTarget::Render of VPX)
		if (pezzo.has("posa"))
		{
			const float posa = (float)pezzo.get("posa", 0.0);
			const bool cade = h.m_d.m_targetType == DropTargetBeveled || h.m_d.m_targetType == DropTargetSimple || h.m_d.m_targetType == DropTargetFlatSimple;
			const float px = h.m_d.m_vPosition.x, py = h.m_d.m_vPosition.y, pz = h.m_d.m_vPosition.z;
			const float rot = (float)ANGTORAD(h.m_d.m_rotZ);
			const Matrix3D rz = Matrix3D::MatrixRotateZ(rot);
			const Matrix3D rzInv = Matrix3D::MatrixRotateZ(-rot);
			const Matrix3D rx = Matrix3D::MatrixRotateX((float)ANGTORAD(posa));
			for (ObjLoader::Pezzo &p : loader.m_pezzi)
				for (Vertex3D_NoTex2 &v : p.vertici)
				{
					if (cade)
					{
						v.z += posa;
					}
					else
					{
						const Vertex3Ds pos = rz * (rx * (rzInv * Vertex3Ds(v.x - px, v.y - py, v.z - pz)));
						v.x = pos.x + px;
						v.y = pos.y + py;
						v.z = pos.z + pz;
						const Vertex3Ds nor = rz * (rx * (rzInv * Vertex3Ds(v.nx, v.ny, v.nz)));
						v.nx = nor.x;
						v.ny = nor.y;
						v.nz = nor.z;
					}
				}
		}
	}
	// The OBJ export names the material only at the bracket: plate and wire inherit it, or stay without (28/12/2026)
	if (tipo == "gate" || tipo == "spinner" || tipo == "plunger")
		for (ObjLoader::Pezzo &p : loader.m_pezzi)
			p.materiale = da_godot((String)pezzo.get("material", String()));
	// The OBJ export never names the image of these parts, their Render uses it (28/12/2026)
	if (tipo == "ramp" || tipo == "rubber" || tipo == "flipper" || tipo == "hittarget" || tipo == "primitive" || tipo == "spinner" || tipo == "plunger")
	{
		const std::string immagine = da_godot((String)pezzo.get("image", String()));
		for (size_t i = 0; i < loader.m_pezzi.size(); i++)
		{
			ObjLoader::Pezzo &p = loader.m_pezzi[i];
			if (tipo == "spinner" && p.nome.size() >= 7 && p.nome.compare(p.nome.size() - 7, 7, "Bracket") == 0)
				p.materiale = "::staffa"; // Spinner::Render has its own metal for the bracket (materiali_pro.gd)
			else if (!(tipo == "ramp" && i > 0)) // 1 = the walls without image, split above
				p.immagine = immagine;
		}
	}
	for (const ObjLoader::Pezzo &p : loader.m_pezzi)
	{
		Dictionary f;
		f["nome"] = String(p.nome.c_str());
		f["materiale"] = String(p.materiale.c_str());
		f["immagine"] = String(p.immagine.c_str());
		PackedVector3Array vertici, normali;
		PackedVector2Array uv;
		PackedInt32Array indici;
		vertici.resize((int64_t)p.vertici.size());
		normali.resize((int64_t)p.vertici.size());
		uv.resize((int64_t)p.vertici.size());
		for (size_t i = 0; i < p.vertici.size(); i++)
		{
			const Vertex3D_NoTex2 &v = p.vertici[i];
			vertici.set((int64_t)i, Vector3(v.x, v.y, v.z));
			normali.set((int64_t)i, Vector3(v.nx, v.ny, v.nz));
			uv.set((int64_t)i, Vector2(v.tu, v.tv));
		}
		indici.resize((int64_t)p.indici.size());
		for (size_t i = 0; i < p.indici.size(); i++)
			indici.set((int64_t)i, (int32_t)p.indici[i]);
		f["vertici"] = vertici;
		f["normali"] = normali;
		f["uv"] = uv;
		f["indici"] = indici;
		forme.push_back(f);
	}
	out["errore"] = String();
	out["forme"] = forme;
	return out;
}

PackedFloat32Array GeometriaVPX::filtra_ambiente(const PackedFloat32Array &rgb, int w, int h, int w2, int h2, float potenza)
{
	PackedFloat32Array out;
	if (w <= 0 || h <= 0 || w2 <= 0 || h2 <= 0 || rgb.size() < (int64_t)w * h * 3)
		return out;
	const float pi = 3.14159265f;
	std::vector<float> dir((size_t)w * h * 4); // direction and solid angle of every pixel
	for (int y = 0; y < h; y++)
		for (int x = 0; x < w; x++)
		{
			const float t = ((float)y + 0.5f) / (float)h * pi, f = (((float)x + 0.5f) / (float)w - 0.5f) * 2.f * pi;
			float *const d = &dir[((size_t)y * w + x) * 4];
			d[0] = sinf(t) * cosf(f);
			d[1] = sinf(t) * sinf(f);
			d[2] = cosf(t);
			d[3] = sinf(t);
		}
	out.resize((int64_t)w2 * h2 * 3);
	const float *const src = rgb.ptr();
	float *const dst = out.ptrw();
	for (int y = 0; y < h2; y++)
		for (int x = 0; x < w2; x++)
		{
			const float t = ((float)y + 0.5f) / (float)h2 * pi, f = (((float)x + 0.5f) / (float)w2 - 0.5f) * 2.f * pi;
			const float a = sinf(t) * cosf(f), b = sinf(t) * sinf(f), c = cosf(t);
			float s[3] = { 0.f, 0.f, 0.f }, somma = 0.f;
			for (size_t i = 0; i < (size_t)w * h; i++)
			{
				const float *const d = &dir[i * 4];
				const float k = a * d[0] + b * d[1] + c * d[2];
				if (k <= 0.f)
					continue;
				const float peso = d[3] * (potenza == 1.f ? k : powf(k, potenza));
				somma += peso;
				for (int j = 0; j < 3; j++)
					s[j] += peso * src[i * 3 + j];
			}
			for (int j = 0; j < 3; j++)
				dst[((size_t)y * w2 + x) * 3 + j] = somma > 0.f ? s[j] / somma : 0.f;
		}
	return out;
}

float GeometriaVPX::altezza_superficie(const String &nome, float x, float y) const
{
	return m_tavolo ? m_tavolo->GetSurfaceHeight(da_godot(nome), x, y) : 0.f;
}

template <class Disegnatore>
static void disegna(Disegnatore &d, int passata, SurRaccolta &foglio)
{
	VpxEditorFinto editor;
	PinTableWnd finestra;
	finestra.m_vpxEditor = &editor;
	d.m_editor = &finestra;
	if (passata == 1)
		d.UIRenderPass1(&foglio);
	else
		d.UIRenderPass2(&foglio);
}

// the strokes that the VPX editor drawing extracts (UIRenderPass1 = passata 1, UIRenderPass2 = passata 2) give to Sur
Array GeometriaVPX::disegno(const Dictionary &pezzo, int passata)
{
	Array out;
	if (passata != 1 && passata != 2)
		return out;
	const String tipo = pezzo.get("$type", String());
	if (!m_tavolo)
		m_tavolo = std::make_unique<PinTable>();
	SurRaccolta foglio;
	if (tipo == "bumper")
	{
		Bumper b;
		b.m_ptable = m_tavolo.get();
		leggi_bumper(b, pezzo);
		BumperWinUIPart d;
		d.m_bumper = &b;
		disegna(d, passata, foglio);
	}
	else if (tipo == "flipper")
	{
		Flipper f;
		f.m_ptable = m_tavolo.get();
		leggi_paletta(f, pezzo);
		FlipperWinUIPart d;
		d.m_flipper = &f;
		disegna(d, passata, foglio);
	}
	else if (tipo == "gate")
	{
		Gate gt;
		gt.m_ptable = m_tavolo.get();
		leggi_gate(gt, pezzo);
		GateWinUIPart d;
		d.m_gate = &gt;
		disegna(d, passata, foglio);
	}
	else if (tipo == "hittarget")
	{
		HitTarget h;
		h.m_ptable = m_tavolo.get();
		leggi_hittarget(h, pezzo);
		std::vector<Vertex2D> prova;
		h.GetEditorWireframe(prova);
		if (prova.empty())
		{
			h.SetMeshType(h.m_d.m_targetType);
			h.TransformVertices();
		}
		HitTargetWinUIPart d;
		d.m_hittarget = &h;
		disegna(d, passata, foglio);
	}
	else if (tipo == "kicker")
	{
		Kicker k;
		k.m_ptable = m_tavolo.get();
		leggi_kicker(k, pezzo);
		KickerWinUIPart d;
		d.m_kicker = &k;
		disegna(d, passata, foglio);
	}
	else if (tipo == "plunger")
	{
		Plunger pl;
		pl.m_ptable = m_tavolo.get();
		leggi_plunger(pl, pezzo);
		PlungerWinUIPart d;
		d.m_plunger = &pl;
		disegna(d, passata, foglio);
	}
	else if (tipo == "primitive")
	{
		Primitive pr;
		pr.m_ptable = m_tavolo.get();
		leggi_primitive(pr, pezzo);
		if (pr.m_d.m_use3DMesh)
		{
			if (!leggi_mesh_primitive(pr, pezzo))
				return Array();
		}
		else
			pr.CalculateBuiltinOriginal();
		PrimitiveWinUIPart d;
		d.m_primitive = &pr;
		disegna(d, passata, foglio);
	}
	else if (tipo == "ramp")
	{
		Ramp r;
		r.m_ptable = m_tavolo.get();
		leggi_rampa(r, pezzo);
		if (r.m_curve.GetPoints().size() < 2)
			return Array();
		RampWinUIPart d;
		d.m_ramp = &r;
		disegna(d, passata, foglio);
	}
	else if (tipo == "rubber")
	{
		Rubber r;
		r.m_ptable = m_tavolo.get();
		leggi_gomma(r, pezzo);
		if (r.m_curve.GetPoints().size() < 2)
			return Array();
		r.m_d.m_showInEditor = (bool)pezzo.get("show_in_editor", false);
		RubberWinUIPart d;
		d.m_rubber = &r;
		disegna(d, passata, foglio);
	}
	else if (tipo == "spinner")
	{
		Spinner sp;
		sp.m_ptable = m_tavolo.get();
		leggi_spinner(sp, pezzo);
		SpinnerWinUIPart d;
		d.m_spinner = &sp;
		disegna(d, passata, foglio);
	}
	else if (tipo == "surface")
	{
		Surface s;
		s.m_ptable = m_tavolo.get();
		leggi_superficie(s, pezzo);
		if (s.m_curve.GetPoints().size() < 3)
			return Array();
		s.m_d.m_displayTexture = (bool)pezzo.get("ui_show_texture", false);
		SurfaceWinUIPart d;
		d.m_surface = &s;
		disegna(d, passata, foglio);
	}
	else if (tipo == "ball")
	{
		Ball b;
		b.m_ptable = m_tavolo.get();
		leggi_ball(b, pezzo);
		BallWinUIPart d;
		d.m_ball = &b;
		disegna(d, passata, foglio);
	}
	else if (tipo == "decal")
	{
		Decal dc;
		dc.m_ptable = m_tavolo.get();
		leggi_decal(dc, pezzo);
		DecalWinUIPart d;
		d.m_decal = &dc;
		disegna(d, passata, foglio);
	}
	else if (tipo == "dispreel")
	{
		DispReel dr;
		dr.m_ptable = m_tavolo.get();
		leggi_dispreel(dr, pezzo);
		DispReelWinUIPart d;
		d.m_dispreel = &dr;
		disegna(d, passata, foglio);
	}
	else if (tipo == "flasher")
	{
		Flasher fl;
		fl.m_ptable = m_tavolo.get();
		leggi_flasher(fl, pezzo);
		FlasherWinUIPart d;
		d.m_flasher = &fl;
		disegna(d, passata, foglio);
	}
	else if (tipo == "light")
	{
		Light li;
		li.m_ptable = m_tavolo.get();
		leggi_light(li, pezzo);
		LightWinUIPart d;
		d.m_light = &li;
		disegna(d, passata, foglio);
	}
	else if (tipo == "lightseq")
	{
		LightSeq ls;
		ls.m_ptable = m_tavolo.get();
		leggi_lightseq(ls, pezzo);
		LightSeqWinUIPart d;
		d.m_lightseq = &ls;
		disegna(d, passata, foglio);
	}
	else if (tipo == "textbox")
	{
		Textbox tb;
		tb.m_ptable = m_tavolo.get();
		leggi_textbox(tb, pezzo);
		TextboxWinUIPart d;
		d.m_textbox = &tb;
		disegna(d, passata, foglio);
	}
	else if (tipo == "timer")
	{
		Timer ti;
		ti.m_ptable = m_tavolo.get();
		leggi_timer(ti, pezzo);
		TimerWinUIPart d;
		d.m_timer = &ti;
		disegna(d, passata, foglio);
	}
	else if (tipo == "trigger")
	{
		Trigger t;
		t.m_ptable = m_tavolo.get();
		leggi_trigger(t, pezzo);
		if (t.m_d.m_shape != TriggerStar && t.m_d.m_shape != TriggerButton && t.m_curve.GetPoints().size() < 3)
			return Array();
		TriggerWinUIPart d;
		d.m_trigger = &t;
		disegna(d, passata, foglio);
	}
	else
		return out;
	for (const Tratto &tr : foglio.tratti)
	{
		Dictionary o;
		o["t"] = tr.tipo;
		PackedVector2Array punti;
		punti.resize((int64_t)tr.punti.size());
		for (size_t i = 0; i < tr.punti.size(); i++)
			punti.set((int64_t)i, Vector2(tr.punti[i].x, tr.punti[i].y));
		o["p"] = punti;
		o["r"] = tr.raggio;
		o["riempi"] = tr.riempi;
		o["bordo"] = tr.bordo;
		o["spessore"] = tr.spessore;
		o["tratteggio"] = tr.tratteggio;
		o["immagine"] = String::utf8(tr.immagine.c_str());
		o["rett"] = Rect2(tr.rett[0], tr.rett[1], tr.rett[2] - tr.rett[0], tr.rett[3] - tr.rett[1]);
		o["colpibile"] = tr.colpibile;
		out.push_back(o);
	}
	return out;
}

Dictionary GeometriaVPX::contorno(const Dictionary &pezzo, float precisione)
{
	Dictionary out;
	const String tipo = pezzo.get("$type", String());
	if (tipo == "surface" || tipo == "trigger" || tipo == "light" || tipo == "flasher")
	{
		Surface padrone;            // a curve always has an owner; closed curves are the same for every part
		DragPointCurve &curva = padrone.m_curve;
		leggi_punti(curva, pezzo);
		if (curva.GetPoints().size() < 3)
		{
			out["errore"] = String("contorno con meno di 3 punti");
			return out;
		}
		std::vector<RenderVertex> vv;
		curva.GetRgVertex(vv);            // same call as Trigger::PhysicSetup (parts/trigger.cpp)
		NormalizeWindingOrder(vv);
		PackedVector2Array contorno;
		contorno.resize((int64_t)vv.size());
		for (size_t i = 0; i < vv.size(); i++)
			contorno.set((int64_t)i, Vector2(vv[i].x, vv[i].y));
		out["errore"] = String();
		out["contorno"] = contorno;
		return out;
	}
	if (tipo != "ramp")
	{
		out["errore"] = String("tipo non ancora gestito: ") + tipo;
		return out;
	}
	if (!m_tavolo)
		m_tavolo = std::make_unique<PinTable>();
	Ramp r;
	r.m_ptable = m_tavolo.get();
	leggi_rampa(r, pezzo);
	if (r.m_curve.GetPoints().size() < 2)
	{
		out["errore"] = String("rampa con meno di 2 punti");
		return out;
	}
	int n = 0;
	float *altezze = nullptr;
	bool *croci = nullptr;
	Vertex2D *centri = nullptr;
	Vertex2D *rgv = r.GetRampVertex(n, &altezze, &croci, nullptr, &centri, precisione, false);

	PackedVector2Array contorno, centriOut;
	PackedFloat32Array altezzeOut;
	PackedByteArray crociOut;
	contorno.resize((int64_t)n * 2);
	altezzeOut.resize(n);
	crociOut.resize(n);
	centriOut.resize(n);
	for (int i = 0; i < n * 2; i++)
		contorno.set(i, Vector2(rgv[i].x, rgv[i].y));
	for (int i = 0; i < n; i++)
	{
		altezzeOut.set(i, altezze[i]);
		crociOut.set(i, croci[i] ? 1 : 0);
		centriOut.set(i, Vector2(centri[i].x, centri[i].y));
	}
	delete[] rgv;
	delete[] altezze;
	delete[] croci;
	delete[] centri;

	out["errore"] = String();
	out["contorno"] = contorno;
	out["altezze"] = altezzeOut;
	out["croci"] = crociOut;
	out["centri"] = centriOut;
	return out;
}

PackedFloat32Array GeometriaVPX::distanze(const Array &forme, const Dictionary &camera)
{
	PackedFloat32Array out;
	const int w = (int)camera.get("w", 0);
	const int h = (int)camera.get("h", 0);
	if (w <= 0 || h <= 0)
		return out;
	const double k = (double)camera.get("k", 0.0);
	const double cx = (double)camera.get("cx", 0.0);
	const double cy = (double)camera.get("cy", 0.0);
	const double cz = (double)camera.get("cz", 0.0);
	out.resize((int64_t)w * (int64_t)h);
	out.fill(1e9f);
	float *dst = out.ptrw();
	const double invkcz = 1.0 / (k * cz);
	for (int fi = 0; fi < forme.size(); fi++)
	{
		const Dictionary f = forme[fi];
		const PackedVector3Array vertici = f.get("vertici", PackedVector3Array());
		const PackedInt32Array indici = f.get("indici", PackedInt32Array());
		const int nv = vertici.size();
		// optional photo of the shape alone (RGBA8) with its rectangle: only the pixels it fills completely count
		const PackedByteArray foto = f.get("foto_sola", PackedByteArray());
		const Rect2i rf = f.get("foto_dove", Rect2i());
		const bool scelti = f.has("foto_sola");
		if (scelti && foto.size() < (int64_t)rf.size.x * rf.size.y * 4)
			continue;
		for (int t = 0; t + 2 < indici.size(); t += 3)
		{
			const int i0 = indici[t], i1 = indici[t + 1], i2 = indici[t + 2];
			if (i0 < 0 || i1 < 0 || i2 < 0 || i0 >= nv || i1 >= nv || i2 >= nv)
				continue;
			const Vector3 vv[3] = {vertici[i0], vertici[i1], vertici[i2]};
			double px[3], py[3], invd[3];
			bool ok = true;
			for (int j = 0; j < 3; j++)
			{
				const double dz = cz - (double)vv[j].z;
				if (dz <= 0.0)
				{
					ok = false;
					break;
				}
				const double ff = k * cz / dz;
				px[j] = w * 0.5 + ((double)vv[j].x - cx) * ff;
				py[j] = h * 0.5 + ((double)vv[j].y - cy) * ff;
				invd[j] = 1.0 / dz;
			}
			if (!ok)
				continue;
			const double den = (px[1] - px[0]) * (py[2] - py[0]) - (py[1] - py[0]) * (px[2] - px[0]);
			if (std::fabs(den) * 0.5 < 1e-9)
				continue;
			const double minx = std::min(px[0], std::min(px[1], px[2]));
			const double maxx = std::max(px[0], std::max(px[1], px[2]));
			const double miny = std::min(py[0], std::min(py[1], py[2]));
			const double maxy = std::max(py[0], std::max(py[1], py[2]));
			int x0 = (int)std::floor(minx), x1 = (int)std::floor(maxx);
			int y0 = (int)std::floor(miny), y1 = (int)std::floor(maxy);
			if (x0 < 0)
				x0 = 0;
			if (y0 < 0)
				y0 = 0;
			if (x1 > w - 1)
				x1 = w - 1;
			if (y1 > h - 1)
				y1 = h - 1;
			for (int y = y0; y <= y1; y++)
			{
				const double sy = (double)y + 0.5;
				for (int x = x0; x <= x1; x++)
				{
					const double sx = (double)x + 0.5;
					const double b0 = ((px[1] - sx) * (py[2] - sy) - (py[1] - sy) * (px[2] - sx)) / den;
					const double b1 = ((px[2] - sx) * (py[0] - sy) - (py[2] - sy) * (px[0] - sx)) / den;
					const double b2 = 1.0 - b0 - b1;
					if (b0 < -1e-9 || b1 < -1e-9 || b2 < -1e-9)
						continue;
					if (scelti && (!rf.has_point(Vector2i(x, y)) || foto[((int64_t)(y - rf.position.y) * rf.size.x + x - rf.position.x) * 4 + 3] < 254))
						continue;
					const double iw = b0 * invd[0] + b1 * invd[1] + b2 * invd[2];
					if (iw <= 0.0)
						continue;
					const double ww = 1.0 / iw;
					const double dx = (sx - w * 0.5) * invkcz;
					const double dy = (sy - h * 0.5) * invkcz;
					const double d = ww * std::sqrt(1.0 + dx * dx + dy * dy);
					float &cell = dst[(int64_t)y * w + x];
					if (d < (double)cell)
						cell = (float)d;
				}
			}
		}
	}
	return out;
}

}
