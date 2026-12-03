module pcm;

// @ {} [] # \ || != ~

struct PCM_TYPE
{
  bool little_endian = true; // If false, than it is BigEndian
  bool interleaved = true; // If not, the two channels are stored after one another

  uint channels = 0;

  uint bit_depth = 0;
  uint frequency = 0;
}

struct PCM_DATA
{
  PCM_TYPE type = PCM_TYPE();

  ubyte* data = null;
  size_t length = 0;
}
