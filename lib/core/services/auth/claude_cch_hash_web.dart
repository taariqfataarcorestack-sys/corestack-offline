final _mask = BigInt.parse('ffffffffffffffff', radix: 16);
final _prime1 = BigInt.parse('9e3779b185ebca87', radix: 16);
final _prime2 = BigInt.parse('c2b2ae3d27d4eb4f', radix: 16);
final _prime3 = BigInt.parse('165667b19e3779f9', radix: 16);
final _prime4 = BigInt.parse('85ebca77c2b2ae63', radix: 16);
final _prime5 = BigInt.parse('27d4eb2f165667c5', radix: 16);
final _seed = BigInt.parse('4d659218e32a3268', radix: 16);

String claudeOAuthXxHash64Hex(List<int> bytes) {
  var offset = 0;
  late BigInt hash;

  if (bytes.length >= 32) {
    var v1 = (_seed + _prime1 + _prime2) & _mask;
    var v2 = (_seed + _prime2) & _mask;
    var v3 = _seed;
    var v4 = (_seed - _prime1) & _mask;

    while (offset + 32 <= bytes.length) {
      v1 = _round(v1, _read64(bytes, offset));
      v2 = _round(v2, _read64(bytes, offset + 8));
      v3 = _round(v3, _read64(bytes, offset + 16));
      v4 = _round(v4, _read64(bytes, offset + 24));
      offset += 32;
    }

    hash =
        (_rotateLeft(v1, 1) +
            _rotateLeft(v2, 7) +
            _rotateLeft(v3, 12) +
            _rotateLeft(v4, 18)) &
        _mask;
    hash = _merge(hash, v1);
    hash = _merge(hash, v2);
    hash = _merge(hash, v3);
    hash = _merge(hash, v4);
  } else {
    hash = (_seed + _prime5) & _mask;
  }

  hash = (hash + BigInt.from(bytes.length)) & _mask;

  while (offset + 8 <= bytes.length) {
    hash ^= _round(BigInt.zero, _read64(bytes, offset));
    hash = (_rotateLeft(hash, 27) * _prime1 + _prime4) & _mask;
    offset += 8;
  }

  if (offset + 4 <= bytes.length) {
    hash ^= (_read32(bytes, offset) * _prime1) & _mask;
    hash = (_rotateLeft(hash, 23) * _prime2 + _prime3) & _mask;
    offset += 4;
  }

  while (offset < bytes.length) {
    hash ^= (BigInt.from(bytes[offset]) * _prime5) & _mask;
    hash = (_rotateLeft(hash, 11) * _prime1) & _mask;
    offset++;
  }

  hash ^= hash >> 33;
  hash = (hash * _prime2) & _mask;
  hash ^= hash >> 29;
  hash = (hash * _prime3) & _mask;
  hash ^= hash >> 32;

  return hash.toRadixString(16).padLeft(16, '0');
}

BigInt _round(BigInt accumulator, BigInt input) {
  accumulator = (accumulator + input * _prime2) & _mask;
  return (_rotateLeft(accumulator, 31) * _prime1) & _mask;
}

BigInt _merge(BigInt hash, BigInt accumulator) =>
    ((hash ^ _round(BigInt.zero, accumulator)) * _prime1 + _prime4) & _mask;

BigInt _rotateLeft(BigInt value, int shift) =>
    ((value << shift) | (value >> (64 - shift))) & _mask;

BigInt _read64(List<int> bytes, int offset) {
  var value = BigInt.zero;
  for (var index = 7; index >= 0; index--) {
    value = (value << 8) | BigInt.from(bytes[offset + index]);
  }
  return value;
}

BigInt _read32(List<int> bytes, int offset) =>
    BigInt.from(bytes[offset]) |
    (BigInt.from(bytes[offset + 1]) << 8) |
    (BigInt.from(bytes[offset + 2]) << 16) |
    (BigInt.from(bytes[offset + 3]) << 24);
