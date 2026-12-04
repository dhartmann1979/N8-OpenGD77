/*
 * N8-DMR-RTX: Sprachausgabe fuer DMR mit dem N8-Vocoder. GPL-3.0-or-later.
 */
#include "n8/dmr_codec.h"
#include "core/audio_stream.h"
#include "core/threads.h"
#include "n8vocoder.h"
#include <pthread.h>
#include <string.h>
#include <errno.h>

#define QUEUE_LEN    12                 /* vier Bursts zu je drei Rahmen */
#define PREBUFFER    3                  /* erst ab einem Burst spielen */
#define DMA_SAMPLES  (N8V_SAMPLES * 2)  /* Doppelpuffer, je 20 ms */
#define THREAD_STACK 3072               /* der Vocoder rechnet auf eigenem Stack */

static pthread_t       thread;
static pthread_mutex_t qMutex = PTHREAD_MUTEX_INITIALIZER;
static volatile bool   running;
static volatile bool   reqStop;
static pathId          outPath;

static uint8_t queue[QUEUE_LEN][DMRCODEC_FRAME_BYTES];
static uint8_t rdPos;
static uint8_t wrPos;
static uint8_t count;

static bool popFrame(uint8_t *frame)
{
    bool ok = false;

    pthread_mutex_lock(&qMutex);
    if (count > 0) {
        memcpy(frame, queue[rdPos], DMRCODEC_FRAME_BYTES);
        rdPos = (rdPos + 1) % QUEUE_LEN;
        count--;
        ok = true;
    }
    pthread_mutex_unlock(&qMutex);

    return ok;
}

static void *decodeThread(void *arg)
{
    (void) arg;
    /* Auf dem Thread-Stack (grosses RAM): das CCM ist fuer DMA nicht erreichbar */
    stream_sample_t audioBuf[DMA_SAMPLES];
    bool playing = false;

    memset(audioBuf, 0, sizeof(audioBuf));
    streamId oStream = audioStream_start(outPath, audioBuf, DMA_SAMPLES, 8000,
                                         STREAM_OUTPUT | BUF_CIRC_DOUBLE);
    if (oStream < 0) {
        pthread_detach(pthread_self());
        running = false;
        return NULL;
    }

    n8v_decoder_init();
    outputStream_sync(oStream, false);

    while (reqStop == false) {
        if (audioPath_getStatus(outPath) != PATH_OPEN)
            break;

        stream_sample_t *buf = outputStream_getIdleBuffer(oStream);
        if (buf == NULL)
            break;

        uint8_t frame[DMRCODEC_FRAME_BYTES];
        if ((playing == false) && (count >= PREBUFFER))
            playing = true;

        if (playing && popFrame(frame)) {
            n8v_decode(frame, buf);
        } else {
            if (count == 0)
                playing = false;
            memset(buf, 0, N8V_SAMPLES * sizeof(stream_sample_t));
        }

        outputStream_sync(oStream, true);
    }

    audioStream_stop(oStream);

    if (reqStop == false)
        pthread_detach(pthread_self());

    running = false;
    return NULL;
}

bool dmrcodec_startDecode(const pathId path)
{
    if (audioPath_getStatus(path) != PATH_OPEN)
        return false;

    if (running)
        return (path == outPath);

    pthread_mutex_lock(&qMutex);
    rdPos = 0;
    wrPos = 0;
    count = 0;
    pthread_mutex_unlock(&qMutex);

    outPath = path;
    reqStop = false;
    running = true;

    pthread_attr_t attr;
    pthread_attr_init(&attr);
#if defined(_MIOSIX)
    pthread_attr_setstacksize(&attr, THREAD_STACK);
    struct sched_param param;
    param.sched_priority = THREAD_PRIO_HIGH;
    pthread_attr_setschedparam(&attr, &param);
#endif

    if (pthread_create(&thread, &attr, decodeThread, NULL) != 0)
        running = false;

    return running;
}

void dmrcodec_stop(void)
{
    if (running == false)
        return;

    reqStop = true;
    pthread_join(thread, NULL);
    running = false;
}

bool dmrcodec_running(void)
{
    return running;
}

int dmrcodec_pushFrame(const uint8_t *frame9)
{
    if (running == false)
        return -EPERM;

    int ret = 0;
    pthread_mutex_lock(&qMutex);
    if (count < QUEUE_LEN) {
        memcpy(queue[wrPos], frame9, DMRCODEC_FRAME_BYTES);
        wrPos = (wrPos + 1) % QUEUE_LEN;
        count++;
    } else {
        ret = -EAGAIN;
    }
    pthread_mutex_unlock(&qMutex);

    return ret;
}

bool dmrcodec_queueEmpty(void)
{
    return (running == false) || (count == 0);
}
