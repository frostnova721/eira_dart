import 'dart:convert';
import 'dart:typed_data';

const int _maxDepth = 256;

final class EiraCodec {
  static const empty = 0, numTag = 1, text = 2, truth = 3, list = 4, map = 5;

  static Uint8List encode(Object? value) {
    final out = BytesBuilder();
    _write(value, out);
    return out.takeBytes();
  }

  static Object? decode(Uint8List bytes) {
    final reader = _Reader();
    final value = reader.readValue(bytes);

    if (reader.pos != bytes.length) {
      throw const FormatException("Extra bytes found after reading Eira value");
    }

    return value;
  }

  static void _write(Object? value, BytesBuilder out, {int depth = 0}) {
    if (depth > _maxDepth) {
      throw StateError("Value nesting supassed maximum depth of $_maxDepth");
    }

    switch (value) {
      case null:
        out.addByte(empty);
      case num n:
        out.addByte(numTag);
        final bytes = ByteData(8)..setFloat64(0, n.toDouble(), Endian.little);
        out.add(bytes.buffer.asUint8List());
      case String s:
        out.addByte(text);
        final bytes = utf8.encode(s);
        _writeCount(bytes.length, out);
        out.add(bytes);
      case bool b:
        out.addByte(truth);
        out.addByte(b ? 1 : 0);
      case List<Object?> items:
        out.addByte(list);
        _writeCount(items.length, out);
        for (final item in items) {
          _write(item, out, depth: depth + 1);
        }
      case Map<Object?, Object?> entries:
        out.addByte(map);
        _writeCount(entries.length, out);
        for (final entry in entries.entries) {
          _write(entry.key, out, depth: depth + 1);
          _write(entry.value, out, depth: depth + 1);
        }

      default:
        throw ArgumentError.value(value, 'value', 'Unsupported eira value');
    }
  }

  static void _writeCount(int count, BytesBuilder out) {
    final bytes = ByteData(4)..setUint32(0, count, Endian.little);
    out.add(bytes.buffer.asUint8List());
  }
}

final class _Reader {
  int pos = 0;

  Uint8List take(Uint8List bytes, int count) {
    if (count > bytes.length - pos) {
      throw const FormatException("Unexpected end of Eira Value.");
    }

    final start = pos;
    pos += count;
    return Uint8List.sublistView(bytes, start, pos);
  }

  Object? readValue(Uint8List bytes, {int depth = 0}) {
    if (depth > _maxDepth) {
      throw StateError("Value nesting supassed maximum depth of $_maxDepth");
    }

    final tag = take(bytes, 1)[0];
    switch (tag) {
      case EiraCodec.empty:
        return null;
      case EiraCodec.numTag:
        return ByteData.sublistView(take(bytes, 8)).getFloat64(0, Endian.little);
      case EiraCodec.text:
        final header = take(bytes, 4);
        // a uint32
        final len = ByteData.sublistView(header).getUint32(0, Endian.little);
        return utf8.decode(take(bytes, len));

      case EiraCodec.truth:
        return switch (take(bytes, 1).first) {
          0 => false,
          1 => true,
          _ => throw const FormatException("Invalid Eira truth byte"),
        };

      case EiraCodec.list:
        final header = take(bytes, 4);
        final len = ByteData.sublistView(header).getUint32(0, Endian.little);
        final List<Object?> list = [];
        for (int i = 0; i < len; i++) {
          final val = readValue(bytes, depth: depth + 1);
          list.add(val);
        }
        return list;

      case EiraCodec.map:
        final header = take(bytes, 4);
        final len = ByteData.sublistView(header).getUint32(0, Endian.little);
        final Map<Object?, Object?> map = {};
        for (int i = 0; i < len; i++) {
          final key = readValue(bytes, depth: depth + 1);
          final val = readValue(bytes, depth: depth + 1);
          map[key] = val;
        }
        return map;

      default:
        throw FormatException("Unsupported eira value tag: $tag");
    }
  }
}
