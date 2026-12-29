import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:investment_tracker/data/sample_ledger.dart';
import 'package:investment_tracker/models/ledger.dart';
import 'package:investment_tracker/pricing/option_math.dart';
import 'package:investment_tracker/pricing/pricer.dart';
import 'package:investment_tracker/storage/ledger_store.dart';
import 'package:investment_tracker/storage/pricer_store.dart';

void main() {
  test('ledger persists to a local JSON file', () async {
    final dir = await Directory.systemTemp.createTemp('investment-tracker-');
    addTearDown(() => dir.delete(recursive: true));
    final store = FileLedgerStore(File('${dir.path}/ledger.json'));

    expect((await store.load()).events, isEmpty);

    await store.save(sampleLedger());
    final loaded = await store.load();
    expect(loaded.events, hasLength(sampleLedger().events.length));
    expect(loaded.accounts.map((account) => account.name), ['Margin', 'TFSA', 'RSP']);
    expect(loaded.events.first.amount, 6500);
    expect(loaded.events.any((event) => event.ticker == 'MRDG'), isTrue);
    expect(
      loaded.events.where((event) => event.ticker == 'MRDG').map((event) => event.accountId).toSet(),
      {marginAccountId, tfsaAccountId},
    );
  });

  test('pricer inputs persist separately from the ledger', () async {
    final dir = await Directory.systemTemp.createTemp('investment-pricer-');
    addTearDown(() => dir.delete(recursive: true));
    final store = FilePricerStore(File('${dir.path}/pricer.json'));

    expect((await store.load()).spot, isEmpty);

    await store.save(
      const PricerForm(
        right: OptionRight.put,
        side: TradeSide.sell,
        spot: '5.20',
        strike: '5',
        dte: '30',
        bid: '0.20',
        ask: '0.24',
        impliedVol: '65',
        yourVol: '55',
      ),
    );
    final loaded = await store.load();
    expect(loaded.spot, '5.20');
    expect(loaded.yourVol, '55');
    expect(loaded.right, OptionRight.put);
    expect(File('${dir.path}/ledger.json').existsSync(), isFalse);

    await Future.wait([
      store.save(loaded.copyWith(spot: '2.78')),
      store.save(loaded.copyWith(spot: '2.79')),
    ]);
    expect((await store.load()).spot, anyOf('2.78', '2.79'));
    expect(File('${dir.path}/pricer.json.tmp').existsSync(), isFalse);
  });
}
