module app;

import betterc.convert;
import betterc.stdio;

import audio.wave;
import audio.flac;

import container.riff;

version (ALSA)
{
  import alsa.pcm_player;
  import alsa.bindings;
}

import pcm;

// @ {} [] # \ || != ~

extern (C)
int main(int argc, char** argv)
{
  version (Profile)
  {
    FILE* log_file = fopen("allocations_log.txt", "w");
    if (log_file)
      fclose(log_file);
  }

  string[] args = parse_arguments(argc, argv);

  print("This is a very empty project till now...");
  print(args);

  version (ALSA)
  {
    print(get_supported_formats.toString);
  }

  if (args.length > 1)
  {
    FILE* file = open_file(args[1], FileMode.READ_BYTES);
    if (file.is_file_wave)
    {
      read_file_specs_wave(file);
      read_metadata_wave(file);
      PCM_DATA audio = read_file_pcm_data(file);

      version (ALSA)
      {
        audio.play();
      }
    }
    close_file(file);
  }

  return 0;
}
