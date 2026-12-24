module audio.flac;

import audio_data;

import container.flac;

import betterc.algorithm : toLowercase;
import betterc.stdio;
import betterc.stdlib;
import betterc.stdint;
import betterc.convert;
import betterc.cstring;

const ubyte[4] FLAC_HEADER = ['f', 'L', 'a', 'C'];
const ubyte STREAMINFO_SIZE = 34;

extern (C) export pure nothrow @nogc @trusted
bool is_stream_flac(ubyte[] stream)
{
  if (stream.length < 4)
    return false;

  ubyte[4] flac_header = stream[0 .. 4];

  return flac_header == FLAC_HEADER;
}

extern (C) export nothrow @nogc
bool is_file_flac(FILE* file)
{
  if (file == null)
    return false;

  ubyte[4] header;

  ulong bytes_read = read_buffer(file, header.ptr, 4, 0);

  if (bytes_read != 4)
    return false;

  return is_stream_flac(header);
}

//region Specs
extern (C) export pure nothrow @nogc @safe
struct FlacSpecs
{
  ushort min_block_size;
  ushort max_block_size;
  uint min_frame_size; // 0 if unknown
  uint max_frame_size; // 0 if unknown

  uint sample_rate;
  ubyte num_channels;
  ubyte bit_depth;
  ulong num_interchannel_samples; // 0 if unknown

  ubyte[16] md5_checksum;
}

extern (C) export nothrow @nogc
FlacSpecs read_file_specs_flac(FILE* file)
{
  if (!file)
    return FlacSpecs();

  if (!file.is_file_flac)
    return FlacSpecs();

  ulong streaminfo_block_position = file.get_block_pointer(ContainerType.STREAMINFO);

  ubyte[] streaminfo_block = read_block_body(file, streaminfo_block_position);

  FlacSpecs fs = FlacSpecs();

  if (streaminfo_block.length != STREAMINFO_SIZE)
    return FlacSpecs();

  fs.min_block_size = (streaminfo_block[0 .. 2]).asUshort(ENDIAN.BIG);
  if (16 > fs.min_block_size || fs.min_block_size > 65_535)
    return FlacSpecs();

  fs.max_block_size = (streaminfo_block[2 .. 4]).asUshort(ENDIAN.BIG);
  if (16 > fs.max_block_size || fs.max_block_size > 65_535)
    return FlacSpecs();

  ubyte[4] buf = [
    0, streaminfo_block[4], streaminfo_block[5], streaminfo_block[6]
  ];
  fs.min_frame_size = buf.asUint(ENDIAN.BIG);

  buf = [0, streaminfo_block[7], streaminfo_block[8], streaminfo_block[9]];
  fs.max_frame_size = buf.asUint(ENDIAN.BIG);

  buf = [0, streaminfo_block[10], streaminfo_block[11], streaminfo_block[12]];
  fs.sample_rate = buf.asUint(ENDIAN.BIG) >> 4;

  fs.num_channels = cast(ubyte)(streaminfo_block[12].bit_subrange(1, 3) + 1);

  buf = [0, 0, streaminfo_block[12], streaminfo_block[13]];
  fs.bit_depth = cast(ubyte)(buf[2 .. 4].asUshort(ENDIAN.BIG).bit_subrange(4, 8) + 1);

  ubyte[8] bbuf = [
    0, 0, 0, streaminfo_block[13], streaminfo_block[14], streaminfo_block[15],
    streaminfo_block[16], streaminfo_block[17]
  ];
  fs.num_interchannel_samples = bbuf.asUlong(ENDIAN.BIG).bit_subrange(0, 35);

  const ubyte MD5_CHECKSUM_OFFSET = 18;
  for (ubyte i = 0; i < fs.md5_checksum.length; i++)
  {
    fs.md5_checksum[i] = streaminfo_block[i + MD5_CHECKSUM_OFFSET];
  }

  return fs;
}
//endregion
//region AudioMetaData
extern (C) export nothrow @nogc
AudioMetaData read_metadata_flac(FILE* file)
{
  if (!file)
    return AudioMetaData();

  if (!file.is_file_flac)
    return AudioMetaData();

  ulong vorbis_comment_block_position = file.get_block_pointer(ContainerType.VORBIS_COMMENT);

  ubyte[] vorbis_comment_block = read_block_body(file, vorbis_comment_block_position);

  AudioMetaData amd = AudioMetaData();

  ulong pointer = 0;

  uint vendor_string_length = vorbis_comment_block[0 .. 4].asUint(ENDIAN.LITTLE);
  pointer += 4;
  ubyte[] vendor_string = copy_array!ubyte(vorbis_comment_block, pointer, pointer + vendor_string_length);
  pointer += vendor_string_length;

  if (vendor_string.length != vendor_string_length)
    return AudioMetaData();

  amd.other_values.set_value(Cstring("Vendor String"), Cstring(vendor_string));

  uint num_data_fields = (vorbis_comment_block[pointer .. pointer + 4])[0 .. 4]
    .asUint(ENDIAN.LITTLE);
  pointer += 4;

  // Verify for pointer overflow. ISSUE 2.
  for (uint i = 0; i < num_data_fields; i++)
  {
    uint field_length = (vorbis_comment_block[pointer .. pointer + 4])[0 .. 4]
      .asUint(ENDIAN.LITTLE);
    pointer += 4;

    ubyte[] field = vorbis_comment_block[pointer .. pointer + field_length];
    pointer += field_length;

    if (field.length != field_length)
      continue;

    Cstring[] key_value = Cstring(field).splitByFirst('=');
    if (key_value.length != 2)
    {
      continue;
    }

    Cstring key = key_value[0];
    Cstring value = key_value[1];

    key.toLowercase;

    if (key == Cstring("title"))
      amd.title = value;

    else if (key == Cstring("artist"))
      amd.artist = value;

    else if (key == Cstring("album"))
      amd.album = value;

    else if (key == Cstring("tracknumber") || key == Cstring("track"))
      amd.track_number = value;

    else if (key == Cstring("date"))
      amd.date = value;

    else if (key == Cstring("genre"))
      amd.genre = value;

    else
      amd.other_values.set_value(key, value);
  }

  return amd;
}
//endregion
