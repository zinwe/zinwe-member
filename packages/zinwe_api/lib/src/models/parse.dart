import 'package:json_annotation/json_annotation.dart';

import '../client/api_error.dart';

/// Parses a JSON object with [fromJson], turning any shape problem into a
/// [ResponseFormatError] so callers only ever see [ApiError]s.
T parseObject<T>(Object? data, T Function(Map<String, Object?> json) fromJson) {
  if (data is! Map<String, Object?>) {
    throw ResponseFormatError('Expected a JSON object, got ${_kind(data)}');
  }
  try {
    return fromJson(data);
  } on CheckedFromJsonException catch (e) {
    throw ResponseFormatError(
      'Bad ${e.className ?? 'object'}.${e.key ?? '?'}: ${e.message}',
      cause: e,
    );
  } on TypeError catch (e) {
    throw ResponseFormatError('Unexpected JSON shape', cause: e);
  }
}

/// Parses a JSON list of objects with [fromJson].
List<T> parseList<T>(
  Object? data,
  T Function(Map<String, Object?> json) fromJson,
) {
  if (data is! List<Object?>) {
    throw ResponseFormatError('Expected a JSON list, got ${_kind(data)}');
  }
  return [for (final item in data) parseObject(item, fromJson)];
}

String _kind(Object? data) => switch (data) {
  null => 'nothing',
  String() => 'text',
  num() => 'a number',
  bool() => 'a boolean',
  List<Object?>() => 'a list',
  Map<Object?, Object?>() => 'an object',
  _ => 'an unknown value',
};

/// Reads an int field, e.g. `{"marked": 3}`.
int readInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw ResponseFormatError('No $key number');
}

/// Reads `{"id": n}` from a 201 answer.
int readId(Map<String, Object?> json) => readInt(json, 'id');

/// The answer's JSON object as the server sent it, for callers that keep the
/// JSON itself (the offline store, specs/v20.md §6.2).
Map<String, Object?> parseJsonObject(Object? data) => parseObject(data, _same);

/// A JSON list of objects as the server sent it.
List<Map<String, Object?>> parseJsonList(Object? data) =>
    parseList(data, _same);

Map<String, Object?> _same(Map<String, Object?> json) => json;
