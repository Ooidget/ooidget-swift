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
    X(void, glReadPixels, (GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, void*))                                       \
    X(void, glFinish, (void))                                                                                            \
    X(void, glEnable, (GLenum))                                                                                          \
    X(void, glDisable, (GLenum))                                                                                         \
    X(void, glBlendFuncSeparate, (GLenum, GLenum, GLenum, GLenum))                                                       \
    X(void, glBlendEquation, (GLenum))

#define DECLARE(ret, name, args) static ret(*p_##name) args;
EGL_FUNCTIONS(DECLARE)
GL_FUNCTIONS(DECLARE)
#undef DECLARE

static int state = 0;   // 0 not tried, 1 open, -1 failed
static char failure[256];
static char renderer[128];
static EGLDisplay display;
static EGLContext context;
static GLuint framebuffer, vertexArray;
enum { kBindings = 32 };
static GLuint storage[kBindings];

// The caller's current context, given back when a call is done.
typedef struct Kept {
    EGLDisplay display;
    EGLContext context;
    EGLSurface draw, read;
    EGLenum api;
    int ours;
} Kept;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_once_t once = PTHREAD_ONCE_INIT;

// (each call holds the lock from enter to leave: the context is current on one thread at a time)
static Kept enter(void)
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
        p_glGenVertexArrays(1, &vertexArray);
        p_glGenBuffers(kBindings, storage);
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

int oogl_draw(const OoglDraw* d)
{
    if (state != 1 || !d || !d->target || d->targetWidth < 1 || d->targetHeight < 1) return 0;
    Kept kept = enter();
    p_glGetError();
    p_glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    p_glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, d->target, 0);
    int ok = p_glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    if (ok) {
        p_glViewport(0, 0, d->targetWidth, d->targetHeight);
        if (d->clear) {
            p_glClearColor(d->clearColor[0], d->clearColor[1], d->clearColor[2], d->clearColor[3]);
            p_glClear(GL_COLOR_BUFFER_BIT);
        }
        if (d->program && d->count > 0) {
            p_glUseProgram(d->program);
            p_glBindVertexArray(vertexArray);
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
            p_glDrawArraysInstanced(d->primitive, d->first, d->count, d->instances > 0 ? d->instances : 1);
            for (int i = 0; i < d->textureCount; ++i) {
                p_glActiveTexture(GL_TEXTURE0 + i);
                p_glBindTexture(GL_TEXTURE_2D, 0);
            }
            p_glActiveTexture(GL_TEXTURE0);
        }
        ok = p_glGetError() == 0;
    }
    p_glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, 0, 0);
    p_glBindFramebuffer(GL_FRAMEBUFFER, 0);
    leave(kept);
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
