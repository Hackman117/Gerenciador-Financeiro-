import 'package:finamind/data/receipt_text_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extrai comércio, data brasileira e total pago em centavos', () {
    final result = ReceiptTextParser.parse('''
SUPERMERCADO CENTRAL
CNPJ 12.345.678/0001-90
Data: 19/12/2026 13:45
Subtotal R\$ 18,90
Desconto R\$ 2,00
TOTAL A PAGAR R\$ 16,90
Troco R\$ 3,10
''');

    expect(result.merchant, 'SUPERMERCADO CENTRAL');
    expect(result.date, DateTime(2026, 12, 19));
    expect(result.amountCents, 1690);
    expect(result.rawText, contains('Subtotal'));
  });

  test(
    'prefere total final em vez de subtotal e reconhece milhar brasileiro',
    () {
      final result = ReceiptTextParser.parse('''
LOJA DE MATERIAIS
SUBTOTAL R\$ 1.199,90
TOTAL GERAL: R\$ 1.234,56
''');

      expect(result.amountCents, 123456);
    },
  );

  test('aceita formatos comuns de dinheiro sem perder os centavos', () {
    expect(ReceiptTextParser.parse('TOTAL: 25,90').amountCents, 2590);
    expect(ReceiptTextParser.parse('TOTAL: R\$ 25.90').amountCents, 2590);
    expect(ReceiptTextParser.parse('TOTAL: 25').amountCents, 2500);
  });

  test('não sugere total quando o texto não tem rótulo final confiável', () {
    final result = ReceiptTextParser.parse('''
PADARIA DO BAIRRO
PÃO R\$ 8,00
CAFÉ R\$ 5,00
''');

    expect(result.merchant, 'PADARIA DO BAIRRO');
    expect(result.amountCents, isNull);
  });

  test('ignora data inválida em vez de ajustar silenciosamente', () {
    final result = ReceiptTextParser.parse('''
FARMÁCIA
Data: 31/02/2026
TOTAL R\$ 20,00
''');

    expect(result.date, isNull);
    expect(result.amountCents, 2000);
  });
}
