module alsa.pcm_player;

import alsa.bindings;

import betterc.convert : toString;
import betterc.stdio : print;
import betterc.stdlib : free;

import pcm;

// @ {} [] # \ || != ~

const RING_BUFFER_DELAY = 500_000;

nothrow @nogc
bool pcm_type_works_natively(ref const(PCM_TYPE) pcmType)
{
  ALSA_PCM_BIT_DEPTH[] types = get_supported_formats();
  string formatted = toString(types);
  if (formatted !is null)
  {
    print(formatted);
    free(cast(void*) formatted.ptr);
  }

  ALSA_PCM_BIT_DEPTH target = ALSA_PCM_BIT_DEPTH.UNKNOWN;
  if (pcmType.bit_depth == 8)
    target = ALSA_PCM_BIT_DEPTH.U8;
  else if (pcmType.bit_depth == 16)
    target = pcmType.little_endian ? ALSA_PCM_BIT_DEPTH.S16_LE : ALSA_PCM_BIT_DEPTH.S16_BE;
  else if (pcmType.bit_depth == 24)
    target = pcmType.little_endian ? ALSA_PCM_BIT_DEPTH.S24_LE : ALSA_PCM_BIT_DEPTH.S24_BE;
  else if (pcmType.bit_depth == 32)
    target = pcmType.little_endian ? ALSA_PCM_BIT_DEPTH.S32_LE : ALSA_PCM_BIT_DEPTH.S32_BE;

  bool supported = false;
  foreach (t; types)
  {
    if (t == target)
    {
      supported = true;
      break;
    }
  }

  free(types.ptr);
  return supported;
}

/// Plays 16-bit little-endian interleaved PCM audio via ALSA.
bool play(ref const(PCM_DATA) pcmData)
{
  if (
    pcmData.data is null ||
    pcmData.length == 0 || !pcmData.type.little_endian ||
    !pcmData.type.interleaved || pcmData.type.bit_depth % 8 != 0 ||
    pcmData.type.channels == 0 || pcmData.type.frequency == 0)
  {
    print("pcmData is invalid, when trying to play.");
    return false;
  }

  const size_t bytesPerFrame = (pcmData.type.bit_depth / 8) * pcmData.type.channels;
  if (pcmData.length % bytesPerFrame != 0)
  {
    print("pcmData is invalid, when trying to play.");
    return false;
  }

  const snd_pcm_uframes_t totalFrames = pcmData.length / bytesPerFrame;

  snd_pcm_t* handle = null;

  int err = snd_pcm_open(
    &handle,
    "default",
    ALSA_FUNCTION.PLAYBACK,
    ALSA_WORK_MODE.BLOCK
  );

  if (err < 0)
  {
    print("Could not open ALSA port.");
    return false;
  }

  //TODO: Update to match the PCM type provided
  ALSA_PCM_BIT_DEPTH format = pcmData.type.bit_depth == 16 ? ALSA_PCM_BIT_DEPTH.S16_LE
    : ALSA_PCM_BIT_DEPTH.U8;

  err = snd_pcm_set_params(
    handle,
    format,
    ALSA_PCM_INTERLEAVED.RW_INTERLEAVED,
    pcmData.type.channels,
    pcmData.type.frequency,
    ALSA_RESAMPLE_MODE.SOFT_RESAMPLE,
    RING_BUFFER_DELAY
  );

  if (err < 0)
  {
    int errc = snd_pcm_close(handle);
    print("Failed to set Stream Params on ALSA");
    return false;
  }

  size_t offsetFrames = 0;
  while (offsetFrames < totalFrames)
  {
    const snd_pcm_uframes_t remaining = totalFrames - offsetFrames;
    const ubyte* ptr = pcmData.data + offsetFrames * bytesPerFrame;
    const snd_pcm_sframes_t written = snd_pcm_writei(handle, ptr, remaining);

    if (written < 0)
    {
      err = snd_pcm_recover(handle, cast(int) written, ALSA_RECOVER_MODE.SILENT);
      if (err < 0)
      {
        int rerr = snd_pcm_close(handle);
        print("Could not recover from error");
        return false;
      }
      continue;
    }
    offsetFrames += cast(size_t) written;
  }

  err = snd_pcm_drain(handle);
  int cerr = snd_pcm_close(handle);
  return err == 0 && cerr == 0;
}
