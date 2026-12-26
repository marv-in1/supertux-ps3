//  PS3 RSXGL/EGL context and runtime capability probe.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.

#pragma once

#include <config.h>

#ifdef SUPERTUX_PS3_RSXGL

#include <EGL/egl.h>

#include "math/size.hpp"

class RsxglContext final
{
public:
  RsxglContext();
  ~RsxglContext();

  Size get_size() const { return m_size; }
  void swap_buffers();

private:
  void initialize();
  void probe_capabilities();
  void cleanup();

private:
  EGLDisplay m_display;
  EGLSurface m_surface;
  EGLContext m_context;
  Size m_size;
  bool m_callback_registered;

  RsxglContext(const RsxglContext&) = delete;
  RsxglContext& operator=(const RsxglContext&) = delete;
};

#endif
