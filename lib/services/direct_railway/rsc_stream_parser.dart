import 'dart:convert';

/// Low-level parser for Next.js React Server Components (`text/x-component`)
/// Flight streams formatted as `<hex_id>:<json_payload>` lines.
abstract final class RscStreamParser {
  static const int _defaultMaxHops = 64;
  static const Set<String> _ignoredKeys = {'iconNode', 'localeCookie'};

  /// Parses every line of [rawBody] whose payload starts with `[` or `{`
  /// into a map keyed by the hex chunk identifier.
  static Map<String, Object?> parseChunks(String rawBody) {
    final chunks = <String, Object?>{};
    final lines = rawBody.split('\n');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final colonIndex = line.indexOf(':');
      if (colonIndex <= 0) continue;

      final id = line.substring(0, colonIndex).trim();
      var rest = line.substring(colonIndex + 1).trim();
      if (rest.isEmpty) continue;

      // Some Next.js Flight lines prefix with a single type tag like 'I[...]' or 'J[...]'.
      if (!rest.startsWith('{') && !rest.startsWith('[') && rest.length > 1) {
        final afterPrefix = rest.substring(1);
        if (afterPrefix.startsWith('{') || afterPrefix.startsWith('[')) {
          rest = afterPrefix;
        }
      }

      if (!rest.startsWith('{') && !rest.startsWith('[')) continue;

      try {
        chunks[id] = jsonDecode(rest);
      } on FormatException {
        // Skip non-JSON flight frames (hints, errors, binary markers).
      }
    }

    return chunks;
  }

  /// Recursively resolves `$L<hex>` and `$<hex>` chunk references inside [node]
  /// using [chunks], guarding against cycles with [visited] and [maxHops].
  static Object? resolveRefs(
    Object? node,
    Map<String, Object?> chunks, {
    Set<String>? visited,
    int depth = 0,
    int maxHops = _defaultMaxHops,
  }) {
    if (depth >= maxHops || node == null) return node;
    final seen = visited ?? <String>{};

    if (node is String) {
      final refId = _extractRefId(node);
      if (refId != null && chunks.containsKey(refId)) {
        if (seen.contains(refId)) return null;
        final nextSeen = {...seen, refId};
        return resolveRefs(
          chunks[refId],
          chunks,
          visited: nextSeen,
          depth: depth + 1,
          maxHops: maxHops,
        );
      }
      return node;
    }

    if (node is List) {
      return [
        for (final item in node)
          resolveRefs(
            item,
            chunks,
            visited: seen,
            depth: depth + 1,
            maxHops: maxHops,
          ),
      ];
    }

    if (node is Map) {
      final resolved = <String, Object?>{};
      for (final entry in node.entries) {
        final key = entry.key.toString();
        if (_ignoredKeys.contains(key)) continue;
        resolved[key] = resolveRefs(
          entry.value,
          chunks,
          visited: seen,
          depth: depth + 1,
          maxHops: maxHops,
        );
      }
      return resolved;
    }

    return node;
  }

  static String? _extractRefId(String value) {
    if (value.startsWith(r'$L') && value.length > 2) {
      return value.substring(2);
    }
    if (value.startsWith(r'$') && value.length > 1) {
      final candidate = value.substring(1);
      if (RegExp(r'^[0-9a-fA-F]+$').hasMatch(candidate)) {
        return candidate;
      }
    }
    return null;
  }

  /// Depth-first search for the first map matching [predicate].
  static Map<String, Object?>? findFirstProps(
    Object? node,
    bool Function(Map<String, Object?> props) predicate,
  ) {
    if (node is Map) {
      final map = node.map((k, v) => MapEntry(k.toString(), v));
      if (predicate(map)) return map;
      for (final value in map.values) {
        final found = findFirstProps(value, predicate);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = findFirstProps(item, predicate);
        if (found != null) return found;
      }
    }
    return null;
  }

  /// Depth-first search collecting all maps matching [predicate].
  static List<Map<String, Object?>> findAllMaps(
    Object? node,
    bool Function(Map<String, Object?> map) predicate,
  ) {
    final results = <Map<String, Object?>>[];
    void walk(Object? current) {
      if (current is Map) {
        final map = current.map((k, v) => MapEntry(k.toString(), v));
        if (predicate(map)) {
          results.add(map);
          return;
        }
        for (final value in map.values) {
          walk(value);
        }
      } else if (current is List) {
        for (final item in current) {
          walk(item);
        }
      }
    }

    walk(node);
    return results;
  }

  /// Collects all visible leaf text strings in document order from a React node tree.
  static List<String> collectTexts(Object? node) {
    final texts = <String>[];
    void walk(Object? current) {
      if (current is String) {
        final trimmed = current.trim();
        if (trimmed.isNotEmpty && !trimmed.startsWith(r'$')) {
          texts.add(trimmed);
        }
      } else if (current is List) {
        if (current.length >= 4 && current[0] == r'$') {
          walk(current[3]);
        } else {
          for (final item in current) {
            walk(item);
          }
        }
      } else if (current is Map) {
        if (current.containsKey('children')) {
          walk(current['children']);
        }
      }
    }

    walk(node);
    return texts;
  }
}
