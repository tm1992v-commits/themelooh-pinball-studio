// SPDX-License-Identifier: GPL-3.0-or-later
// OUR OWN minimal stand-in, written by us (28/12/2026) for drawing sheet collecting the strokes of the VPX editor
// extracts instead of drawing them.
#pragma once
#include "core/stdafx.h"

typedef const Texture *HBITMAP;

struct Tratto
{
   int tipo = 0;
   std::vector<Vertex2D> punti;
   float raggio = 0.f;
   int riempi = -1, bordo = -1, spessore = 0;
   bool tratteggio = false;
   std::string immagine;
   float rett[4] = {0, 0, 0, 0};
   bool colpibile = false;
};

class Sur
{
public:
   virtual ~Sur() = default;
   virtual void Line(float x1, float y1, float x2, float y2) = 0;
   virtual void Rectangle(float x1, float y1, float x2, float y2) = 0;
   virtual void Ellipse(float x, float y, float raggio) = 0;
   virtual void Ellipse2(float x, float y, int raggio) = 0;
   virtual void Polygon(const Vertex2D *p, int n) = 0;
   virtual void Polygon(const std::vector<RenderVertex> &v) = 0;
   virtual void PolygonImage(const std::vector<RenderVertex> &v, HBITMAP img, float l, float t, float r, float b, int w, int h) = 0;
   virtual void Polyline(const Vertex2D *p, int n) = 0;
   virtual void Lines(const Vertex2D *p, int coppie) = 0;
   virtual void Arc(float x, float y, float raggio, float x1, float y1, float x2, float y2) = 0;
   virtual void SetObject(const void *o) = 0;
   virtual void SetFillColor(int c) = 0;
   virtual void SetBorderColor(int c, bool tratteggio, int spessore) = 0;
   virtual void SetLineColor(int c, bool tratteggio, int spessore) = 0;
};

class SurRaccolta final : public Sur
{
   int m_riempi = -1, m_bordo = -1, m_linea = -1;
   int m_spessoreBordo = 0, m_spessoreLinea = 0;
   bool m_tratteggioBordo = false, m_tratteggioLinea = false;
   bool m_colpibile = false;

   static void copia(std::vector<Vertex2D> &dst, const Vertex2D *p, int n)
   {
      if (p == nullptr || n <= 0)
         return;
      dst.reserve((size_t)n);
      for (int i = 0; i < n; i++)
         dst.emplace_back(p[i].x, p[i].y);
   }
   static void copia(std::vector<Vertex2D> &dst, const std::vector<RenderVertex> &v)
   {
      dst.reserve(v.size());
      for (const RenderVertex &rv : v)
         dst.emplace_back(rv.x, rv.y);
   }
   void linea(Tratto &t) const
   {
      t.bordo = m_linea;
      t.tratteggio = m_tratteggioLinea;
      t.spessore = m_spessoreLinea;
   }
   void riempimento(Tratto &t) const
   {
      t.riempi = m_riempi;
      t.bordo = m_bordo;
      t.tratteggio = m_tratteggioBordo;
      t.spessore = m_spessoreBordo;
   }
   void aggiungi(Tratto &t)
   {
      if (t.punti.empty())
         return;
      t.colpibile = m_colpibile;
      tratti.push_back(std::move(t));
   }

public:
   std::vector<Tratto> tratti;

   void Line(float x1, float y1, float x2, float y2) override
   {
      Tratto t;
      t.tipo = 0;
      t.punti.emplace_back(x1, y1);
      t.punti.emplace_back(x2, y2);
      linea(t);
      aggiungi(t);
   }
   void Rectangle(float x1, float y1, float x2, float y2) override
   {
      Tratto t;
      t.tipo = 8;
      t.punti.emplace_back(x1, y1);
      t.punti.emplace_back(x2, y2);
      riempimento(t);
      aggiungi(t);
   }
   void Ellipse(float x, float y, float raggio) override
   {
      Tratto t;
      t.tipo = 2;
      t.punti.emplace_back(x, y);
      t.raggio = raggio;
      riempimento(t);
      aggiungi(t);
   }
   void Ellipse2(float x, float y, int raggio) override
   {
      Tratto t;
      t.tipo = 3;
      t.punti.emplace_back(x, y);
      t.raggio = (float)raggio;
      riempimento(t);
      aggiungi(t);
   }
   void Polygon(const Vertex2D *p, int n) override
   {
      Tratto t;
      t.tipo = 1;
      copia(t.punti, p, n);
      riempimento(t);
      aggiungi(t);
   }
   void Polygon(const std::vector<RenderVertex> &v) override
   {
      Tratto t;
      t.tipo = 1;
      copia(t.punti, v);
      riempimento(t);
      aggiungi(t);
   }
   void PolygonImage(const std::vector<RenderVertex> &v, HBITMAP img, float l, float top, float r, float b, int w, int h) override
   {
      (void)w;
      (void)h;
      Tratto t;
      t.tipo = 7;
      copia(t.punti, v);
      if (img != nullptr)
         t.immagine = img->m_szName;
      t.rett[0] = l;
      t.rett[1] = top;
      t.rett[2] = r;
      t.rett[3] = b;
      riempimento(t);
      aggiungi(t);
   }
   void Polyline(const Vertex2D *p, int n) override
   {
      Tratto t;
      t.tipo = 4;
      copia(t.punti, p, n);
      linea(t);
      aggiungi(t);
   }
   void Lines(const Vertex2D *p, int coppie) override
   {
      Tratto t;
      t.tipo = 5;
      copia(t.punti, p, coppie * 2);
      linea(t);
      aggiungi(t);
   }
   void Arc(float x, float y, float raggio, float x1, float y1, float x2, float y2) override
   {
      Tratto t;
      t.tipo = 6;
      t.punti.emplace_back(x, y);
      t.punti.emplace_back(x1, y1);
      t.punti.emplace_back(x2, y2);
      t.raggio = raggio;
      linea(t);
      aggiungi(t);
   }
   void SetObject(const void *o) override { m_colpibile = o != nullptr; }
   void SetFillColor(int c) override { m_riempi = c; }
   void SetBorderColor(int c, bool tratteggio, int spessore) override
   {
      m_bordo = c;
      m_tratteggioBordo = tratteggio;
      m_spessoreBordo = spessore;
   }
   void SetLineColor(int c, bool tratteggio, int spessore) override
   {
      m_linea = c;
      m_tratteggioLinea = tratteggio;
      m_spessoreLinea = spessore;
   }
};
