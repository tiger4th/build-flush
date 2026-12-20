/// 文字列中の数値トークンと非数値トークンを自然順比較（例: `23E247` < `23F79` < `23F100`）
int compareNatural(String a, String b) {
  final tokenRegex = RegExp(r'\d+|[^\d]+');
  final aTokens = tokenRegex.allMatches(a).map((m) => m.group(0)!).toList();
  final bTokens = tokenRegex.allMatches(b).map((m) => m.group(0)!).toList();

  final len = aTokens.length < bTokens.length ? aTokens.length : bTokens.length;
  for (int i = 0; i < len; i++) {
    final at = aTokens[i];
    final bt = bTokens[i];
    final aIsNum = at.codeUnitAt(0) >= 48 && at.codeUnitAt(0) <= 57;
    final bIsNum = bt.codeUnitAt(0) >= 48 && bt.codeUnitAt(0) <= 57;

    if (aIsNum && bIsNum) {
      final cmp = BigInt.parse(at).compareTo(BigInt.parse(bt));
      if (cmp != 0) return cmp;
      continue;
    }

    final lowerCmp = at.toLowerCase().compareTo(bt.toLowerCase());
    if (lowerCmp != 0) return lowerCmp;
    final exactCmp = at.compareTo(bt);
    if (exactCmp != 0) return exactCmp;
  }

  return aTokens.length.compareTo(bTokens.length);
}

/// バージョン文字列を比較する
///
/// - 数値バージョン部（`17.5` vs `17.5.1`）はゼロパディングで比較し、後ろのビルド番号に引きずられない
/// - プレリリース（`rc` / `pre` / `beta` / `alpha` / `dev` 等）は正式版より古い扱い
/// - 残余文字列（例: ` (21E247)` vs ` (21F79)`）は [compareNatural] で比較
int compareVersionStrings(String a, String b) {
  final aInfo = _parseVersionInfo(a);
  final bInfo = _parseVersionInfo(b);

  if (aInfo == null && bInfo == null) {
    return compareNatural(a, b);
  }
  if (aInfo == null) return -1;
  if (bInfo == null) return 1;

  final maxLen = aInfo.coreNumbers.length > bInfo.coreNumbers.length
      ? aInfo.coreNumbers.length
      : bInfo.coreNumbers.length;
  for (int i = 0; i < maxLen; i++) {
    final av = i < aInfo.coreNumbers.length ? aInfo.coreNumbers[i] : BigInt.zero;
    final bv = i < bInfo.coreNumbers.length ? bInfo.coreNumbers[i] : BigInt.zero;
    final cmp = av.compareTo(bv);
    if (cmp != 0) return cmp;
  }

  if (aInfo.preReleaseRank != bInfo.preReleaseRank) {
    return aInfo.preReleaseRank.compareTo(bInfo.preReleaseRank);
  }

  final maxPreLen =
      aInfo.preReleaseNumbers.length > bInfo.preReleaseNumbers.length
          ? aInfo.preReleaseNumbers.length
          : bInfo.preReleaseNumbers.length;
  for (int i = 0; i < maxPreLen; i++) {
    final av = i < aInfo.preReleaseNumbers.length
        ? aInfo.preReleaseNumbers[i]
        : BigInt.zero;
    final bv = i < bInfo.preReleaseNumbers.length
        ? bInfo.preReleaseNumbers[i]
        : BigInt.zero;
    final cmp = av.compareTo(bv);
    if (cmp != 0) return cmp;
  }

  final restCmp = compareNatural(aInfo.rest, bInfo.rest);
  if (restCmp != 0) return restCmp;

  return compareNatural(a, b);
}

final RegExp _versionCoreRegex = RegExp(r'(\d+(?:\.\d+)*)');
final RegExp _preReleaseTagFirstRegex = RegExp(
  r'^[-_.+](alpha|beta|rc|pre|preview|milestone|dev|snapshot)(?:[-_.]?(\d+(?:\.\d+)*))?',
  caseSensitive: false,
);
final RegExp _preReleaseNumberFirstRegex = RegExp(
  r'^[-](\d+(?:\.\d+)*)\.(pre|dev|beta|alpha|rc)(?=$|[^a-zA-Z])',
  caseSensitive: false,
);

int _preReleaseRankForTag(String tag) {
  switch (tag.toLowerCase()) {
    case 'rc':
      return 5;
    case 'pre':
    case 'preview':
      return 4;
    case 'beta':
      return 3;
    case 'milestone':
      return 2;
    case 'alpha':
      return 1;
    case 'dev':
    case 'snapshot':
      return 0;
    default:
      return 0;
  }
}

({
  List<BigInt> coreNumbers,
  int preReleaseRank,
  List<BigInt> preReleaseNumbers,
  String rest,
})? _parseVersionInfo(String input) {
  final coreMatch = _versionCoreRegex.firstMatch(input);
  if (coreMatch == null) return null;

  final coreNumbers = coreMatch
      .group(1)!
      .split('.')
      .map(BigInt.parse)
      .toList();
  final rest = input.substring(coreMatch.end);

  final tagFirst = _preReleaseTagFirstRegex.firstMatch(rest);
  if (tagFirst != null) {
    final tag = tagFirst.group(1)!;
    final numPart = tagFirst.group(2);
    final preNumbers = (numPart != null && numPart.isNotEmpty)
        ? numPart.split('.').map(BigInt.parse).toList()
        : const <BigInt>[];
    return (
      coreNumbers: coreNumbers,
      preReleaseRank: _preReleaseRankForTag(tag),
      preReleaseNumbers: preNumbers,
      rest: rest.substring(tagFirst.end),
    );
  }

  final numFirst = _preReleaseNumberFirstRegex.firstMatch(rest);
  if (numFirst != null) {
    final numPart = numFirst.group(1)!;
    final tag = numFirst.group(2)!;
    return (
      coreNumbers: coreNumbers,
      preReleaseRank: _preReleaseRankForTag(tag),
      preReleaseNumbers: numPart.split('.').map(BigInt.parse).toList(),
      rest: rest.substring(numFirst.end),
    );
  }

  return (
    coreNumbers: coreNumbers,
    preReleaseRank: 100, // プレリリースなし（正式版）
    preReleaseNumbers: const <BigInt>[],
    rest: rest,
  );
}
