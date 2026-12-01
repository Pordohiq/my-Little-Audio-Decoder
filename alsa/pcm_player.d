module alsa.pcm_player;

import betterc.stdio : print;

import pcm : PCM_DATA;

// @ {} [] # \ || != ~

extern (C) nothrow @nogc:

struct snd_pcm_t;
alias snd_pcm_uframes_t = size_t;
alias snd_pcm_sframes_t = ptrdiff_t;

int snd_pcm_open(snd_pcm_t** pcm, const(char)* name, int stream, int mode);
int snd_pcm_close(snd_pcm_t* pcm);

int snd_pcm_set_params(
  snd_pcm_t* pcm, int format,
  int access, uint channels,
  uint rate, int soft_resample,
  uint latency
);

snd_pcm_sframes_t snd_pcm_writei(snd_pcm_t* pcm, const(void)* buffer, snd_pcm_uframes_t size);
int snd_pcm_drain(snd_pcm_t* pcm);
int snd_pcm_recover(snd_pcm_t* pcm, int err, int silent);

/// Plays 16-bit little-endian interleaved PCM audio via ALSA.
bool play(ref const(PCM_DATA) pcmData)
{
  if (
    pcmData.data is null ||
    pcmData.length == 0 || !pcmData.little_endian ||
    !pcmData.interleaved || pcmData.bit_depth != 16 ||
    pcmData.channels == 0 || pcmData.frequency == 0)
  {
    print("pcmData is invalid, when trying to play.");
    return false;
  }

  const size_t bytesPerFrame = 2 * pcmData.channels; // 2, because only bit depth 16 is allowed and 16 is 2 bytes
  if (pcmData.length % bytesPerFrame != 0)
  {
    print("pcmData is invalid, when trying to play.");
    return false;
  }

  const snd_pcm_uframes_t totalFrames = pcmData.length / bytesPerFrame;

  snd_pcm_t* handle = null;

  int err = snd_pcm_open(&handle, "default", 0 /*play provided pcm*/ , 0 /*no buffering*/ );
  if (err < 0)
  {
    print("Could not open ALSA port.");
    return false;
  }

  err = snd_pcm_set_params(
    handle,
    2, // S16_LE
    3, // interleaved PCM
    pcmData.channels,
    pcmData.frequency,
    1, // ALSA may RESAMPLE PCM

    // The audio doesn't have to be realtime and can have a delay of 0.5s
    500_000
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
      err = snd_pcm_recover(handle, cast(int) written, 0 /* silent */ );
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
