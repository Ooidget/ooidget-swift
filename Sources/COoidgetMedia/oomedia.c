// See oomedia.h. Linux only for now (the system's FFmpeg); elsewhere no file opens.
#include "oomedia.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__linux__)
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/display.h>
#include <libavutil/imgutils.h>
#include <libavutil/opt.h>
#include <libswscale/swscale.h>
#include <math.h>
#include <pthread.h>
#include <stdatomic.h>
#include <time.h>

#define FORMATS "mov,mp4,m4a,3gp,3g2,mj2,matroska,webm"
#define CODECS "h264,hevc,vp8,vp9,av1,libdav1d,mpeg4,mjpeg,prores"
#define SIDE_LIMIT 4096
// (the longest one call decodes: a file whose key frames are very far apart is not followed for ever)
#define SECONDS_LIMIT 4.0
// (packets read, or broken frames passed over, for one frame before the file is taken to be at its end)
#define PACKET_LIMIT 20000

struct OoMedia {
    pthread_mutex_t lock;
    AVFormatContext* format;
    AVCodecContext* codec;
    AVPacket* packet;
    AVFrame* shown;   // the frame at the time last asked for
    AVFrame* ahead;   // the one after it, once decoded
    int hasShown, hasAhead, ended;
    int stream;
    int turn;   // quarter turns clockwise to show it upright
    double start, duration, frameDuration;
    struct SwsContext* scale;
    atomic_uint cancels;
    unsigned calledAt;   // `cancels` when the running call was made
    double deadline;
};

static double now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec + t.tv_nsec * 1e-9;
}

static int stopped(OoMedia* m) { return atomic_load(&m->cancels) != m->calledAt || now() > m->deadline; }

static double timeOf(const OoMedia* m, const AVFrame* f)
{
    const int64_t at = f->best_effort_timestamp != AV_NOPTS_VALUE ? f->best_effort_timestamp : f->pts;
    if (at == AV_NOPTS_VALUE) return 0;
    return at * av_q2d(m->format->streams[m->stream]->time_base) - m->start;
}

// the next frame of the video, into `ahead`: 1, 0 at the end, or -1 when the call is to stop
static int decode(OoMedia* m)
{
    av_frame_unref(m->ahead);
    m->hasAhead = 0;
    for (int tries = 0; tries < PACKET_LIMIT; ++tries) {
        if (stopped(m)) return -1;
        const int got = avcodec_receive_frame(m->codec, m->ahead);
        if (got == 0) {
            m->hasAhead = 1;
            return 1;
        }
        if (got == AVERROR_INVALIDDATA) continue;   // (a broken frame: the next)
        if (got != AVERROR(EAGAIN) || m->ended) return 0;
        if (av_read_frame(m->format, m->packet) < 0) {
            m->ended = 1;
            avcodec_send_packet(m->codec, NULL);
            continue;
        }
        if (m->packet->stream_index == m->stream) avcodec_send_packet(m->codec, m->packet);
        av_packet_unref(m->packet);
    }
    return 0;
}

static void seek(OoMedia* m, double seconds)
{
    const AVStream* s = m->format->streams[m->stream];
    double at = (seconds + m->start) / av_q2d(s->time_base);
    // (a file's own numbers: kept to what a count holds)
    if (!(at > -4e18)) at = -4e18;
    if (!(at < 4e18)) at = 4e18;
    if (av_seek_frame(m->format, m->stream, (int64_t)at, AVSEEK_FLAG_BACKWARD) < 0)
        av_seek_frame(m->format, m->stream, 0, AVSEEK_FLAG_BYTE);
    avcodec_flush_buffers(m->codec);
    av_frame_unref(m->shown);
    av_frame_unref(m->ahead);
    m->hasShown = m->hasAhead = m->ended = 0;
}

// `shown` made the frame showing at `seconds`: 0 when none decodes or it was not reached
static int reach(OoMedia* m, double seconds)
{
    const double early = 0.0005;
    // (back, or far ahead: from the key frame before it; a little ahead: on from where it is)
    const int away = m->hasShown ? seconds + early < timeOf(m, m->shown) || seconds > timeOf(m, m->shown) + 1.0
                                 : m->hasAhead || m->ended || seconds > m->frameDuration;
    if (away) seek(m, seconds);
    for (;;) {
        if (!m->hasAhead) {
            const int got = decode(m);
            if (got < 0) return 0;
            if (got == 0) break;
        }
        if (m->hasShown) {
            const double next = timeOf(m, m->ahead);
            if (next > seconds + early) break;
        }
        // (times that do not go on, as a broken file's: this frame is as far as there is to go)
        const int stuck = m->hasShown && timeOf(m, m->ahead) <= timeOf(m, m->shown);
        av_frame_unref(m->shown);
        av_frame_move_ref(m->shown, m->ahead);
        m->hasShown = 1;
        m->hasAhead = 0;
        if (stuck) break;
    }
    return m->hasShown;
}

static void closeAll(OoMedia* m)
{
    sws_freeContext(m->scale);
    av_frame_free(&m->shown);
    av_frame_free(&m->ahead);
    av_packet_free(&m->packet);
    avcodec_free_context(&m->codec);
    avformat_close_input(&m->format);
    pthread_mutex_destroy(&m->lock);
    free(m);
}

static OoMedia* refuse(OoMedia* m, char* why, size_t whyLength, const char* words)
{
    if (why && whyLength) snprintf(why, whyLength, "%s", words);
    if (m) closeAll(m);
    return NULL;
}

static void quiet(void) { av_log_set_level(AV_LOG_FATAL); }

OoMedia* oomedia_open(const char* path, OoMediaInfo* info, char* why, size_t whyLength)
{
    if (why && whyLength) why[0] = 0;
    if (!path || !info) return refuse(NULL, why, whyLength, "no file");
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, quiet);
    OoMedia* m = calloc(1, sizeof *m);
    if (!m) return refuse(NULL, why, whyLength, "out of memory");
    pthread_mutex_init(&m->lock, NULL);
    // (a path is a file's, whatever it looks like)
    char* url = malloc(strlen(path) + 6);
    if (!url) return refuse(m, why, whyLength, "out of memory");
    sprintf(url, "file:%s", path);
    AVDictionary* options = NULL;
    av_dict_set(&options, "protocol_whitelist", "file", 0);
    av_dict_set(&options, "format_whitelist", FORMATS, 0);
    av_dict_set(&options, "codec_whitelist", CODECS, 0);
    // (a QuickTime file may refer to other files: none is followed)
    av_dict_set(&options, "enable_drefs", "0", 0);
    const int opened = avformat_open_input(&m->format, url, NULL, &options);
    free(url);
    av_dict_free(&options);
    if (opened < 0) return refuse(m, why, whyLength, "not a video file that is read here");
    // (reading what the streams are decodes a little of each: under the same limit)
    const unsigned streams = m->format->nb_streams;
    if (streams > 64) return refuse(m, why, whyLength, "too many streams");
    AVDictionary** each = calloc(streams ? streams : 1, sizeof *each);
    if (!each) return refuse(m, why, whyLength, "out of memory");
    for (unsigned i = 0; i < streams; ++i) {
        av_dict_set_int(&each[i], "max_pixels", (int64_t)SIDE_LIMIT * SIDE_LIMIT, 0);
        av_dict_set(&each[i], "threads", "1", 0);
    }
    const int read = avformat_find_stream_info(m->format, each);
    for (unsigned i = 0; i < streams; ++i) av_dict_free(&each[i]);
    free(each);
    if (read < 0) return refuse(m, why, whyLength, "the file's streams cannot be read");
    const AVCodec* decoder = NULL;
    m->stream = av_find_best_stream(m->format, AVMEDIA_TYPE_VIDEO, -1, -1, &decoder, 0);
    if (m->stream < 0 || !decoder) return refuse(m, why, whyLength, "no video in the file");
    // (only the video's packets are read)
    for (unsigned i = 0; i < m->format->nb_streams; ++i)
        if ((int)i != m->stream) m->format->streams[i]->discard = AVDISCARD_ALL;
    const AVStream* s = m->format->streams[m->stream];
    const AVCodecParameters* p = s->codecpar;
    if (p->width < 1 || p->height < 1 || p->width > SIDE_LIMIT || p->height > SIDE_LIMIT)
        return refuse(m, why, whyLength, "the video's size is not one drawn here");
    m->codec = avcodec_alloc_context3(decoder);
    if (!m->codec || avcodec_parameters_to_context(m->codec, p) < 0) return refuse(m, why, whyLength, "no decoder");
    m->codec->thread_count = 2;
    m->codec->thread_type = FF_THREAD_SLICE;
    m->codec->max_pixels = (int64_t)SIDE_LIMIT * SIDE_LIMIT;
    av_opt_set(m->codec, "codec_whitelist", CODECS, 0);
    if (avcodec_open2(m->codec, decoder, NULL) < 0) return refuse(m, why, whyLength, "the video's codec is not one read here");
    m->packet = av_packet_alloc();
    m->shown = av_frame_alloc();
    m->ahead = av_frame_alloc();
    if (!m->packet || !m->shown || !m->ahead) return refuse(m, why, whyLength, "out of memory");

    m->start = s->start_time != AV_NOPTS_VALUE ? s->start_time * av_q2d(s->time_base) : 0;
    if (s->duration != AV_NOPTS_VALUE) m->duration = s->duration * av_q2d(s->time_base);
    else if (m->format->duration != AV_NOPTS_VALUE) m->duration = m->format->duration / (double)AV_TIME_BASE;
    const double rate = av_q2d(s->avg_frame_rate);
    m->frameDuration = rate > 0.5 && rate < 1000 ? 1 / rate : 1.0 / 30;

    const AVPacketSideData* matrix =
        av_packet_side_data_get(p->coded_side_data, p->nb_coded_side_data, AV_PKT_DATA_DISPLAYMATRIX);
    if (matrix && matrix->size >= 9 * sizeof(int32_t)) {
        // (FFmpeg's angle is counterclockwise)
        const double angle = av_display_rotation_get((const int32_t*)matrix->data);
        if (isfinite(angle)) m->turn = (((int)lround(-angle / 90) % 4) + 4) % 4;
    }
    const double aspect = av_q2d(p->sample_aspect_ratio);
    int width = aspect > 0.1 && aspect < 10 ? (int)lround(p->width * aspect) : p->width;
    if (width < 1 || width > SIDE_LIMIT) width = p->width;
    info->duration = m->duration > 0 ? m->duration : 0;
    info->frameDuration = m->frameDuration;
    info->width = m->turn % 2 ? p->height : width;
    info->height = m->turn % 2 ? width : p->height;
    return m;
}

void oomedia_close(OoMedia* media)
{
    if (media) closeAll(media);
}

// the shown frame scaled and turned into `bgra`
static int draw(OoMedia* m, uint8_t* bgra, int width, int height, int stride)
{
    const AVFrame* f = m->shown;
    const int sideways = m->turn % 2;
    const int w = sideways ? height : width;
    const int h = sideways ? width : height;
    m->scale = sws_getCachedContext(m->scale, f->width, f->height, (enum AVPixelFormat)f->format, w, h, AV_PIX_FMT_BGRA,
                                    SWS_BILINEAR, NULL, NULL, NULL);
    if (!m->scale) return 0;
    // (high definition says 709 when it says nothing)
    const int space = f->colorspace == AVCOL_SPC_BT709 || (f->colorspace == AVCOL_SPC_UNSPECIFIED && f->height >= 720)
        ? SWS_CS_ITU709 : f->colorspace == AVCOL_SPC_BT2020_NCL ? SWS_CS_BT2020 : SWS_CS_ITU601;
    sws_setColorspaceDetails(m->scale, sws_getCoefficients(space), f->color_range == AVCOL_RANGE_JPEG,
                             sws_getCoefficients(SWS_CS_DEFAULT), 1, 0, 1 << 16, 1 << 16);
    uint8_t* upright = NULL;
    uint8_t* to[4] = { bgra, NULL, NULL, NULL };
    int line[4] = { stride, 0, 0, 0 };
    if (m->turn) {
        upright = av_malloc((size_t)w * h * 4);
        if (!upright) return 0;
        to[0] = upright;
        line[0] = w * 4;
    }
    const int ok = sws_scale(m->scale, (const uint8_t* const*)f->data, f->linesize, 0, f->height, to, line) == h;
    if (ok && m->turn) {
        for (int y = 0; y < height; ++y) {
            uint32_t* out = (uint32_t*)(bgra + (size_t)y * stride);
            for (int x = 0; x < width; ++x) {
                const int fromX = m->turn == 1 ? y : m->turn == 2 ? w - 1 - x : w - 1 - y;
                const int fromY = m->turn == 1 ? h - 1 - x : m->turn == 2 ? h - 1 - y : x;
                memcpy(&out[x], upright + ((size_t)fromY * w + fromX) * 4, 4);
            }
        }
    }
    av_free(upright);
    return ok;
}

double oomedia_frame(OoMedia* media, double seconds, uint8_t* bgra, int width, int height, int stride)
{
    if (!media || !isfinite(seconds)) return -1;
    if (bgra && (width < 1 || height < 1 || width > SIDE_LIMIT || height > SIDE_LIMIT || stride < width * 4)) return -1;
    const unsigned calledAt = atomic_load(&media->cancels);
    pthread_mutex_lock(&media->lock);
    media->calledAt = calledAt;
    media->deadline = now() + SECONDS_LIMIT;
    double at = -1;
    if (reach(media, seconds < 0 ? 0 : seconds) && (!bgra || draw(media, bgra, width, height, stride)))
        at = timeOf(media, media->shown);
    pthread_mutex_unlock(&media->lock);
    return at < 0 && at > -1 ? 0 : at;
}

void oomedia_cancel(OoMedia* media)
{
    if (media) atomic_fetch_add(&media->cancels, 1);
}

#else

OoMedia* oomedia_open(const char* path, OoMediaInfo* info, char* why, size_t whyLength)
{
    if (why && whyLength) snprintf(why, whyLength, "%s", "video is read on Linux only");
    return NULL;
}
void oomedia_close(OoMedia* media) {}
double oomedia_frame(OoMedia* media, double seconds, uint8_t* bgra, int width, int height, int stride) { return -1; }
void oomedia_cancel(OoMedia* media) {}

#endif
