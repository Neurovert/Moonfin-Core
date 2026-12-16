import 'package:flutter_test/flutter_test.dart';
import 'package:moonfin/util/audio_track_logic.dart';

void main() {
  group('isCommentaryAudioStream', () {
    test('returns true when IsCommentary is true', () {
      expect(
        isCommentaryAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'IsCommentary': true,
        }),
        isTrue,
      );
    });

    test('returns true when DisplayTitle/Title/Name contains commentary keyword', () {
      expect(
        isCommentaryAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Title': 'Director\'s Commentary',
        }),
        isTrue,
      );
      expect(
        isCommentaryAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'DisplayTitle': 'Commentary by Director',
        }),
        isTrue,
      );
      expect(
        isCommentaryAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Name': 'commentary',
        }),
        isTrue,
      );
    });

    test('returns false for normal stream', () {
      expect(
        isCommentaryAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Title': 'Feature Audio',
        }),
        isFalse,
      );
    });
  });

  group('computeEffectiveAudioIndex', () {
    final List<Map<String, dynamic>> testStreams = [
      {
        'Type': 'Audio',
        'Index': 0,
        'Language': 'fre',
        'IsDefault': true,
        'Channels': 2,
      },
      {
        'Type': 'Audio',
        'Index': 1,
        'Language': 'eng',
        'IsDefault': false,
        'Channels': 6,
      },
      {
        'Type': 'Audio',
        'Index': 2,
        'Language': 'spa',
        'IsDefault': false,
        'Channels': 2,
      },
      {
        'Type': 'Audio',
        'Index': 3,
        'Language': 'eng',
        'IsDefault': false,
        'Title': 'Director Commentary',
        'Channels': 2,
      },
    ];

    test('returns explicit index if valid and exists', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        explicitAudioIndex: 2,
      );
      expect(index, 2);
    });

    test('returns null when streams are empty', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: [],
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, isNull);
    });

    test('filters out commentary tracks if non-commentary exists', () {
      // spanish preferred, but spain commentary has 'spa'.
      final streamsWithCommentary = [
        {
          'Type': 'Audio',
          'Index': 0,
          'Language': 'spa',
          'Title': 'Spanish Commentary',
          'Channels': 2,
        },
        {
          'Type': 'Audio',
          'Index': 1,
          'Language': 'spa',
          'Title': 'Spanish Feature Audio',
          'Channels': 2,
        },
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: streamsWithCommentary,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'eng',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 1);
    });

    test('returns commentary if only commentary tracks exist', () {
      final commentaryOnly = [
        {
          'Type': 'Audio',
          'Index': 0,
          'Language': 'spa',
          'Title': 'Commentary 1',
          'Channels': 2,
        },
        {
          'Type': 'Audio',
          'Index': 1,
          'Language': 'spa',
          'Title': 'Commentary 2',
          'Channels': 2,
        },
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: commentaryOnly,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'eng',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 0);
    });

    test('matches preferred language first', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 2); // spa is Index 2
    });

    test('matches fallback language if preferred not found', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'jpn',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 0); // fre is Index 0
    });

    test('falls back to English if preferred and fallback not found', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'jpn',
        fallbackAudioLanguage: 'ger',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 1); // eng is Index 1
    });

    test('falls back to default/first track if nothing matched', () {
      final unmatchedStreams = [
        {
          'Type': 'Audio',
          'Index': 0,
          'Language': 'jpn',
          'IsDefault': false,
          'Channels': 2,
        },
        {
          'Type': 'Audio',
          'Index': 1,
          'Language': 'ger',
          'IsDefault': true,
          'Channels': 2,
        },
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: unmatchedStreams,
        preferredAudioLanguage: 'fre',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 1); // default track Index 1
    });

    test('preferDefaultAudioTrack = true uses the default track while no language is chosen', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'auto',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: true,
        preferAudioDescription: false,
      );
      expect(index, 0); // fre has IsDefault == true, SPA does not.
    });

    test('an explicit language beats preferDefaultAudioTrack', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: true,
        preferAudioDescription: false,
      );
      expect(index, 2); // Spanish chosen, French is only the file default.
    });

    test('preferDefaultAudioTrack = false prioritizes language match over default track', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: testStreams,
        preferredAudioLanguage: 'spa',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 2); // Spanish (Index 2) preferred over French default (Index 0)
    });

    test('breaks ties using higher channel count (surround sound)', () {
      final sameLangStreams = [
        {
          'Type': 'Audio',
          'Index': 0,
          'Language': 'eng',
          'Channels': 2,
        },
        {
          'Type': 'Audio',
          'Index': 1,
          'Language': 'eng',
          'Channels': 6,
        },
        {
          'Type': 'Audio',
          'Index': 2,
          'Language': 'eng',
          'Channels': 2,
        },
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: sameLangStreams,
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 1); // 6 channels is Index 1
    });

    test('breaks ties of channel count using original index order', () {
      final sameLangSameChannel = [
        {
          'Type': 'Audio',
          'Index': 2,
          'Language': 'eng',
          'Channels': 6,
        },
        {
          'Type': 'Audio',
          'Index': 0,
          'Language': 'eng',
          'Channels': 6,
        },
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: sameLangSameChannel,
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 0); // original index order (0 before 2)
    });

    final List<Map<String, dynamic>> rememberedStreams = [
      {'Type': 'Audio', 'Index': 0, 'Language': 'jpn', 'Title': 'Stereo', 'Channels': 2},
      {'Type': 'Audio', 'Index': 1, 'Language': 'jpn', 'Title': 'Surround', 'Channels': 6},
      {'Type': 'Audio', 'Index': 2, 'Language': 'spa', 'Channels': 2},
    ];

    test('remembered index wins over ranking', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: rememberedStreams,
        preferredAudioLanguage: 'jpn',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        lastExplicitAudioIndex: 0,
      );
      expect(index, 0);
    });

    test('remembered index outside the matched language is ignored', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: rememberedStreams,
        preferredAudioLanguage: 'jpn',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        lastExplicitAudioIndex: 2,
      );
      expect(index, 1); // surround jpn, not the spa track
    });

    test('remembered title matches trimmed and case-insensitive when the index moved', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: rememberedStreams,
        preferredAudioLanguage: 'jpn',
        fallbackAudioLanguage: 'spa',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        lastExplicitAudioIndex: 5,
        lastExplicitAudioTitle: ' STEREO ',
      );
      expect(index, 0);
    });
  });

  group('isAudioDescriptionAudioStream', () {
    test('returns true when IsAudioDescription is true', () {
      expect(
        isAudioDescriptionAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'IsAudioDescription': true,
        }),
        isTrue,
      );
    });

    test('returns true when DisplayTitle/Title/Name contains AD keywords', () {
      expect(
        isAudioDescriptionAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Title': 'Descriptive Audio',
        }),
        isTrue,
      );
      expect(
        isAudioDescriptionAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'DisplayTitle': 'Audio Description',
        }),
        isTrue,
      );
      expect(
        isAudioDescriptionAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Name': 'English AD',
        }),
        isTrue,
      );
    });

    test('returns false for normal stream', () {
      expect(
        isAudioDescriptionAudioStream({
          'Type': 'Audio',
          'Index': 1,
          'Title': 'Feature Audio',
        }),
        isFalse,
      );
    });
  });

  group('computeEffectiveAudioIndex with preferAudioDescription', () {
    final adStreams = [
      {
        'Type': 'Audio',
        'Index': 0,
        'Language': 'eng',
        'Title': 'English Normal',
        'Channels': 2,
      },
      {
        'Type': 'Audio',
        'Index': 1,
        'Language': 'eng',
        'Title': 'English Descriptive Audio',
        'Channels': 2,
      },
    ];

    test('preferAudioDescription = false filters out AD tracks if normal exists', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: adStreams,
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 0);
    });

    test('preferAudioDescription = false does not filter out AD tracks if only AD exists', () {
      final onlyAd = [
        {
          'Type': 'Audio',
          'Index': 1,
          'Language': 'eng',
          'Title': 'English Descriptive Audio',
          'Channels': 2,
        }
      ];
      final index = computeEffectiveAudioIndex(
        audioStreams: onlyAd,
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 1);
    });

    test('preferAudioDescription = true ranks AD tracks higher', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: adStreams,
        preferredAudioLanguage: 'eng',
        fallbackAudioLanguage: 'fre',
        preferDefaultAudioTrack: false,
        preferAudioDescription: true,
      );
      expect(index, 1);
    });
  });

  group('computeEffectiveAudioIndex with originallanguage', () {
    final frenchFilmStreams = [
      {
        'Type': 'Audio',
        'Index': 2,
        'Language': 'pol',
        'Title': 'Polish AC3 5.1',
        'Channels': 6,
        'IsDefault': true,
      },
      {
        'Type': 'Audio',
        'Index': 3,
        'Language': 'fre',
        'Title': 'French DTS-HD MA 5.1',
        'Channels': 6,
        'IsOriginal': true,
      },
      {
        'Type': 'Audio',
        'Index': 4,
        'Language': 'fre',
        'Title': 'French AC3 5.1',
        'Channels': 6,
        'IsOriginal': true,
      },
      {
        'Type': 'Audio',
        'Index': 5,
        'Language': 'eng',
        'Title': 'Komentarz reżysera',
        'Channels': 2,
      },
    ];

    test('prefers IsOriginal track over IsDefault and English fallback', () {
      final index = computeEffectiveAudioIndex(
        audioStreams: frenchFilmStreams,
        preferredAudioLanguage: 'originallanguage',
        fallbackAudioLanguage: '',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        originalLanguage: 'fr',
      );
      expect(index, 3);
    });

    test('matches item originalLanguage when no stream is flagged IsOriginal', () {
      final unflagged = frenchFilmStreams
          .map((s) => Map<String, dynamic>.from(s)..remove('IsOriginal'))
          .toList();
      final index = computeEffectiveAudioIndex(
        audioStreams: unflagged,
        preferredAudioLanguage: 'OriginalLanguage',
        fallbackAudioLanguage: '',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
        originalLanguage: 'fr',
      );
      expect(index, 3);
    });

    test('falls back to fallbackAudioLanguage when no original metadata exists', () {
      final unflagged = frenchFilmStreams
          .map((s) => Map<String, dynamic>.from(s)..remove('IsOriginal'))
          .toList();
      final index = computeEffectiveAudioIndex(
        audioStreams: unflagged,
        preferredAudioLanguage: 'originallanguage',
        fallbackAudioLanguage: 'pol',
        preferDefaultAudioTrack: false,
        preferAudioDescription: false,
      );
      expect(index, 2);
    });
  });

  group('original language and server default', () {
    Map<String, dynamic> a(int i, String lang,
            {bool def = false, int ch = 2, String? title}) =>
        {
          'Type': 'Audio',
          'Index': i,
          'Language': lang,
          'IsDefault': def,
          'Channels': ch,
          'Title': ?title,
        };

    int? pick(
      List<Map<String, dynamic>> streams, {
      String preferred = 'originallanguage',
      String fallback = '',
      bool preferDefault = false,
      String? original,
    }) => computeEffectiveAudioIndex(
      audioStreams: streams,
      preferredAudioLanguage: preferred,
      fallbackAudioLanguage: fallback,
      preferDefaultAudioTrack: preferDefault,
      preferAudioDescription: false,
      originalLanguage: original,
    );

    // Official Competition: Italian dub flagged default, Spanish original.
    final competition = [a(1, 'ita', def: true, ch: 6), a(2, 'spa', ch: 2)];

    test('original es matches a spa track even though the dub is default and has more channels', () {
      expect(pick(competition, original: 'es'), 2);
    });

    test('original given as a name or three-letter code matches', () {
      expect(pick(competition, original: 'Spanish'), 2);
      expect(pick(competition, original: 'spa'), 2);
      expect(pick(competition, original: 'es-ES'), 2);
    });

    test('B and T variants match (fre/fra, ger/deu, chi/zho)', () {
      expect(pick([a(0, 'eng', def: true, ch: 6), a(1, 'fre')], original: 'fr'), 1);
      expect(pick([a(0, 'eng', def: true, ch: 6), a(1, 'fra')], original: 'fre'), 1);
      expect(pick([a(0, 'eng', def: true, ch: 6), a(1, 'ger')], original: 'de'), 1);
      expect(pick([a(0, 'eng', def: true, ch: 6), a(1, 'chi')], original: 'zh'), 1);
      expect(pick([a(0, 'eng', def: true, ch: 6), a(1, 'zho')], original: 'chi'), 1);
    });

    test('original language ranks before channel count, channels only break ties inside it', () {
      final streams = [a(0, 'eng', ch: 8), a(1, 'jpn', ch: 2), a(2, 'jpn', ch: 6)];
      expect(pick(streams, original: 'ja'), 2);
    });

    test('IsOriginal flag is honoured', () {
      final streams = [
        a(0, 'ita', def: true, ch: 6),
        {...a(1, 'und'), 'IsOriginal': true},
      ];
      expect(pick(streams), 1);
    });

    test('original language wins over preferDefaultAudioTrack', () {
      expect(pick(competition, original: 'es', preferDefault: true), 2);
    });

    test('explicit pol wins over the file default and the original', () {
      final streams = [
        a(1, 'ita', def: true, ch: 6),
        a(2, 'spa'),
        a(3, 'pol'),
      ];
      expect(
        pick(streams, preferred: 'pol', preferDefault: true, original: 'es'),
        3,
      );
      expect(
        pick(streams, preferred: 'pol', preferDefault: false, original: 'es'),
        3,
      );
    });

    test('commentary is skipped when detectable', () {
      final streams = [
        a(0, 'spa', ch: 6, title: 'Comentario del director'),
        a(1, 'spa', ch: 2),
        a(2, 'ita', def: true),
      ];
      expect(pick(streams, original: 'es'), 1);
      final pl = [
        a(0, 'pol', ch: 6, title: 'Komentarz reżysera'),
        a(1, 'pol', ch: 2),
      ];
      expect(pick(pl, preferred: 'pol'), 1);
    });

    test('untagged original falls back to the file default, which a normaliser sets to the original', () {
      final streams = [a(1, 'spa', def: true, ch: 2), a(2, 'ita', ch: 6)];
      expect(pick(streams, original: null), 1);
      expect(pick(streams, preferred: 'auto'), 1);
    });

    test('languageToIso3 normalises codes and names', () {
      expect(languageToIso3('es'), 'spa');
      expect(languageToIso3('FRE'), 'fra');
      expect(languageToIso3('Spanish; Castilian'), 'spa');
      expect(languageToIso3('pt-BR'), 'por');
      expect(languageToIso3('cn'), 'zho');
      expect(languageToIso3('und'), isNull);
      expect(languageToIso3(''), isNull);
      expect(languageToIso3(null), isNull);
    });
  });
}
