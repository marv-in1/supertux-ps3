#pragma once

/* Minimal OpenAL declarations for the PS3 no-audio stub. */
#ifdef __cplusplus
extern "C" {
#endif

typedef char ALchar;
typedef int ALint;
typedef unsigned int ALuint;
typedef int ALenum;
typedef int ALsizei;
typedef float ALfloat;
typedef double ALdouble;
typedef int ALboolean;
typedef void ALvoid;

#define AL_NONE 0
#define AL_FALSE 0
#define AL_TRUE 1
#define AL_NO_ERROR 0
#define AL_SOURCE_RELATIVE 0x202
#define AL_SOURCE_STATE 0x210
#define AL_BUFFERS_QUEUED 0x215
#define AL_BUFFERS_PROCESSED 0x216
#define AL_BUFFER 0x1009
#define AL_INITIAL 0x1011
#define AL_PLAYING 0x1012
#define AL_PAUSED 0x1013
#define AL_STOPPED 0x1014
#define AL_FORMAT_MONO8 0x1100
#define AL_FORMAT_MONO16 0x1101
#define AL_FORMAT_STEREO8 0x1102
#define AL_FORMAT_STEREO16 0x1103
#define AL_POSITION 0x1004
#define AL_VELOCITY 0x1006
#define AL_LOOPING 0x1007
#define AL_PITCH 0x1003
#define AL_GAIN 0x100A
#define AL_ORIENTATION 0x100F
#define AL_REFERENCE_DISTANCE 0x1020
#define AL_VENDOR 0xB001
#define AL_VERSION 0xB002
#define AL_RENDERER 0xB003
#define AL_EXTENSIONS 0xB004

void alGenSources(ALsizei n, ALuint* sources);
void alDeleteSources(ALsizei n, const ALuint* sources);
void alGenBuffers(ALsizei n, ALuint* buffers);
void alDeleteBuffers(ALsizei n, const ALuint* buffers);
void alBufferData(ALuint buffer, ALenum format, const ALvoid* data,
                  ALsizei size, ALsizei frequency);
void alSourcei(ALuint source, ALenum param, ALint value);
void alSourcef(ALuint source, ALenum param, ALfloat value);
void alSource3f(ALuint source, ALenum param, ALfloat v1, ALfloat v2, ALfloat v3);
void alSourcePlay(ALuint source);
void alSourcePause(ALuint source);
void alSourceStop(ALuint source);
void alSourceRewindv(ALsizei n, const ALuint* sources);
void alGetSourcei(ALuint source, ALenum param, ALint* value);
void alSourceQueueBuffers(ALuint source, ALsizei n, const ALuint* buffers);
void alSourceUnqueueBuffers(ALuint source, ALsizei n, ALuint* buffers);
void alListener3f(ALenum param, ALfloat v1, ALfloat v2, ALfloat v3);
void alListenerfv(ALenum param, const ALfloat* values);
ALenum alGetError(void);
const ALchar* alGetString(ALenum param);

#ifdef __cplusplus
}
#endif
