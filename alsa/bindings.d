module alsa.bindings;

import betterc.stdlib : allocate_array;

// @ {} [] # \ || != ~

enum ALSA_FUNCTION : int
{
  PLAYBACK = 0,
  CAPTURE = 1,
  LAST = CAPTURE
}

enum ALSA_WORK_MODE : int
{
  BLOCK = 0,
  NONBLOCK = 0x00000001,
  ASYNC = 0x00000002,
  EINTR = 0x00000080
}

enum ALSA_PCM_INTERLEAVED : int
{
  MMAP_INTERLEAVED = 0,
  MMAP_NONINTERLEAVED = 1,
  MMAP_COMPLEX = 2,
  RW_INTERLEAVED = 3,
  RW_NONINTERLEAVED = 4,
  LAST = RW_NONINTERLEAVED
}

enum ALSA_PCM_BIT_DEPTH : int
{
  UNKNOWN = -1,
  S8 = 0,
  U8 = 1,
  S16_LE = 2,
  S16_BE = 3,
  U16_LE = 4,
  U16_BE = 5,
  S24_LE = 6,
  S24_BE = 7,
  U24_LE = 8,
  U24_BE = 9,
  S32_LE = 10,
  S32_BE = 11,
  U32_LE = 12,
  U32_BE = 13,
  FLOAT_LE = 14,
  FLOAT_BE = 15,
  FLOAT64_LE = 16,
  FLOAT64_BE = 17,
  IEC958_SUBFRAME_LE = 18,
  IEC958_SUBFRAME_BE = 19,
  MU_LAW = 20,
  A_LAW = 21,
  IMA_ADPCM = 22,
  MPEG = 23,
  GSM = 24,
  S20_LE = 25,
  S20_BE = 26,
  U20_LE = 27,
  U20_BE = 28,
  SPECIAL = 31,
  S24_3LE = 32,
  S24_3BE = 33,
  U24_3LE = 34,
  U24_3BE = 35,
  S20_3LE = 36,
  S20_3BE = 37,
  U20_3LE = 38,
  U20_3BE = 39,
  S18_3LE = 40,
  S18_3BE = 41,
  U18_3LE = 42,
  U18_3BE = 43,
  G723_24 = 44,
  G723_24_1B = 45,
  G723_40 = 46,
  G723_40_1B = 47,
  DSD_U8 = 48,
  DSD_U16_LE = 49,
  DSD_U32_LE = 50,
  DSD_U16_BE = 51,
  DSD_U32_BE = 52,
  LAST = DSD_U32_BE,
}

enum ALSA_RESAMPLE_MODE : int
{
  NO_RESAMPLE = 0,
  SOFT_RESAMPLE = 1
}

enum ALSA_RECOVER_MODE : int
{
  VERBOSE = 0,
  SILENT = 1
}

//region C-Bindings
extern (C) nothrow @nogc
{
  struct snd_pcm_t;
  struct snd_pcm_hw_params_t;

  alias snd_pcm_uframes_t = size_t;
  alias snd_pcm_sframes_t = ptrdiff_t;

  int snd_pcm_open(snd_pcm_t** pcm, const(char)* name, ALSA_FUNCTION stream, ALSA_WORK_MODE mode);
  int snd_pcm_close(snd_pcm_t* pcm);

  int snd_pcm_set_params(
    snd_pcm_t* pcm, ALSA_PCM_BIT_DEPTH format,
    ALSA_PCM_INTERLEAVED access, uint channels,
    uint rate, ALSA_RESAMPLE_MODE soft_resample,
    uint latency
  );

  snd_pcm_sframes_t snd_pcm_writei(snd_pcm_t* pcm, const(void)* buffer, snd_pcm_uframes_t size);
  int snd_pcm_drain(snd_pcm_t* pcm);
  int snd_pcm_recover(snd_pcm_t* pcm, int err, int silent);

  int snd_pcm_hw_params_malloc(snd_pcm_hw_params_t** ptr);
  void snd_pcm_hw_params_free(snd_pcm_hw_params_t* obj);
  int snd_pcm_hw_params_any(snd_pcm_t* pcm, snd_pcm_hw_params_t* params);

  int snd_pcm_hw_params_test_format(
    snd_pcm_t* pcm,
    snd_pcm_hw_params_t* params,
    ALSA_PCM_BIT_DEPTH val
  );

  const(char)* snd_pcm_format_name(ALSA_PCM_BIT_DEPTH format);
  const(char)* snd_pcm_format_description(ALSA_PCM_BIT_DEPTH format);
}
//endregion

/// Checks which PCM encodings (formats) are supported by the system for the given ALSA device and stream.
/// Returns a heap-allocated slice of supported formats (free with `betterc.stdlib.free`).
nothrow @nogc
ALSA_PCM_BIT_DEPTH[] get_supported_formats(
  const(char)* device = "default",
  ALSA_FUNCTION stream = ALSA_FUNCTION.PLAYBACK
)
{
  snd_pcm_t* handle = null;
  if (snd_pcm_open(&handle, device, stream, ALSA_WORK_MODE.NONBLOCK) < 0)
    return [];

  snd_pcm_hw_params_t* hw_params = null;
  if (snd_pcm_hw_params_malloc(&hw_params) < 0 || hw_params is null)
  {
    snd_pcm_close(handle);
    return [];
  }

  if (snd_pcm_hw_params_any(handle, hw_params) < 0)
  {
    snd_pcm_hw_params_free(hw_params);
    snd_pcm_close(handle);
    return [];
  }

  ALSA_PCM_BIT_DEPTH[ALSA_PCM_BIT_DEPTH.LAST + 1] buffer = void;
  size_t count = 0;

  for (int i = ALSA_PCM_BIT_DEPTH.S8; i <= ALSA_PCM_BIT_DEPTH.LAST; i++)
  {
    ALSA_PCM_BIT_DEPTH fmt = cast(ALSA_PCM_BIT_DEPTH) i;
    if (snd_pcm_format_name(fmt) is null)
      continue;

    if (snd_pcm_hw_params_test_format(handle, hw_params, fmt) == 0)
    {
      buffer[count++] = fmt;
    }
  }

  snd_pcm_hw_params_free(hw_params);
  snd_pcm_close(handle);

  if (count == 0)
    return [];

  ALSA_PCM_BIT_DEPTH[] supported = allocate_array!ALSA_PCM_BIT_DEPTH(count);
  if (supported.ptr is null)
    return [];

  for (size_t i = 0; i < count; i++)
    supported[i] = buffer[i];

  return supported;
}
