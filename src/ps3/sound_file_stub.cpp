// PS3 initial-build fallback: audio decoding is disabled until Ogg/Vorbis and
// a PS3 audio backend are available. SoundManager catches this error and uses
// its existing DummySoundSource, just as it does for other audio failures.

#include "audio/sound_file.hpp"

#include <stdexcept>
#include <string>

std::unique_ptr<SoundFile> load_sound_file(const std::string& filename)
{
  throw std::runtime_error("PS3 audio decoding is disabled: " + filename);
}

SoundFile::FileFormat SoundFile::get_file_format(PHYSFS_File*, const std::string&)
{
  return FORMAT_WAV;
}
