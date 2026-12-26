//  PS3 RSXGL/EGL context and runtime capability probe.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.

#include "ps3/rsxgl_context.hpp"

#ifdef SUPERTUX_PS3_RSXGL

#include <SDL3/SDL.h>
#include <sysutil/sysutil.h>

#include <iomanip>
#include <sstream>
#include <stdexcept>

#include "util/log.hpp"
#include "video/gl.hpp"
#include "video/glutil.hpp"

namespace {

bool s_supports_npot = false;
bool s_supports_framebuffer = false;
bool s_supports_copy = false;
bool s_supports_vertex_arrays = false;
GLint s_max_texture_size = 0;

std::runtime_error egl_error(const char* operation)
{
  std::ostringstream out;
  out << operation << " failed (EGL error 0x" << std::hex << eglGetError() << ")";
  return std::runtime_error(out.str());
}

void clear_gl_errors()
{
  // Keep a broken driver from trapping initialization in an infinite loop.
  for (int i = 0; i < 16 && glGetError() != GL_NO_ERROR; ++i) {
  }
}

void sysutil_callback(u64 status, u64, void*)
{
  if (status == SYSUTIL_EXIT_GAME)
  {
    SDL_Event event{};
    event.type = SDL_EVENT_QUIT;
    SDL_PushEvent(&event);
  }
}

} // namespace

bool ps3_gl_supports_npot()
{
  return s_supports_npot;
}

bool ps3_gl_supports_framebuffer()
{
  return s_supports_framebuffer;
}

bool ps3_gl_supports_copy()
{
  return s_supports_copy;
}

bool ps3_gl_supports_vertex_arrays()
{
  return s_supports_vertex_arrays;
}

int ps3_gl_max_texture_size()
{
  return s_max_texture_size;
}

RsxglContext::RsxglContext() :
  m_display(EGL_NO_DISPLAY),
  m_surface(EGL_NO_SURFACE),
  m_context(EGL_NO_CONTEXT),
  m_size(),
  m_callback_registered(false)
{
  try
  {
    initialize();
    probe_capabilities();
  }
  catch (...)
  {
    cleanup();
    throw;
  }
}

RsxglContext::~RsxglContext()
{
  cleanup();
}

void RsxglContext::initialize()
{
  m_display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  if (m_display == EGL_NO_DISPLAY)
  {
    throw egl_error("eglGetDisplay");
  }

  EGLint major = 0;
  EGLint minor = 0;
  if (eglInitialize(m_display, &major, &minor) != EGL_TRUE)
  {
    throw egl_error("eglInitialize");
  }

  const EGLint attributes[] = {
    EGL_RED_SIZE, 8,
    EGL_GREEN_SIZE, 8,
    EGL_BLUE_SIZE, 8,
    EGL_ALPHA_SIZE, 8,
    EGL_DEPTH_SIZE, 16,
    EGL_NONE
  };
  EGLConfig config = nullptr;
  EGLint count = 0;
  if (eglChooseConfig(m_display, attributes, &config, 1, &count) != EGL_TRUE || count < 1)
  {
    throw egl_error("eglChooseConfig");
  }

  m_surface = eglCreateWindowSurface(m_display, config, nullptr, nullptr);
  if (m_surface == EGL_NO_SURFACE)
  {
    throw egl_error("eglCreateWindowSurface");
  }

  EGLint width = 0;
  EGLint height = 0;
  if (eglQuerySurface(m_display, m_surface, EGL_WIDTH, &width) != EGL_TRUE ||
      eglQuerySurface(m_display, m_surface, EGL_HEIGHT, &height) != EGL_TRUE ||
      width <= 0 || height <= 0)
  {
    throw std::runtime_error("RSXGL returned an invalid EGL surface size");
  }
  m_size = Size(width, height);

  m_context = eglCreateContext(m_display, config, EGL_NO_CONTEXT, nullptr);
  if (m_context == EGL_NO_CONTEXT)
  {
    throw egl_error("eglCreateContext");
  }
  if (eglMakeCurrent(m_display, m_surface, m_surface, m_context) != EGL_TRUE)
  {
    throw egl_error("eglMakeCurrent");
  }

  if (sysUtilRegisterCallback(SYSUTIL_EVENT_SLOT0, sysutil_callback, nullptr) == 0)
  {
    m_callback_registered = true;
  }

  log_info << "RSXGL EGL " << major << "." << minor
           << ", surface " << m_size << std::endl;
}

void RsxglContext::probe_capabilities()
{
  clear_gl_errors();

  // RSXGL's NPOT support is implementation-dependent.  Test a real texture
  // instead of inferring it from the reported GL version.
  GLuint texture = 0;
  glGenTextures(1, &texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  // A 3x5 RGBA texture needs 60 bytes, not a single pixel.
  unsigned char pixels[3 * 5 * 4] = {};
  for (auto& channel : pixels)
  {
    channel = 255;
  }
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 3, 5, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, pixels);
  const GLenum npot_error = glGetError();
  glDeleteTextures(1, &texture);
  s_supports_npot = (npot_error == GL_NO_ERROR);
  clear_gl_errors();

  // A small complete FBO is required for SuperTux's optional backbuffer and
  // displacement effects.  If this fails, GLTextureRenderer uses copies.
  texture = 0;
  GLuint framebuffer = 0;
  glGenTextures(1, &texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 16, 16, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, nullptr);
  glGenFramebuffers(1, &framebuffer);
  glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
  glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                         GL_TEXTURE_2D, texture, 0);
  const GLenum framebuffer_status = glCheckFramebufferStatus(GL_FRAMEBUFFER);
  const GLenum framebuffer_error = glGetError();
  glBindFramebuffer(GL_FRAMEBUFFER, 0);
  glDeleteFramebuffers(1, &framebuffer);
  glDeleteTextures(1, &texture);
  s_supports_framebuffer = framebuffer_status == GL_FRAMEBUFFER_COMPLETE &&
                           framebuffer_error == GL_NO_ERROR;
  clear_gl_errors();

  // The non-FBO renderer copies the default framebuffer into a texture.  Test
  // that path explicitly; a missing FBO alone does not prove it works.
  texture = 0;
  glGenTextures(1, &texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 4, 4, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, nullptr);
  glBindFramebuffer(GL_FRAMEBUFFER, 0);
  glClearColor(1.0f, 0.0f, 0.0f, 1.0f);
  glClear(GL_COLOR_BUFFER_BIT);
  glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, 0, 0, 4, 4);
  const GLenum copy_error = glGetError();
  s_supports_copy = copy_error == GL_NO_ERROR;
  glDeleteTextures(1, &texture);
  clear_gl_errors();

  GLuint vertex_array = 0;
  glGenVertexArrays(1, &vertex_array);
  if (vertex_array != 0)
  {
    glBindVertexArray(vertex_array);
    glBindVertexArray(0);
    glDeleteVertexArrays(1, &vertex_array);
  }
  const GLenum vao_error = glGetError();
  s_supports_vertex_arrays = vertex_array != 0 && vao_error == GL_NO_ERROR;
  clear_gl_errors();

  GLint max_texture_size = 0;
  glGetIntegerv(GL_MAX_TEXTURE_SIZE, &max_texture_size);
  if (glGetError() == GL_NO_ERROR && max_texture_size > 0)
  {
    s_max_texture_size = max_texture_size;
  }
  clear_gl_errors();

  log_info << "RSXGL capabilities: NPOT=" << s_supports_npot
           << ", FBO=" << s_supports_framebuffer
           << ", copy=" << s_supports_copy
           << ", VAO=" << s_supports_vertex_arrays
           << ", max texture=" << s_max_texture_size << std::endl;
}

void RsxglContext::swap_buffers()
{
  if (eglSwapBuffers(m_display, m_surface) != EGL_TRUE)
  {
    throw egl_error("eglSwapBuffers");
  }
  sysUtilCheckCallback();
}

void RsxglContext::cleanup()
{
  if (m_callback_registered)
  {
    sysUtilUnregisterCallback(SYSUTIL_EVENT_SLOT0);
    m_callback_registered = false;
  }
  if (m_display != EGL_NO_DISPLAY)
  {
    eglMakeCurrent(m_display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (m_context != EGL_NO_CONTEXT)
    {
      eglDestroyContext(m_display, m_context);
      m_context = EGL_NO_CONTEXT;
    }
    if (m_surface != EGL_NO_SURFACE)
    {
      eglDestroySurface(m_display, m_surface);
      m_surface = EGL_NO_SURFACE;
    }
    eglTerminate(m_display);
    m_display = EGL_NO_DISPLAY;
  }
  s_supports_npot = false;
  s_supports_framebuffer = false;
  s_supports_copy = false;
  s_supports_vertex_arrays = false;
  s_max_texture_size = 0;
}

#endif
