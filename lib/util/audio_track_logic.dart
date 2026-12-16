import 'language_codes.dart';
import 'language_matching.dart';

const _originalLanguagePref = 'originallanguage';

bool isCommentaryAudioStream(Map<String, dynamic> stream) {
  if (stream['IsCommentary'] == true) return true;
  final titleParts = [
    stream['DisplayTitle'] as String?,
    stream['Title'] as String?,
    stream['Name'] as String?,
  ].whereType<String>().map((s) => s.toLowerCase()).join(' ');
  return RegExp(
    r'\b(commentary|director\s*commentary|commentaries|directors\s*commentary|komentarz\w*|commentaire\w*|comentario\w*|commento|commenti|kommentar\w*)\b',
  ).hasMatch(titleParts);
}

bool isAudioDescriptionAudioStream(Map<String, dynamic> stream) {
  if (stream['IsAudioDescription'] == true) return true;
  final titleParts = [
    stream['DisplayTitle'] as String?,
    stream['Title'] as String?,
    stream['Name'] as String?,
  ].whereType<String>().map((s) => s.toLowerCase()).join(' ');
  return RegExp(
    r'\b(audio\s+description|descriptive\s+audio|visual\s+description|descriptive|description|ad)\b',
  ).hasMatch(titleParts);
}

bool matchLang(String? streamLanguage, String target) {
  final targetClean = target.trim();
  final targetLower = targetClean.toLowerCase();
  if (targetClean.isEmpty ||
      targetLower == 'auto' ||
      targetLower == _originalLanguagePref) {
    return false;
  }
  final targetNormalized = normalizeLanguage(targetClean);
  final targetIso3 = toIso3Language(targetNormalized);
  return languageMatchesPreferred(streamLanguage, targetNormalized, targetIso3);
}

/// The ISO 639-2 code (terminology spelling, so `spa`, `fra`, `deu`, `zho`) for
/// a language as a library describes it: ISO 639-1 (`es`), ISO 639-2 in either
/// spelling (`fre`/`fra`), a region tag (`pt-BR`), or an English name
/// (`Spanish`, `Spanish; Castilian`). Null for empty, undetermined or
/// unknown values.
String? languageToIso3(String? language) {
  final raw = language?.trim().toLowerCase() ?? '';
  if (raw.isEmpty) return null;
  const undetermined = {'und', 'zxx', 'mul', 'mis', 'xx', 'unknown'};
  if (undetermined.contains(raw)) return null;
  // TMDB tags Cantonese as "cn".
  if (raw == 'cn') return 'zho';

  final code = normalizeLanguage(raw);
  if (code.length == 2 || code.length == 3) {
    final iso3 = toIso3Language(code);
    if (iso3.length == 3 &&
        (kIso6392Languages.containsKey(iso3) ||
            kIso6391To6392.containsValue(iso3)) &&
        !undetermined.contains(iso3)) {
      return iso3;
    }
  }

  // An English name, possibly with variants ("Spanish; Castilian") or a
  // qualifier ("Chinese (Simplified)").
  final names = raw
      .replaceAll(RegExp(r'\(.*?\)'), '')
      .split(RegExp(r'[;,/]'))
      .map((n) => n.trim())
      .where((n) => n.isNotEmpty);
  for (final name in names) {
    for (final entry in kIso6392Languages.entries) {
      final known = entry.value.toLowerCase();
      if (known == name ||
          known.split(RegExp(r'[;,]')).map((n) => n.trim()).contains(name)) {
        return toIso3Language(entry.key);
      }
    }
  }
  return null;
}

bool _streamIsLanguage(Map<String, dynamic> stream, String iso3) {
  final streamIso3 = languageToIso3(stream['Language'] as String?);
  return streamIso3 != null && streamIso3 == iso3;
}

bool _isAutoLanguage(String language) {
  final t = language.trim().toLowerCase();
  return t.isEmpty || t == 'auto';
}

/// The audio track playback starts on.
///
/// Order of authority:
/// 1. A track the viewer picked for this item ([explicitAudioIndex]).
/// 2. The viewer's language settings: [preferredAudioLanguage], then
///    [fallbackAudioLanguage]. A language chosen here (a code, or
///    "originallanguage") beats the file's default flag and the server's
///    default track. "Original language" uses the item's [originalLanguage]
///    (a code or a name, matched against the track language whatever the code
///    spelling) or a track flagged `IsOriginal`, and ranks above channel count.
/// 3. [preferDefaultAudioTrack] only applies while no language is chosen
///    ("auto"): then the file's default-flagged track wins. It does not
///    override an explicit language.
/// 4. English, then the file's default track (the server's choice, which a
///    library normaliser can set to the original), then channel count and
///    index.
/// Commentary tracks (and audio description unless [preferAudioDescription])
/// are skipped when another track exists.
int? computeEffectiveAudioIndex({
  required List<Map<String, dynamic>> audioStreams,
  required String preferredAudioLanguage,
  required String fallbackAudioLanguage,
  required bool preferDefaultAudioTrack,
  required bool preferAudioDescription,
  String? originalLanguage,
  int? explicitAudioIndex,
  int? lastExplicitAudioIndex,
  String? lastExplicitAudioTitle,
}) {
  final streams = audioStreams.where((s) => s['Type'] == 'Audio').toList();
  if (streams.isEmpty) return null;

  // 1. Explicit selection check
  if (explicitAudioIndex != null) {
    final hasExplicit = streams.any((s) => s['Index'] == explicitAudioIndex);
    if (hasExplicit) return explicitAudioIndex;
  }

  // 2. Filter commentary tracks
  final nonCommentary = streams.where((s) => !isCommentaryAudioStream(s)).toList();
  var candidates = nonCommentary.isNotEmpty ? nonCommentary : streams;

  // 3. Filter audio description tracks if not preferred
  if (!preferAudioDescription) {
    final nonAd = candidates.where((s) => !isAudioDescriptionAudioStream(s)).toList();
    if (nonAd.isNotEmpty) {
      candidates = nonAd;
    }
  }

  // 4. Prefer the file's default track, but only while the viewer has not
  // chosen an audio language: a language picked in the settings wins.
  if (preferDefaultAudioTrack && _isAutoLanguage(preferredAudioLanguage)) {
    final defaultTracks = candidates.where((s) => s['IsDefault'] == true).toList();
    if (defaultTracks.isNotEmpty) {
      return _rankAudioCandidates(defaultTracks, preferDefaultAudioTrack, preferAudioDescription)['Index'] as int?;
    }
  }

  final normTitle = lastExplicitAudioTitle?.trim().toLowerCase();

  int? preferRemembered(List<Map<String, dynamic>> matches) {
    // Prefer exact same track index.
    if (lastExplicitAudioIndex != null) {
      final m = matches.firstWhere(
        (s) => s['Index'] == lastExplicitAudioIndex,
        orElse: () => const <String, dynamic>{},
      );
      if (m.isNotEmpty) return m['Index'] as int?;
    }
    // Prefer same track name (handles position shifts).
    if (normTitle != null && normTitle.isNotEmpty) {
      final m = matches.firstWhere(
        (s) => _trackTitle(s)?.trim().toLowerCase() == normTitle,
        orElse: () => const <String, dynamic>{},
      );
      if (m.isNotEmpty) return m['Index'] as int?;
    }
    return _rankAudioCandidates(matches, preferDefaultAudioTrack, preferAudioDescription)['Index'] as int?;
  }

  final originalIso3 = languageToIso3(originalLanguage);

  // 5-6. Match preferred language, then fallback language
  for (final language in [preferredAudioLanguage, fallbackAudioLanguage]) {
    if (language.trim().toLowerCase() == _originalLanguagePref) {
      final originalFlagged = candidates.where((s) => s['IsOriginal'] == true).toList();
      if (originalFlagged.isNotEmpty) return preferRemembered(originalFlagged);
      if (originalIso3 != null) {
        final originalMatches =
            candidates.where((s) => _streamIsLanguage(s, originalIso3)).toList();
        if (originalMatches.isNotEmpty) return preferRemembered(originalMatches);
      }
      continue;
    }
    final matches = candidates.where((s) => matchLang(s['Language'], language)).toList();
    if (matches.isNotEmpty) return preferRemembered(matches);
  }

  // 7. Match English fallback
  final englishMatches = candidates.where((s) => matchLang(s['Language'], 'eng')).toList();
  if (englishMatches.isNotEmpty) return preferRemembered(englishMatches);

  // 8. Nothing matched: the file's default track (what the server, or a
  // library normaliser, chose), then the usual ranking.
  return _rankAudioCandidates(candidates, true, preferAudioDescription)['Index'] as int?;
}

String? _trackTitle(Map<String, dynamic> stream) {
  final t = stream['Title']?.toString();
  if (t != null && t.isNotEmpty) return t;
  return stream['DisplayTitle']?.toString();
}

Map<String, dynamic> _rankAudioCandidates(
  List<Map<String, dynamic>> candidates,
  bool preferDefaultAudioTrack,
  bool preferAudioDescription,
) {
  if (candidates.length <= 1) return candidates.first;
  final list = List<Map<String, dynamic>>.from(candidates);
  list.sort((a, b) {
    if (preferAudioDescription) {
      final aAd = isAudioDescriptionAudioStream(a);
      final bAd = isAudioDescriptionAudioStream(b);
      if (aAd != bAd) {
        return aAd ? -1 : 1;
      }
    }
    if (preferDefaultAudioTrack) {
      final aDefault = a['IsDefault'] == true;
      final bDefault = b['IsDefault'] == true;
      if (aDefault != bDefault) {
        return aDefault ? -1 : 1;
      }
    }
    // Prefer higher channel count (surround sound)
    final aChannels = a['Channels'] as int? ?? 0;
    final bChannels = b['Channels'] as int? ?? 0;
    if (aChannels != bChannels) {
      return bChannels.compareTo(aChannels);
    }
    // If not preferDefaultAudioTrack, check IsDefault here as a tie-breaker
    if (!preferDefaultAudioTrack) {
      final aDefault = a['IsDefault'] == true;
      final bDefault = b['IsDefault'] == true;
      if (aDefault != bDefault) {
        return aDefault ? -1 : 1;
      }
    }
    // Tie-breaker: original index
    final aIdx = a['Index'] as int? ?? 0;
    final bIdx = b['Index'] as int? ?? 0;
    return aIdx.compareTo(bIdx);
  });
  return list.first;
}
