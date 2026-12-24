module betterc.convert;

import betterc.stdlib : allocate_array, allocate, free;

import core.stdc.stdio : snprintf;

public nothrow @nogc
string join_array(string[] arr, string delim = ", ")
{
  if (arr.length == 0)
  {
    char* buffer = cast(char*) allocate(2);
    if (!buffer)
      return null;
    buffer[0] = '[';
    buffer[1] = ']';
    return cast(string) buffer[0 .. 2];
  }

  size_t totalLen = 2;
  foreach (i, s; arr)
  {
    totalLen += s.length;
    if (i + 1 < arr.length)
    {
      totalLen += delim.length;
    }
  }

  char* buffer = cast(char*) allocate(totalLen);
  if (!buffer)
    return null;

  buffer[0] = '[';
  size_t offset = 1;

  foreach (i, s; arr)
  {
    foreach (j; 0 .. s.length)
    {
      buffer[offset + j] = s[j];
    }
    offset += s.length;

    if (i + 1 < arr.length)
    {
      foreach (j; 0 .. delim.length)
      {
        buffer[offset + j] = delim[j];
      }
      offset += delim.length;
    }
  }

  buffer[offset] = ']';

  return cast(string) buffer[0 .. totalLen];
}

//region toString
public nothrow @nogc
string toString(long value)
{
  int len = snprintf(null, 0, "%lld".ptr, value);
  if (len <= 0)
    return null;

  char* buf = cast(char*) allocate(len + 1);
  if (!buf)
    return null;

  snprintf(buf, len + 1, "%lld".ptr, value);

  return cast(string) buf[0 .. len];
}

string toString(double value, int precision = 6)
{
  int len = snprintf(null, 0, "%.*f".ptr, precision, value);
  if (len <= 0)
    return null;

  char* buf = cast(char*) allocate(len + 1);
  if (!buf)
    return null;

  snprintf(buf, len + 1, "%.*f".ptr, precision, value);

  return cast(string) buf[0 .. len];
}

string toString(ubyte value)
{
  char[3] buffer;
  snprintf(buffer.ptr, buffer.length, "%02x", value);
  return buffer[0 .. 2].idup;
}

string toString(const ubyte[] values)
{
  if (values.length == 0)
    return [];

  auto hexArrStorage = cast(string*) allocate(values.length * string.sizeof);
  if (!hexArrStorage)
    return null;
  string[] hexArr = hexArrStorage[0 .. values.length];

  foreach (i, val; values)
  {
    char* buf = cast(char*) allocate(3);
    if (!buf)
      return null;
    snprintf(buf, 3, "%02x", val);
    hexArr[i] = cast(string) buf[0 .. 2];
  }

  string result = join_array(hexArr, ", ");

  foreach (s; hexArr)
  {
    free(cast(void*) s.ptr);
  }
  free(hexArr.ptr);

  return result;
}

nothrow @nogc
string toString(E)(E value) if (is(E == enum))
{
  return toString(cast(long) value);
}

nothrow @nogc
string toString(E)(const E[] values) if (is(E == enum))
{
  if (values.length == 0)
    return "[]";

  string* strArrStorage = cast(string*) allocate(values.length * string.sizeof);
  if (!strArrStorage)
    return null;
  string[] strArr = strArrStorage[0 .. values.length];

  foreach (i, val; values)
  {
    string s = toString(val);
    if (!s)
    {
      foreach (j; 0 .. i)
        free(cast(void*) strArr[j].ptr);
      free(strArr.ptr);
      return null;
    }
    strArr[i] = s;
  }

  string result = join_array(strArr, ", ");

  foreach (s; strArr)
  {
    free(cast(void*) s.ptr);
  }
  free(strArr.ptr);

  return result;
}
//endregion
//region asBytes
public pure nothrow @nogc @trusted
ubyte[] asBytes(string text)
{
  return cast(ubyte[]) text;
}
//endregion
//region asAddress
nothrow @nogc
string toAddress(ulong value)
{
  char[] buffer = allocate_array!char(16);
  const char[] hexDigits = "0123456789abcdef";

  for (size_t i = 0; i < 16; i++)
  {
    buffer[15 - i] = hexDigits[(value >> (i * 4)) & 0xF];
  }

  return cast(string) buffer;
}
//endregion
//region as(Ulong/Uint/...)
public immutable
enum ENDIAN : bool
{
  LITTLE = false,
  BIG = true
}

public pure nothrow @nogc @safe
ulong asUlong(ubyte[8] bytes, ENDIAN endian = ENDIAN.LITTLE)
{
  if (endian == ENDIAN.LITTLE)
  {
    return (cast(ulong) bytes[0]) |
      (cast(ulong) bytes[1] << 8) |
      (
        cast(ulong) bytes[2] << 16) |
      (cast(ulong) bytes[3] << 24) |
      (
        cast(ulong) bytes[4] << 32) |
      (cast(ulong) bytes[5] << 40) |
      (
        cast(ulong) bytes[6] << 48) |
      (cast(ulong) bytes[7] << 56);
  }
  else
  {
    return (cast(ulong) bytes[7]) |
      (cast(ulong) bytes[6] << 8) |
      (
        cast(ulong) bytes[5] << 16) |
      (cast(ulong) bytes[4] << 24) |
      (
        cast(ulong) bytes[3] << 32) |
      (cast(ulong) bytes[2] << 40) |
      (
        cast(ulong) bytes[1] << 48) |
      (cast(ulong) bytes[0] << 56);
  }
}

public pure nothrow @nogc @safe
uint asUint(ubyte[4] bytes, ENDIAN endian = ENDIAN.LITTLE)
{
  if (endian == ENDIAN.LITTLE)
  {
    return (cast(uint) bytes[0]) |
      (cast(uint) bytes[1] << 8) |
      (
        cast(uint) bytes[2] << 16) |
      (cast(uint) bytes[3] << 24);
  }
  else
  {
    return (cast(uint) bytes[3]) |
      (cast(uint) bytes[2] << 8) |
      (
        cast(uint) bytes[1] << 16) |
      (cast(uint) bytes[0] << 24);
  }
}

public pure nothrow @nogc @safe
ushort asUshort(ubyte[2] bytes, ENDIAN endian = ENDIAN.LITTLE)
{
  if (endian == ENDIAN.LITTLE)
  {
    return (cast(ushort) bytes[0]) | (cast(ushort) bytes[1] << 8);
  }
  else
  {
    return (cast(ushort) bytes[1]) | (cast(ushort) bytes[0] << 8);
  }
}
//endregion
//region toUbyte
pure nothrow @safe @nogc
ubyte toUbyte(const uint value)
{
  if (value > ubyte.max)
  {
    return 0;
  }

  return cast(ubyte) value;
}
//endregion
