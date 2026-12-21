// OpenGL 4.5 (core) on a headless EGL context: see oogl.h. Linux only for now; elsewhere oogl_open says no.
#include "oogl.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__linux__)
#include <dlfcn.h>
#include <pthread.h>

// ---- the few EGL and GL names used (no headers are needed to build) ------------------------------------------------
typedef void* EGLDisplay;
typedef void* EGLContext;
typedef void* EGLSurface;
typedef void* EGLConfig;
typedef void* EGLDeviceEXT;
typedef int32_t EGLint;
typedef unsigned EGLBoolean;
typedef unsigned EGLenum;
typedef unsigned GLenum;
typedef unsigned GLuint;
typedef int GLint;
typedef int GLsizei;
typedef unsigned char GLboolean;
typedef unsigned GLbitfield;
typedef float GLfloat;
typedef char GLchar;
typedef ptrdiff_t GLsizeiptr;
typedef ptrdiff_t GLintptr;

#define EGL_NONE 0x3038
#define EGL_RENDERABLE_TYPE 0x3040
#define EGL_SURFACE_TYPE 0x3033
#define EGL_OPENGL_BIT 0x0008
#define EGL_OPENGL_API 0x30A2
#define EGL_CONTEXT_MAJOR_VERSION 0x3098
#define EGL_CONTEXT_MINOR_VERSION 0x30FB
#define EGL_CONTEXT_OPENGL_PROFILE_MASK 0x30FD
#define EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT 0x0001
#define EGL_CONTEXT_OPENGL_ROBUST_ACCESS 0x31B2
#define EGL_PLATFORM_DEVICE_EXT 0x313F
#define EGL_PLATFORM_SURFACELESS_MESA 0x31DD
#define EGL_EXTENSIONS 0x3055
#define EGL_DRAW 0x3059
#define EGL_READ 0x305A

#define GL_TEXTURE_2D 0x0DE1
#define GL_RGBA8 0x8058
#define GL_BGRA 0x80E1
#define GL_UNSIGNED_BYTE 0x1401
#define GL_TEXTURE_MIN_FILTER 0x2801
#define GL_TEXTURE_MAG_FILTER 0x2800
#define GL_LINEAR 0x2601
#define GL_NEAREST 0x2600
#define GL_TEXTURE_WRAP_S 0x2802
#define GL_TEXTURE_WRAP_T 0x2803
#define GL_CLAMP_TO_EDGE 0x812F
#define GL_UNPACK_ROW_LENGTH 0x0CF2
#define GL_UNPACK_ALIGNMENT 0x0CF5
#define GL_PACK_ROW_LENGTH 0x0D02
#define GL_PACK_ALIGNMENT 0x0D05
#define GL_FRAMEBUFFER 0x8D40
#define GL_COLOR_ATTACHMENT0 0x8CE0
#define GL_FRAMEBUFFER_COMPLETE 0x8CD5
#define GL_VERTEX_SHADER 0x8B31
#define GL_FRAGMENT_SHADER 0x8B30
#define GL_COMPILE_STATUS 0x8B81
#define GL_LINK_STATUS 0x8B82
#define GL_COLOR_BUFFER_BIT 0x4000
#define GL_SHADER_STORAGE_BUFFER 0x90D2
#define GL_STREAM_DRAW 0x88E0
#define GL_BLEND 0x0BE2
#define GL_TEXTURE0 0x84C0
#define GL_RENDERER 0x1F01
#define GL_FUNC_ADD 0x8006
#define GL_RGBA 0x1908
#define GL_DRAW_FRAMEBUFFER 0x8CA9
#define GL_READ_FRAMEBUFFER 0x8CA8
#define GL_DEPTH_ATTACHMENT 0x8D00
#define GL_RENDERBUFFER 0x8D41
#define GL_DEPTH_COMPONENT32F 0x8CAC
#define GL_DEPTH_BUFFER_BIT 0x0100
#define GL_ARRAY_BUFFER 0x8892
#define GL_ELEMENT_ARRAY_BUFFER 0x8893
#define GL_FLOAT 0x1406
#define GL_UNSIGNED_SHORT 0x1403
#define GL_UNSIGNED_INT 0x1405
#define GL_DEPTH_TEST 0x0B71
#define GL_CULL_FACE 0x0B44
#define GL_FRONT 0x0404
#define GL_BACK 0x0405
#define GL_CCW 0x0901
#define GL_CW 0x0900
#define GL_LESS 0x0201

#define EGL_FUNCTIONS(X)                                                                                                 \
    X(EGLDisplay, eglGetDisplay, (void*))                                                                                \
    X(EGLDisplay, eglGetPlatformDisplayEXT, (EGLenum, void*, const EGLint*))                                             \
    X(EGLBoolean, eglQueryDevicesEXT, (EGLint, EGLDeviceEXT*, EGLint*))                                                  \
    X(EGLBoolean, eglInitialize, (EGLDisplay, EGLint*, EGLint*))                                                         \
    X(EGLBoolean, eglTerminate, (EGLDisplay))                                                                            \
    X(EGLBoolean, eglBindAPI, (EGLenum))                                                                                 \
    X(EGLenum, eglQueryAPI, (void))                                                                                      \
    X(EGLBoolean, eglChooseConfig, (EGLDisplay, const EGLint*, EGLConfig*, EGLint, EGLint*))                             \
    X(EGLContext, eglCreateContext, (EGLDisplay, EGLConfig, EGLContext, const EGLint*))                                  \
    X(EGLBoolean, eglMakeCurrent, (EGLDisplay, EGLSurface, EGLSurface, EGLContext))                                      \
    X(EGLDisplay, eglGetCurrentDisplay, (void))                                                                          \
    X(EGLContext, eglGetCurrentContext, (void))                                                                          \
    X(EGLSurface, eglGetCurrentSurface, (EGLint))                                                                        \
    X(const char*, eglQueryString, (EGLDisplay, EGLint))

#define GL_FUNCTIONS(X)                                                                                                  \
    X(const unsigned char*, glGetString, (GLenum))                                                                       \
    X(GLenum, glGetError, (void))                                                                                        \
    X(GLuint, glCreateShader, (GLenum))                                                                                  \
    X(void, glShaderSource, (GLuint, GLsizei, const GLchar* const*, const GLint*))                                       \
    X(void, glCompileShader, (GLuint))                                                                                   \
    X(void, glGetShaderiv, (GLuint, GLenum, GLint*))                                                                     \
    X(void, glGetShaderInfoLog, (GLuint, GLsizei, GLsizei*, GLchar*))                                                    \
    X(void, glDeleteShader, (GLuint))                                                                                    \
    X(GLuint, glCreateProgram, (void))                                                                                   \
    X(void, glAttachShader, (GLuint, GLuint))                                                                            \
    X(void, glLinkProgram, (GLuint))                                                                                     \
    X(void, glGetProgramiv, (GLuint, GLenum, GLint*))                                                                    \
    X(void, glGetProgramInfoLog, (GLuint, GLsizei, GLsizei*, GLchar*))                                                   \
    X(void, glDeleteProgram, (GLuint))                                                                                   \
    X(void, glUseProgram, (GLuint))                                                                                      \
    X(void, glGenTextures, (GLsizei, GLuint*))                                                                           \
    X(void, glDeleteTextures, (GLsizei, const GLuint*))                                                                  \
    X(void, glBindTexture, (GLenum, GLuint))                                                                             \
    X(void, glTexImage2D, (GLenum, GLint, GLint, GLsizei, GLsizei, GLint, GLenum, GLenum, const void*))                  \
    X(void, glTexSubImage2D, (GLenum, GLint, GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, const void*))               \
    X(void, glTexParameteri, (GLenum, GLenum, GLint))                                                                    \
    X(void, glPixelStorei, (GLenum, GLint))                                                                              \
    X(void, glActiveTexture, (GLenum))                                                                                   \
    X(void, glGenFramebuffers, (GLsizei, GLuint*))                                                                       \
    X(void, glBindFramebuffer, (GLenum, GLuint))                                                                         \
    X(void, glFramebufferTexture2D, (GLenum, GLenum, GLenum, GLuint, GLint))                                             \
    X(GLenum, glCheckFramebufferStatus, (GLenum))                                                                        \
    X(void, glViewport, (GLint, GLint, GLsizei, GLsizei))                                                                \
    X(void, glClearColor, (GLfloat, GLfloat, GLfloat, GLfloat))                                                          \
    X(void, glClear, (GLbitfield))                                                                                       \
    X(void, glGenVertexArrays, (GLsizei, GLuint*))                                                                       \
    X(void, glBindVertexArray, (GLuint))                                                                                 \
    X(void, glGenBuffers, (GLsizei, GLuint*))                                                                            \
    X(void, glBindBuffer, (GLenum, GLuint))                                                                              \
    X(void, glBufferData, (GLenum, GLsizeiptr, const void*, GLenum))                                                     \
    X(void, glBindBufferBase, (GLenum, GLuint, GLuint))                                                                  \
    X(void, glDrawArraysInstanced, (GLenum, GLint, GLsizei, GLsizei))                                                    \
    X(void, glDrawElements, (GLenum, GLsizei, GLenum, const void*))                                                      \
    X(void, glDrawElementsInstanced, (GLenum, GLsizei, GLenum, const void*, GLsizei))                                    \
    X(void, glReadPixels, (GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, void*))                                       \
    X(void, glFinish, (void))                                                                                            \
    X(void, glEnable, (GLenum))                                                                                          \
    X(void, glDisable, (GLenum))                                                                                         \
    X(void, glBlendFuncSeparate, (GLenum, GLenum, GLenum, GLenum))                                                       \
    X(void, glBlendEquation, (GLenum))                                                                                   \
    X(void, glVertexAttribPointer, (GLuint, GLint, GLenum, GLboolean, GLsizei, const void*))                             \
    X(void, glVertexAttribIPointer, (GLuint, GLint, GLenum, GLsizei, const void*))                                       \
    X(void, glEnableVertexAttribArray, (GLuint))                                                                         \
    X(void, glDisableVertexAttribArray, (GLuint))                                                                        \
    X(void, glGenRenderbuffers, (GLsizei, GLuint*))                                                                      \
    X(void, glDeleteRenderbuffers, (GLsizei, const GLuint*))                                                             \
    X(void, glBindRenderbuffer, (GLenum, GLuint))                                                                        \
    X(void, glRenderbufferStorage, (GLenum, GLenum, GLsizei, GLsizei))                                                   \
    X(void, glRenderbufferStorageMultisample, (GLenum, GLsizei, GLenum, GLsizei, GLsizei))                               \
    X(void, glFramebufferRenderbuffer, (GLenum, GLenum, GLenum, GLuint))                                                 \
    X(void, glBlitFramebuffer, (GLint, GLint, GLint, GLint, GLint, GLint, GLint, GLint, GLbitfield, GLenum))             \
    X(void, glDepthMask, (GLboolean))                                                                                    \
    X(void, glDepthFunc, (GLenum))                                                                                       \
    X(void, glClearDepth, (double))                                                                                      \
    X(void, glCullFace, (GLenum))                                                                                        \
    X(void, glFrontFace, (GLenum))

#define DECLARE(ret, name, args) static ret(*p_##name) args;
EGL_FUNCTIONS(DECLARE)
GL_FUNCTIONS(DECLARE)
#undef DECLARE

static int state = 0;   // 0 not tried, 1 open, -1 failed
static char failure[256];
static char renderer[128];
static EGLDisplay display;
static EGLContext context;
static GLuint framebuffer, resolveFramebuffer, vertexArray, elementBuffer;
enum { kBindings = 32 };
static GLuint storage[kBindings];
enum { kVertexBuffers = 16 };
static GLuint arrayBuffers[kVertexBuffers];
// (the pass begun and not ended yet: its attachments, for the draws in it and its resolve. The whole pass holds the
//  lock, as a pass on the GPU is one thing: another thread waits for it to end.)
static OoglPass openPass;
static int passOpen = 0;
static pthread_t passOwner;
static unsigned enabledAttribs = 0;

// The caller's current context, given back when a call is done.
typedef struct Kept {
    EGLDisplay display;
    EGLContext context;
    EGLSurface draw, read;
    EGLenum api;
    int ours;
} Kept;
// (the caller's context, given back when the pass ends)
static Kept passKept;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_once_t once = PTHREAD_ONCE_INIT;

static void restore(Kept kept);

// (each call holds the lock from enter to leave: the context is current on one thread at a time)
static Kept enterLocked(void)
{
    pthread_mutex_lock(&lock);
    Kept kept = { p_eglGetCurrentDisplay(), p_eglGetCurrentContext(), p_eglGetCurrentSurface(EGL_DRAW),
                  p_eglGetCurrentSurface(EGL_READ), p_eglQueryAPI(), 0 };
    kept.ours = kept.context == context;
    if (!kept.ours) {
        p_eglBindAPI(EGL_OPENGL_API);
        p_eglMakeCurrent(display, NULL, NULL, context);
    }
    return kept;
}

static void leaveLocked(Kept kept)
{
    restore(kept);
    pthread_mutex_unlock(&lock);
}

static Kept enter(void) { return enterLocked(); }

static void restore(Kept kept)
{
    if (kept.ours) return;
    p_eglMakeCurrent(display, NULL, NULL, NULL);
    p_eglBindAPI(kept.api);
    if (kept.context) p_eglMakeCurrent(kept.display, kept.draw, kept.read, kept.context);
}

static void leave(Kept kept)
{
    restore(kept);
    pthread_mutex_unlock(&lock);
}

static int fail(const char* why)
{
    snprintf(failure, sizeof failure, "%s", why);
    state = -1;
    return 0;
}

static int hasWord(const char* list, const char* word)
{
    if (!list) return 0;
    const size_t n = strlen(word);
    for (const char* at = strstr(list, word); at; at = strstr(at + 1, word))
        if ((at == list || at[-1] == ' ') && (at[n] == ' ' || at[n] == 0)) return 1;
    return 0;
}

// A context of OpenGL 4.5 core or later on `candidate`, made current; 0 (and the display let go) when there is none.
static int tryDisplay(EGLDisplay candidate, int isDefault)
{
    if (!candidate || !p_eglInitialize(candidate, NULL, NULL)) return 0;
    const EGLint want[] = { EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_SURFACE_TYPE, 0, EGL_NONE };
    EGLConfig config = NULL;
    EGLint found = 0;
    p_eglBindAPI(EGL_OPENGL_API);
    if (p_eglChooseConfig(candidate, want, &config, 1, &found) && found > 0) {
        // (robust access: a shader reading past a buffer gets zero, not another's memory; without it where refused)
        const EGLint robust[] = { EGL_CONTEXT_MAJOR_VERSION, 4, EGL_CONTEXT_MINOR_VERSION, 5,
                                  EGL_CONTEXT_OPENGL_PROFILE_MASK, EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT,
                                  EGL_CONTEXT_OPENGL_ROBUST_ACCESS, 1, EGL_NONE };
        const EGLint plain[] = { EGL_CONTEXT_MAJOR_VERSION, 4, EGL_CONTEXT_MINOR_VERSION, 5,
                                 EGL_CONTEXT_OPENGL_PROFILE_MASK, EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT, EGL_NONE };
        EGLContext made = p_eglCreateContext(candidate, config, NULL, robust);
        if (!made) made = p_eglCreateContext(candidate, config, NULL, plain);
        // (a context that cannot be made current with no surface is no use here)
        if (made && p_eglMakeCurrent(candidate, NULL, NULL, made)) {
            p_eglMakeCurrent(candidate, NULL, NULL, NULL);
            display = candidate;
            context = made;
            return 1;
        }
    }
    // (the default display may be the host's own: it is not this code's to end)
    if (!isDefault) p_eglTerminate(candidate);
    return 0;
}

static void start(void)
{
    const char* off = getenv("OOIDGET_METAL");
    if (off && strcmp(off, "0") == 0) {
        fail("OOIDGET_METAL=0 turned the GPU off");
        return;
    }
    void* egl = dlopen("libEGL.so.1", RTLD_NOW | RTLD_LOCAL);
    if (!egl) {
        fail("no libEGL.so.1 on this system");
        return;
    }
    void* (*lookup)(const char*) = (void* (*)(const char*))dlsym(egl, "eglGetProcAddress");
    if (!lookup) {
        fail("libEGL has no eglGetProcAddress");
        return;
    }
#define LOAD(ret, name, args)                                                                                            \
    p_##name = (ret(*) args)dlsym(egl, #name);                                                                           \
    if (!p_##name) p_##name = (ret(*) args)lookup(#name);
    EGL_FUNCTIONS(LOAD)
#undef LOAD
    if (!p_eglInitialize || !p_eglMakeCurrent || !p_eglCreateContext || !p_eglQueryAPI || !p_eglGetCurrentSurface ||
        !p_eglGetCurrentContext || !p_eglGetCurrentDisplay || !p_eglBindAPI || !p_eglChooseConfig ||
        !p_eglTerminate || !p_eglQueryString) {
        fail("libEGL lacks calls this needs");
        return;
    }
    const char* platforms = p_eglQueryString(NULL, EGL_EXTENSIONS);
    const Kept kept = { p_eglGetCurrentDisplay(), p_eglGetCurrentContext(), p_eglGetCurrentSurface(EGL_DRAW),
                        p_eglGetCurrentSurface(EGL_READ), p_eglQueryAPI(), 0 };
    int made = 0;
    // (a GPU with no window system: Mesa's surfaceless platform, then a device by itself as NVIDIA's offers, then the
    //  default display)
    if (p_eglGetPlatformDisplayEXT && hasWord(platforms, "EGL_MESA_platform_surfaceless"))
        made = tryDisplay(p_eglGetPlatformDisplayEXT(EGL_PLATFORM_SURFACELESS_MESA, NULL, NULL), 0);
    if (!made && p_eglGetPlatformDisplayEXT && p_eglQueryDevicesEXT && hasWord(platforms, "EGL_EXT_platform_device")) {
        EGLDeviceEXT devices[8];
        EGLint count = 0;
        if (p_eglQueryDevicesEXT(8, devices, &count))
            for (EGLint i = 0; i < count && !made; ++i)
                made = tryDisplay(p_eglGetPlatformDisplayEXT(EGL_PLATFORM_DEVICE_EXT, devices[i], NULL), 0);
    }
    if (!made && p_eglGetDisplay) made = tryDisplay(p_eglGetDisplay(NULL), 1);
    if (!made) {
        p_eglBindAPI(kept.api);
        fail("no GPU offers OpenGL 4.5 without a window");
        return;
    }
    p_eglMakeCurrent(display, NULL, NULL, context);
    int loaded = 1;
#define LOAD(ret, name, args)                                                                                            \
    p_##name = (ret(*) args)lookup(#name);                                                                               \
    if (!p_##name) loaded = 0;
    GL_FUNCTIONS(LOAD)
#undef LOAD
    if (loaded) {
        const char* name = (const char*)p_glGetString(GL_RENDERER);
        snprintf(renderer, sizeof renderer, "%s", name ? name : "");
        p_glGenFramebuffers(1, &framebuffer);
        p_glGenFramebuffers(1, &resolveFramebuffer);
        p_glGenVertexArrays(1, &vertexArray);
        p_glGenBuffers(kBindings, storage);
        p_glGenBuffers(1, &elementBuffer);
        p_glGenBuffers(kVertexBuffers, arrayBuffers);
        state = 1;
    } else {
        fail("OpenGL lacks calls this needs");
    }
    restore(kept);
}

int oogl_open(char* why, size_t whyLength)
{
    pthread_once(&once, start);
    if (state != 1 && why && whyLength) snprintf(why, whyLength, "%s", failure);
    return state == 1;
}

const char* oogl_renderer(void) { return state == 1 ? renderer : ""; }

uint32_t oogl_texture_make(int width, int height)
{
    if (state != 1 || width < 1 || height < 1 || width > 16384 || height > 16384) return 0;
    Kept kept = enter();
    GLuint texture = 0;
    p_glGetError();
    p_glGenTextures(1, &texture);
    p_glBindTexture(GL_TEXTURE_2D, texture);
    p_glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width, height, 0, GL_BGRA, GL_UNSIGNED_BYTE, NULL);
    p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    if (p_glGetError() != 0) {
        p_glDeleteTextures(1, &texture);
        texture = 0;
    }
    leave(kept);
    return texture;
}

void oogl_texture_free(uint32_t texture)
{
    if (state != 1 || !texture) return;
    Kept kept = enter();
    p_glDeleteTextures(1, &texture);
    leave(kept);
}

int oogl_texture_write(uint32_t texture, int x, int y, int width, int height, const void* bgra, int bytesPerRow, int rgba)
{
    if (state != 1 || !texture || !bgra || width < 1 || height < 1 || bytesPerRow < width * 4 || bytesPerRow % 4)
        return 0;
    Kept kept = enter();
    p_glGetError();
    p_glBindTexture(GL_TEXTURE_2D, texture);
    p_glPixelStorei(GL_UNPACK_ALIGNMENT, 4);
    p_glPixelStorei(GL_UNPACK_ROW_LENGTH, bytesPerRow / 4);
    p_glTexSubImage2D(GL_TEXTURE_2D, 0, x, y, width, height, rgba ? GL_RGBA : GL_BGRA, GL_UNSIGNED_BYTE, bgra);
    p_glPixelStorei(GL_UNPACK_ROW_LENGTH, 0);
    const int ok = p_glGetError() == 0;
    leave(kept);
    return ok;
}

int oogl_texture_read(uint32_t texture, int x, int y, int width, int height, void* bgra, int bytesPerRow, int rgba)
{
    if (state != 1 || !texture || !bgra || width < 1 || height < 1 || bytesPerRow < width * 4 || bytesPerRow % 4)
        return 0;
    Kept kept = enter();
    p_glGetError();
    p_glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    p_glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
    int ok = p_glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    if (ok) {
        p_glPixelStorei(GL_PACK_ALIGNMENT, 4);
        p_glPixelStorei(GL_PACK_ROW_LENGTH, bytesPerRow / 4);
        p_glReadPixels(x, y, width, height, rgba ? GL_RGBA : GL_BGRA, GL_UNSIGNED_BYTE, bgra);
        p_glPixelStorei(GL_PACK_ROW_LENGTH, 0);
        ok = p_glGetError() == 0;
    }
    p_glBindFramebuffer(GL_FRAMEBUFFER, 0);
    leave(kept);
    return ok;
}

static GLuint compile(GLenum kind, const char* source, char* log, size_t logLength)
{
    GLuint shader = p_glCreateShader(kind);
    p_glShaderSource(shader, 1, &source, NULL);
    p_glCompileShader(shader);
    GLint ok = 0;
    p_glGetShaderiv(shader, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        if (log && logLength) p_glGetShaderInfoLog(shader, (GLsizei)logLength, NULL, log);
        p_glDeleteShader(shader);
        return 0;
    }
    return shader;
}

uint32_t oogl_shader_make(int fragment, const char* source, char* log, size_t logLength)
{
    if (log && logLength) log[0] = 0;
    if (state != 1 || !source) {
        if (log && logLength) snprintf(log, logLength, "%s", state != 1 ? failure : "no source");
        return 0;
    }
    Kept kept = enter();
    const GLuint shader = compile(fragment ? GL_FRAGMENT_SHADER : GL_VERTEX_SHADER, source, log, logLength);
    leave(kept);
    return shader;
}

void oogl_shader_free(uint32_t shader)
{
    if (state != 1 || !shader) return;
    Kept kept = enter();
    p_glDeleteShader(shader);
    leave(kept);
}

uint32_t oogl_program_make(uint32_t vertex, uint32_t fragment, char* log, size_t logLength)
{
    if (log && logLength) log[0] = 0;
    if (state != 1 || !vertex || !fragment) {
        if (log && logLength) snprintf(log, logLength, "%s", state != 1 ? failure : "a program needs both stages");
        return 0;
    }
    Kept kept = enter();
    GLuint program = p_glCreateProgram();
    p_glAttachShader(program, vertex);
    p_glAttachShader(program, fragment);
    p_glLinkProgram(program);
    GLint ok = 0;
    p_glGetProgramiv(program, GL_LINK_STATUS, &ok);
    if (!ok) {
        if (log && logLength) p_glGetProgramInfoLog(program, (GLsizei)logLength, NULL, log);
        p_glDeleteProgram(program);
        program = 0;
    }
    leave(kept);
    return program;
}

void oogl_program_free(uint32_t program)
{
    if (state != 1 || !program) return;
    Kept kept = enter();
    p_glDeleteProgram(program);
    leave(kept);
}

uint32_t oogl_renderbuffer_make(int width, int height, int samples, int depth)
{
    if (state != 1 || width < 1 || height < 1 || width > 16384 || height > 16384 || samples < 1 || samples > 8) return 0;
    Kept kept = enter();
    p_glGetError();
    GLuint rb = 0;
    p_glGenRenderbuffers(1, &rb);
    p_glBindRenderbuffer(GL_RENDERBUFFER, rb);
    const GLenum format = depth ? GL_DEPTH_COMPONENT32F : GL_RGBA8;
    if (samples > 1) p_glRenderbufferStorageMultisample(GL_RENDERBUFFER, samples, format, width, height);
    else p_glRenderbufferStorage(GL_RENDERBUFFER, format, width, height);
    const int ok = p_glGetError() == 0;
    p_glBindRenderbuffer(GL_RENDERBUFFER, 0);
    if (!ok) {
        p_glDeleteRenderbuffers(1, &rb);
        rb = 0;
    }
    leave(kept);
    return (uint32_t)rb;
}

void oogl_renderbuffer_free(uint32_t renderbuffer)
{
    if (state != 1 || !renderbuffer) return;
    Kept kept = enter();
    GLuint id = renderbuffer;
    p_glDeleteRenderbuffers(1, &id);
    leave(kept);
}

int oogl_pass_begin(const OoglPass* pass)
{
    if (state != 1 || !pass || !pass->color || pass->width < 1 || pass->height < 1) return 0;
    Kept kept = enterLocked();
    pthread_t owner = pthread_self();
    p_glGetError();
    openPass = *pass;
    passOpen = 1;
    passKept = kept;
    passOwner = owner;
    p_glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    if (pass->colorRenderbuffer)
        p_glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, pass->color);
    else p_glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, pass->color, 0);
    if (pass->depth)
        p_glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, pass->depth);
    int ok = p_glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    if (ok) {
        p_glViewport(0, 0, pass->width, pass->height);
        p_glDisable(GL_DEPTH_TEST);
        p_glDisable(GL_CULL_FACE);
        p_glDisable(GL_BLEND);
        p_glDepthMask(1);
        p_glFrontFace(GL_CCW);
        GLbitfield bits = 0;
        if (pass->clearColor) {
            p_glClearColor(pass->colorValue[0], pass->colorValue[1], pass->colorValue[2], pass->colorValue[3]);
            bits |= GL_COLOR_BUFFER_BIT;
        }
        if (pass->clearDepth && pass->depth) {
            p_glClearDepth((double)pass->depthValue);
            bits |= GL_DEPTH_BUFFER_BIT;
        }
        if (bits) p_glClear(bits);
        if (p_glGetError() != 0) ok = 0;
    }
    if (!ok) {
        passOpen = 0;
        leaveLocked(kept);
    }
    return ok;
}

int oogl_pass_end(void)
{
    if (state != 1 || !passOpen || !pthread_equal(passOwner, pthread_self())) return 0;
    Kept kept = passKept;
    p_glGetError();
    int ok = 1;
    p_glBindVertexArray(vertexArray);
    p_glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);
    for (unsigned l = 0; l < 16; ++l)
        if (enabledAttribs & (1u << l)) p_glDisableVertexAttribArray(l);
    enabledAttribs = 0;
    p_glDisable(GL_DEPTH_TEST);
    p_glDisable(GL_CULL_FACE);
    p_glDisable(GL_BLEND);
    p_glDepthMask(1);
    if (openPass.samples > 1 && openPass.colorRenderbuffer) {
        if (openPass.resolve) {
            p_glBindFramebuffer(GL_DRAW_FRAMEBUFFER, resolveFramebuffer);
            p_glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, openPass.resolve, 0);
            if (p_glCheckFramebufferStatus(GL_DRAW_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE) {
                p_glBindFramebuffer(GL_READ_FRAMEBUFFER, framebuffer);
                p_glBlitFramebuffer(0, 0, openPass.width, openPass.height, 0, 0, openPass.width, openPass.height,
                                    GL_COLOR_BUFFER_BIT, GL_NEAREST);
            } else {
                ok = 0;
            }
            p_glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, 0, 0);
        }
        p_glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    }
    // (the attachments let go, so the one framebuffer is free for what comes next)
    p_glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    p_glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, 0, 0);
    p_glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, 0);
    p_glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, 0);
    p_glBindFramebuffer(GL_FRAMEBUFFER, 0);
    if (p_glGetError() != 0) ok = 0;
    passOpen = 0;
    leaveLocked(kept);
    return ok;
}

int oogl_draw(const OoglDraw* d)
{
    if (state != 1 || !d || !passOpen || !pthread_equal(passOwner, pthread_self())) return 0;
    p_glGetError();
    int ok = 1;
    if (d->program && d->count > 0) {
        if (d->depthTest) {
            p_glEnable(GL_DEPTH_TEST);
            p_glDepthFunc(d->depthFunc ? d->depthFunc : GL_LESS);
            p_glDepthMask(d->depthWrite ? 1 : 0);
        } else {
            p_glDisable(GL_DEPTH_TEST);
            p_glDepthMask(1);
        }
        if (d->cull) {
            p_glEnable(GL_CULL_FACE);
            p_glCullFace(d->cull == 1 ? GL_FRONT : GL_BACK);
            // (Metal's y is up, GL's framebuffer's is down: the adapter turns the projection over in y, which turns
            //  every triangle the other way, so a counter-clockwise front in Metal is clockwise in GL)
            p_glFrontFace(d->frontCCW ? GL_CW : GL_CCW);
        } else {
            p_glDisable(GL_CULL_FACE);
        }
        p_glUseProgram(d->program);
        for (int i = 0; i < d->bufferCount; ++i) {
            const OoglBytes* b = &d->buffers[i];
            if (b->binding < 0 || b->binding >= kBindings) continue;
            // (never empty: a shader that reads past what was given reads zeros, not nothing)
            static const unsigned char zeros[256];
            const size_t length = b->length < sizeof zeros ? sizeof zeros : b->length;
            const void* data = b->length ? b->bytes : zeros;
            unsigned char* padded = NULL;
            if (b->length && b->length < length) {
                padded = calloc(1, length);
                if (!padded) continue;
                memcpy(padded, b->bytes, b->length);
                data = padded;
            }
            p_glBindBuffer(GL_SHADER_STORAGE_BUFFER, storage[b->binding]);
            p_glBufferData(GL_SHADER_STORAGE_BUFFER, (GLsizeiptr)length, data, GL_STREAM_DRAW);
            free(padded);
            p_glBindBufferBase(GL_SHADER_STORAGE_BUFFER, (GLuint)b->binding, storage[b->binding]);
        }
        for (int i = 0; i < d->textureCount; ++i) {
            p_glActiveTexture(GL_TEXTURE0 + i);
            p_glBindTexture(GL_TEXTURE_2D, d->textures[i]);
            if (d->textures[i]) {
                const GLint filter = d->linear && !d->linear[i] ? GL_NEAREST : GL_LINEAR;
                p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, filter);
                p_glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, filter);
            }
        }
        if (d->blend) {
            p_glEnable(GL_BLEND);
            p_glBlendEquation(GL_FUNC_ADD);
            p_glBlendFuncSeparate(d->blendFactors[0], d->blendFactors[1], d->blendFactors[2], d->blendFactors[3]);
        } else {
            p_glDisable(GL_BLEND);
        }
        p_glBindVertexArray(vertexArray);
        // the vertex stage's attributes, from the vertex buffers the draw gave
        if (d->attrs && d->attrCount > 0 && d->vertexBuffers && d->vertexBufferCount > 0) {
            unsigned char have[kVertexBuffers];
            memset(have, 0, sizeof have);
            for (int i = 0; i < d->vertexBufferCount; ++i) {
                const OoglVertexBuffer* b = &d->vertexBuffers[i];
                if (b->index < 0 || b->index >= kVertexBuffers) continue;
                static const unsigned char zeros[16];
                p_glBindBuffer(GL_ARRAY_BUFFER, arrayBuffers[b->index]);
                p_glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(b->length ? b->length : sizeof zeros),
                               b->length && b->bytes ? b->bytes : zeros, GL_STREAM_DRAW);
                have[b->index] = 1;
            }
            for (int i = 0; i < d->attrCount; ++i) {
                const OoglAttr* a = &d->attrs[i];
                if (a->location < 0 || a->location >= 16 || a->bufferIndex < 0 || a->bufferIndex >= kVertexBuffers)
                    continue;
                if (!have[a->bufferIndex]) continue;
                p_glBindBuffer(GL_ARRAY_BUFFER, arrayBuffers[a->bufferIndex]);
                const void* offset = (const void*)(intptr_t)a->offset;
                if (a->integer)
                    p_glVertexAttribIPointer((GLuint)a->location, a->components, GL_UNSIGNED_INT, a->stride, offset);
                else p_glVertexAttribPointer((GLuint)a->location, a->components, GL_FLOAT, 0, a->stride, offset);
                p_glEnableVertexAttribArray((GLuint)a->location);
                enabledAttribs |= 1u << a->location;
            }
            p_glBindBuffer(GL_ARRAY_BUFFER, 0);
        }
        const GLsizei instances = d->instances > 0 ? d->instances : 1;
        if (d->indices && d->indexBytes > 0 && d->count > 0) {
            p_glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, elementBuffer);
            p_glBufferData(GL_ELEMENT_ARRAY_BUFFER, (GLsizeiptr)d->indexBytes, d->indices, GL_STREAM_DRAW);
            p_glDrawElementsInstanced(d->primitive, d->count, d->indexSize == 2 ? GL_UNSIGNED_SHORT : GL_UNSIGNED_INT,
                                      NULL, instances);
        } else {
            p_glDrawArraysInstanced(d->primitive, d->first, d->count, instances);
        }
        for (int i = 0; i < d->textureCount; ++i) {
            p_glActiveTexture(GL_TEXTURE0 + i);
            p_glBindTexture(GL_TEXTURE_2D, 0);
        }
        p_glActiveTexture(GL_TEXTURE0);
        ok = p_glGetError() == 0;
    }
    return ok;
}

void oogl_finish(void)
{
    if (state != 1) return;
    Kept kept = enter();
    p_glFinish();
    leave(kept);
}

#else

int oogl_open(char* why, size_t whyLength)
{
    if (why && whyLength) snprintf(why, whyLength, "%s", "OpenGL is used on Linux only");
    return 0;
}
const char* oogl_renderer(void) { return ""; }
uint32_t oogl_texture_make(int width, int height) { return 0; }
uint32_t oogl_renderbuffer_make(int width, int height, int samples, int depth) { return 0; }
void oogl_renderbuffer_free(uint32_t renderbuffer) {}
int oogl_pass_begin(const OoglPass* pass) { return 0; }
int oogl_pass_end(void) { return 0; }
void oogl_texture_free(uint32_t texture) {}
int oogl_texture_write(uint32_t texture, int x, int y, int width, int height, const void* bgra, int bytesPerRow, int rgba)
{
    return 0;
}
int oogl_texture_read(uint32_t texture, int x, int y, int width, int height, void* bgra, int bytesPerRow, int rgba) { return 0; }
uint32_t oogl_shader_make(int fragment, const char* source, char* log, size_t logLength) { return 0; }
void oogl_shader_free(uint32_t shader) {}
uint32_t oogl_program_make(uint32_t vertex, uint32_t fragment, char* log, size_t logLength) { return 0; }
void oogl_program_free(uint32_t program) {}
int oogl_draw(const OoglDraw* draw) { return 0; }
void oogl_finish(void) {}

#endif
