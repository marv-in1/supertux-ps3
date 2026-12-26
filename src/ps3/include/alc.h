#pragma once

/* Minimal ALC declarations for the PS3 no-audio stub. */
#ifdef __cplusplus
extern "C" {
#endif

typedef char ALCchar;
typedef int ALCint;
typedef unsigned int ALCuint;
typedef int ALCenum;
typedef int ALCsizei;
typedef int ALCboolean;
typedef void ALCvoid;
typedef struct ALCdevice ALCdevice;
typedef struct ALCcontext ALCcontext;

#define ALC_FALSE 0
#define ALC_TRUE 1
#define ALC_NO_ERROR 0

ALCdevice* alcOpenDevice(const ALCchar* deviceName);
ALCboolean alcCloseDevice(ALCdevice* device);
ALCcontext* alcCreateContext(ALCdevice* device, const ALCint* attrlist);
void alcDestroyContext(ALCcontext* context);
ALCboolean alcMakeContextCurrent(ALCcontext* context);
void alcProcessContext(ALCcontext* context);
ALCenum alcGetError(ALCdevice* device);
const ALCchar* alcGetString(ALCdevice* device, ALCenum param);

#ifdef __cplusplus
}
#endif
