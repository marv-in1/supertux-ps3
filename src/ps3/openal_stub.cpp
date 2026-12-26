// No-op OpenAL backend used only for the initial PS3 cross-build.
// It deliberately does not produce audio; a real PS3 audio backend can replace
// this target without changing the game's SoundManager interface.

#include <al.h>
#include <alc.h>

#include <cstddef>

struct ALCdevice { int unused; };
struct ALCcontext { int unused; };

namespace {
ALCdevice g_device{};
ALCcontext g_context{};
ALuint g_next_id = 1;
}

extern "C" {

ALCdevice* alcOpenDevice(const ALCchar*)
{
  return &g_device;
}

ALCboolean alcCloseDevice(ALCdevice*)
{
  return ALC_TRUE;
}

ALCcontext* alcCreateContext(ALCdevice*, const ALCint*)
{
  return &g_context;
}

void alcDestroyContext(ALCcontext*)
{
}

ALCboolean alcMakeContextCurrent(ALCcontext*)
{
  return ALC_TRUE;
}

void alcProcessContext(ALCcontext*)
{
}

ALCenum alcGetError(ALCdevice*)
{
  return ALC_NO_ERROR;
}

const ALCchar* alcGetString(ALCdevice*, ALCenum)
{
  return "PS3 no-audio stub";
}

void alGenSources(ALsizei n, ALuint* sources)
{
  for (ALsizei i = 0; i < n; ++i) sources[i] = g_next_id++;
}

void alDeleteSources(ALsizei, const ALuint*)
{
}

void alGenBuffers(ALsizei n, ALuint* buffers)
{
  for (ALsizei i = 0; i < n; ++i) buffers[i] = g_next_id++;
}

void alDeleteBuffers(ALsizei, const ALuint*)
{
}

void alBufferData(ALuint, ALenum, const ALvoid*, ALsizei, ALsizei)
{
}

void alSourcei(ALuint, ALenum, ALint)
{
}

void alSourcef(ALuint, ALenum, ALfloat)
{
}

void alSource3f(ALuint, ALenum, ALfloat, ALfloat, ALfloat)
{
}

void alSourcePlay(ALuint)
{
}

void alSourcePause(ALuint)
{
}

void alSourceStop(ALuint)
{
}

void alSourceRewindv(ALsizei, const ALuint*)
{
}

void alGetSourcei(ALuint, ALenum param, ALint* value)
{
  if (!value) return;
  if (param == AL_SOURCE_STATE) {
    *value = AL_STOPPED;
  } else {
    *value = 0;
  }
}

void alSourceQueueBuffers(ALuint, ALsizei, const ALuint*)
{
}

void alSourceUnqueueBuffers(ALuint, ALsizei, ALuint* buffers)
{
  if (buffers) buffers[0] = 0;
}

void alListener3f(ALenum, ALfloat, ALfloat, ALfloat)
{
}

void alListenerfv(ALenum, const ALfloat*)
{
}

ALenum alGetError(void)
{
  return AL_NO_ERROR;
}

const ALchar* alGetString(ALenum)
{
  return "PS3 no-audio stub";
}

} // extern "C"
