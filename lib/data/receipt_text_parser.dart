/// Resultado preliminar do texto de um recibo. Campos incertos ficam nulos;
/// quem usa o parser deve mostrar os valores para revisão antes de gravar.
class ReceiptTextDraft {
  final String rawText;
  final String? merchant;
  final DateTime? date;
  final int? amountCents;

  const ReceiptTextDraft({
    required this.rawText,
    this.merchant,
    this.date,
    this.amountCents,
  });
}

/// Heurísticas simples e determinísticas para recibos em texto pt-BR.
/// Não escolhe o maior número do documento: só sugere valor em linha com
/// rótulo final conhecido, evitando confundir subtotal, imposto ou troco.
class ReceiptTextParser {
  ReceiptTextParser._();

  static final _datePattern = RegExp(
    r'\b(?:(\d{1,2})[./-](\d{1,2})[./-](\d{4})|(\d{4})-(\d{2})-(\d{2}))\b',
  );
  static final _moneyPattern = RegExp(
    r'(?<![\w/])(?:R\$\s*)?-?(?:\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[,.]\d{1,2})?)(?!\d)',
    caseSensitive: false,
  );
  static final _merchantExclusions = RegExp(
    r'^(?:cnpj|cpf|inscri|data\b|hora\b|tel(?:efone)?\b|cupom\b|consumidor\b|endereço\b|endereco\b|nfc-e\b|coo\b)',
    caseSensitive: false,
  );

  static ReceiptTextDraft parse(String input) {
    final rawText = input.trim();
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return ReceiptTextDraft(
      rawText: rawText,
      merchant: _merchant(lines),
      date: _date(lines),
      amountCents: _amount(lines),
    );
  }

  static String? _merchant(List<String> lines) {
    for (final line in lines) {
      if (_merchantExclusions.hasMatch(line) ||
          _datePattern.hasMatch(line) ||
          !_hasLetter.hasMatch(line) ||
          _isTotalLine(line)) {
        continue;
      }
      return line.length <= 80 ? line : line.substring(0, 80).trimRight();
    }
    return null;
  }

  static final _hasLetter = RegExp(r'[A-Za-zÀ-ÿ]');

  static DateTime? _date(List<String> lines) {
    for (final line in lines) {
      final match = _datePattern.firstMatch(line);
      if (match == null) continue;
      final year = int.parse(match.group(3) ?? match.group(4)!);
      final month = int.parse(match.group(2) ?? match.group(5)!);
      final day = int.parse(match.group(1) ?? match.group(6)!);
      final date = DateTime(year, month, day);
      if (date.year == year && date.month == month && date.day == day) {
        return date;
      }
    }
    return null;
  }

  static int? _amount(List<String> lines) {
    final candidates = <({int rank, int cents, int index})>[];
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final rank = _totalRank(line);
      if (rank == null) continue;
      final matches = _moneyPattern.allMatches(line).toList();
      if (matches.isEmpty) continue;
      final cents = _parseCents(matches.last.group(0)!);
      if (cents != null && cents > 0) {
        candidates.add((rank: rank, cents: cents, index: index));
      }
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      return byRank != 0 ? byRank : a.index.compareTo(b.index);
    });
    return candidates.first.cents;
  }

  static int? _totalRank(String line) {
    final normalized = line.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (RegExp(
      r'^\s*(?:total\s+(?:a\s+pagar|pago|geral|final)|valor\s+total)\b',
    ).hasMatch(normalized)) {
      return 0;
    }
    if (RegExp(r'^\s*(?:total|a\s+pagar|valor\s+a\s+pagar)\b')
        .hasMatch(normalized)) {
      return 1;
    }
    return null;
  }

  static bool _isTotalLine(String line) => _totalRank(line) != null;

  static int? _parseCents(String raw) {
    var value = raw.replaceAll(RegExp(r'R\$|\s', caseSensitive: false), '');
    final negative = value.startsWith('-');
    value = value.replaceAll(RegExp(r'[^\d.,]'), '');
    if (value.isEmpty) return null;

    String whole;
    String fraction;
    final comma = value.lastIndexOf(',');
    final dot = value.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      final decimalIndex = comma > dot ? comma : dot;
      whole = value.substring(0, decimalIndex).replaceAll(RegExp(r'[.,]'), '');
      fraction = value.substring(decimalIndex + 1);
    } else if (comma >= 0 || dot >= 0) {
      final separator = comma >= 0 ? comma : dot;
      final decimals = value.length - separator - 1;
      if (decimals == 1 || decimals == 2) {
        whole = value.substring(0, separator).replaceAll(RegExp(r'[.,]'), '');
        fraction = value.substring(separator + 1);
      } else {
        whole = value.replaceAll(RegExp(r'[.,]'), '');
        fraction = '';
      }
    } else {
      whole = value;
      fraction = '';
    }
    if (whole.isEmpty || !RegExp(r'^\d+$').hasMatch(whole)) return null;
    if (fraction.length > 2 ||
        (fraction.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fraction))) {
      return null;
    }
    final paddedFraction = fraction.isEmpty ? '0' : fraction.padRight(2, '0');
    final cents = int.parse(whole) * 100 + int.parse(paddedFraction);
    return negative ? -cents : cents;
  }
}
