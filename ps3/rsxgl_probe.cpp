// RSXGL/PS3 capability probe. Build with ps3/build-rsxgl.sh and run on the
// console to record the capabilities available before enabling fancy effects.

#include <EGL/egl.h>
#define GL3_PROTOTYPES
#include <GL3/gl3.h>
#include <GL3/gl3ext.h>

#include <cstdio>

namespace {

const char* gl_string(GLenum name)
{
  const GLubyte* value = glGetString(name);
  return value ? reinterpret_cast<const char*>(value) : "(null)";
}

} // namespace

int main()
{
  EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  if (display == EGL_NO_DISPLAY)
  {
    std::fprintf(stderr, "eglGetDisplay failed: 0x%x\n", eglGetError());
    return 10;
  }

  EGLint major = 0;
  EGLint minor = 0;
  if (eglInitialize(display, &major, &minor) != EGL_TRUE)
  {
    std::fprintf(stderr, "eglInitialize failed: 0x%x\n", eglGetError());
    return 11;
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
  if (eglChooseConfig(display, attributes, &config, 1, &count) != EGL_TRUE || count < 1)
  {
    std::fprintf(stderr, "eglChooseConfig failed: 0x%x\n", eglGetError());
    return 12;
  }

  EGLSurface surface = eglCreateWindowSurface(display, config, nullptr, nullptr);
  if (surface == EGL_NO_SURFACE)
  {
    std::fprintf(stderr, "eglCreateWindowSurface failed: 0x%x\n", eglGetError());
    return 13;
  }

  EGLContext context = eglCreateContext(display, config, EGL_NO_CONTEXT, nullptr);
  if (context == EGL_NO_CONTEXT)
  {
    std::fprintf(stderr, "eglCreateContext failed: 0x%x\n", eglGetError());
    return 14;
  }
  if (eglMakeCurrent(display, surface, surface, context) != EGL_TRUE)
  {
    std::fprintf(stderr, "eglMakeCurrent failed: 0x%x\n", eglGetError());
    return 15;
  }

  EGLint width = 0;
  EGLint height = 0;
  eglQuerySurface(display, surface, EGL_WIDTH, &width);
  eglQuerySurface(display, surface, EGL_HEIGHT, &height);

  GLint texture_units = 0;
  GLint texture_size = 0;
  glGetIntegerv(GL_MAX_TEXTURE_IMAGE_UNITS, &texture_units);
  glGetIntegerv(GL_MAX_TEXTURE_SIZE, &texture_size);

  std::printf("RSXGL probe\n");
  std::printf("EGL: %d.%d\n", major, minor);
  std::printf("surface: %dx%d\n", width, height);
  std::printf("GL version: %s\n", gl_string(GL_VERSION));
  std::printf("GLSL version: %s\n", gl_string(GL_SHADING_LANGUAGE_VERSION));
  std::printf("GL vendor: %s\n", gl_string(GL_VENDOR));
  std::printf("GL renderer: %s\n", gl_string(GL_RENDERER));
  std::printf("texture units: %d\n", texture_units);
  std::printf("maximum texture size: %d\n", texture_size);
  std::printf("GL error after capability queries: 0x%x\n", glGetError());

  // These probes are intentionally separate from the basic context probe. A
  // console run must check their results before enabling FBO/VAO/NPOT paths.
  GLuint texture = 0;
  glGenTextures(1, &texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  const unsigned char pixel[4] = {255, 255, 255, 255};
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 1, 1, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, pixel);
  GLuint framebuffer = 0;
  glGenFramebuffers(1, &framebuffer);
  glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
  glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                         GL_TEXTURE_2D, texture, 0);
  const GLenum status = glCheckFramebufferStatus(GL_FRAMEBUFFER);
  std::printf("FBO status: 0x%x (complete=0x%x)\n", status, GL_FRAMEBUFFER_COMPLETE);
  glBindFramebuffer(GL_FRAMEBUFFER, 0);
  glDeleteFramebuffers(1, &framebuffer);
  glDeleteTextures(1, &texture);

  // Check the non-FBO fallback used by GLTextureRenderer as well.
  texture = 0;
  glGenTextures(1, &texture);
  glBindTexture(GL_TEXTURE_2D, texture);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 4, 4, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, nullptr);
  glBindFramebuffer(GL_FRAMEBUFFER, 0);
  glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, 0, 0, 4, 4);
  std::printf("Texture copy probe error: 0x%x\n", glGetError());
  glDeleteTextures(1, &texture);

  GLuint vertex_array = 0;
  glGenVertexArrays(1, &vertex_array);
  glBindVertexArray(vertex_array);
  glBindVertexArray(0);
  glDeleteVertexArrays(1, &vertex_array);
  std::printf("VAO probe error: 0x%x\n", glGetError());

  eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  eglDestroyContext(display, context);
  eglDestroySurface(display, surface);
  eglTerminate(display);
  return 0;
}
