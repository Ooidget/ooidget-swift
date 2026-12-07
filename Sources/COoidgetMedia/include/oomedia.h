// A video file's pictures, through FFmpeg: opened once, then the frame showing at any time. A file may come from
// anyone, so only plain files are read, of the common containers and codecs (no playlists, which could name other
// files or addresses), no larger than 4096 pixels a side, and no call decodes for more than a few seconds. Calls on
// one reader may come from any thread.
#ifndef OOMEDIA_H
#define OOMEDIA_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OoMedia OoMedia;

typedef struct OoMediaInfo {
    double duration;   // seconds; 0 when the file does not say
    double frameDuration;   // seconds a frame shows, on average
    int width, height;   // as shown: turned as the file says, pixels made square
} OoMediaInfo;

// The video in a file, or NULL with the reason in `why`.
OoMedia* oomedia_open(const char* path, OoMediaInfo* info, char* why, size_t whyLength);
void oomedia_close(OoMedia* media);

// The frame showing at `seconds` (the last one for a time past the end), scaled to width x height into `bgra`
// (opaque, rows from the top, `stride` bytes apart). Returns that frame's time in seconds, or -1 when it could not be
// reached: none decodes, it is too far to decode to, or the call was cancelled. With `bgra` NULL nothing is drawn:
// only the time of the frame that would show is returned.
double oomedia_frame(OoMedia* media, double seconds, uint8_t* bgra, int width, int height, int stride);
// Ends the calls of oomedia_frame made so far and not yet returned.
void oomedia_cancel(OoMedia* media);

#ifdef __cplusplus
}
#endif
#endif
