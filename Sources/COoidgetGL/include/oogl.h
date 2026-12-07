// OpenGL on a context of its own, with no window: what the Metal adapter draws with. libEGL is loaded when first asked
// for (no headers or library are needed to build), and the calls save and give back whatever context the caller's
// thread had current, so a host that draws its windows with GL is not disturbed. One thread at a time.
#ifndef OOGL_H
#define OOGL_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// The context, made on the first call: 1, or 0 with the reason in `why`. Later calls give the first answer.
int oogl_open(char* why, size_t whyLength);
// The GPU's name ("NVIDIA GeForce ..."), or "" before oogl_open succeeds.
const char* oogl_renderer(void);

// A texture of width x height pixels, 8 bits a component; 0 when it cannot.
uint32_t oogl_texture_make(int width, int height);
void oogl_texture_free(uint32_t texture);
// Pixels into the texture's region, rows from the top (row 0 is the texture's first), `bytesPerRow` apart, in BGRA
// order, or RGBA when `rgba` is 1.
int oogl_texture_write(uint32_t texture, int x, int y, int width, int height, const void* bgra, int bytesPerRow, int rgba);
// The texture's region read back, in the same order.
int oogl_texture_read(uint32_t texture, int x, int y, int width, int height, void* bgra, int bytesPerRow, int rgba);

// One GLSL stage compiled (`fragment` 1, or 0 for a vertex stage): its name, or 0 with the compiler's words in `log`.
uint32_t oogl_shader_make(int fragment, const char* source, char* log, size_t logLength);
void oogl_shader_free(uint32_t shader);
// A program of two compiled stages: its name, or 0 with the linker's words in `log`.
uint32_t oogl_program_make(uint32_t vertex, uint32_t fragment, char* log, size_t logLength);
void oogl_program_free(uint32_t program);

typedef struct OoglBytes {
    int binding;   // the storage buffer's binding
    const void* bytes;
    size_t length;
} OoglBytes;

typedef struct OoglDraw {
    uint32_t program;
    uint32_t target;   // the texture drawn into
    int targetWidth, targetHeight;
    int clear;   // 1: the target is cleared to clearColor first
    float clearColor[4];
    int blend;   // 1: blended as `blendFactors` say (GL's factors: source rgb, destination rgb, source alpha, destination alpha)
    uint32_t blendFactors[4];
    const OoglBytes* buffers;
    int bufferCount;
    const uint32_t* textures;   // texture unit i reads textures[i] (0: none)
    int textureCount;
    const int* linear;   // per texture: 1 filters linearly, 0 takes the nearest
    uint32_t primitive;   // GL's (4: triangles, 5: strip, 0: points, 1: lines, 3: line strip)
    int first, count, instances;
} OoglDraw;

// Draws, or only clears when `program` is 0. 1, or 0 when GL refused.
int oogl_draw(const OoglDraw* draw);
// Waits until everything asked of the GPU is done.
void oogl_finish(void);

#ifdef __cplusplus
}
#endif
#endif
