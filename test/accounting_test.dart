import 'package:flutter_test/flutter_test.dart';
import 'package:investment_tracker/accounting/engine.dart';
import 'package:investment_tracker/data/sample_ledger.dart';
import 'package:investment_tracker/models/ledger.dart';

void main() {
  var seq = 0;
  DateTime created() => DateTime.utc(2026, 1, 1).add(Duration(seconds: seq++));

  LedgerEvent event({
    required String id,
    required LedgerEventType type,
    required DateTime date,
    String? ticker,
    String? name,
    Currency currency = Currency.cad,
    double shares = 0,
    double contracts = 0,
    double sharesPerContract = 100,
    double pricePerShare = 0,
    double strike = 0,
    double commission = 0,
    double amount = 0,
    Currency? toCurrency,
    double amountIn = 0,
    String? optionId,
    String accountId = marginAccountId,
    String? toAccountId,
  }) {
    return LedgerEvent(
      id: id,
      type: type,
      date: date,
      createdAt: created(),
      accountId: accountId,
      toAccountId: toAccountId,
      ticker: ticker,
      name: name,
      currency: currency,
      shares: shares,
      contracts: contracts,
      sharesPerContract: sharesPerContract,
      pricePerShare: pricePerShare,
      strike: strike,
      commission: commission,
      amount: amount,
      toCurrency: toCurrency,
      amountIn: amountIn,
      optionId: optionId,
    );
  }

  test('sample ledger matches the approved mockup totals', () {
    final snapshot = computePortfolio(
      sampleLedger(),
      accountId: marginAccountId,
    );
    expect(snapshot.cad.cash, 2281);
    expect(snapshot.cad.netDeposits, 6000);
    expect(snapshot.cad.portfolioValue, 6281);
    expect(snapshot.cad.gainLoss, 281);
    expect(snapshot.usd.cash, 740);
    expect(snapshot.usd.netDeposits, 2500);
    expect(snapshot.usd.openAcb, 1760);
    expect(snapshot.usd.premiumAddback, 40);
    expect(snapshot.usd.portfolioValue, 2540);
    expect(snapshot.usd.gainLoss, 40);
    expect(snapshot.openHoldings, hasLength(6));
    expect(snapshot.sharesHeld, 550);
    expect(snapshot.cad.openAcb, 3818);
    expect(snapshot.cad.premiumAddback, 182);
    expect(snapshot.cad.putPremiumAddback, 76);
    expect(snapshot.cad.callPremiumAddback, 106);
    expect(snapshot.openCoveredCallCount, 2);

    final maple = snapshot.position('MRDG')!;
    expect(maple.shares, 100);
    expect(maple.acbPerShare, 4.64);
    expect(maple.totalAcb, 464);
    expect(maple.profitLoss, 54);
    expect(maple.hasOpenCoveredCall, isFalse);
    expect(maple.history.map((row) => row.action).toList(), [
      'Buy',
      'Sell to open',
      'Income',
      'Buy to close',
      'Sell to open',
      'Expired',
    ]);
    expect(maple.history.map((row) => row.acbPerShare).toList(), [
      5,
      4.8,
      4.8,
      4.82,
      4.64,
      4.64,
    ]);

    final cedar = snapshot.position('CLEN')!;
    expect(cedar.acbPerShare, 11.6);
    expect(cedar.hasOpenCoveredCall, isTrue);
    expect(cedar.callAddback, 20);

    final northshore = snapshot.position('NSHM')!;
    expect(northshore.currency, Currency.usd);
    expect(northshore.acbPerShare, 17.6);
    expect(northshore.hasOpenCoveredCall, isTrue);

    expect(snapshot.position('HPFT')!.closed, isTrue);
    expect(snapshot.position('HPFT')!.profitLoss, 120);
    expect(snapshot.position('BHRT')!.profitLoss, -24);

    final riverbend = snapshot.position('RVRB')!;
    expect(riverbend.shares, 200);
    expect(riverbend.putAddback, 76);
    expect(riverbend.callAddback, 50);
    expect(riverbend.premiumAddback, 126);
    expect(riverbend.totalAcb, 874);

    final all = computePortfolio(sampleLedger());
    expect(all.cad.cash, 8251);
    expect(all.cad.netDeposits, 12500);
    expect(all.cad.openAcb, 4348);
    expect(all.cad.premiumAddback, 192);
    expect(all.cad.putPremiumAddback, 76);
    expect(all.cad.callPremiumAddback, 116);
    expect(all.cad.portfolioValue, 12791);
    expect(all.cad.gainLoss, 291);
    expect(all.usd.cash, 746);
    expect(all.usd.netDeposits, 2500);
    expect(all.usd.portfolioValue, 2546);
    expect(all.usd.gainLoss, 46);
    expect(all.openHoldings, hasLength(8));
    expect(all.sharesHeld, 610);
  });

  test('three concurrent wheels keep per-stock put and call premiums in the column totals', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 8000,
        ),
        event(
          id: 'a-buy',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'AAA',
          name: 'Alpha Wheel',
          shares: 100,
          pricePerShare: 10,
        ),
        event(
          id: 'a-call',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'AAA',
          contracts: 1,
          pricePerShare: 0.40,
          strike: 11,
        ),
        event(
          id: 'b-put',
          type: LedgerEventType.sellPut,
          date: DateTime(2026, 1, 4),
          ticker: 'BBB',
          name: 'Beta Wheel',
          contracts: 1,
          pricePerShare: 0.30,
          strike: 8,
        ),
        event(
          id: 'b-assign',
          type: LedgerEventType.assignPut,
          date: DateTime(2026, 1, 20),
          ticker: 'BBB',
          strike: 8,
          optionId: 'b-put',
        ),
        event(
          id: 'c-put',
          type: LedgerEventType.sellPut,
          date: DateTime(2026, 1, 5),
          ticker: 'CCC',
          name: 'Gamma Wheel',
          contracts: 1,
          pricePerShare: 0.50,
          strike: 12,
        ),
        event(
          id: 'c-assign',
          type: LedgerEventType.assignPut,
          date: DateTime(2026, 1, 21),
          ticker: 'CCC',
          strike: 12,
          optionId: 'c-put',
        ),
        event(
          id: 'c-call',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 22),
          ticker: 'CCC',
          contracts: 1,
          pricePerShare: 0.25,
          strike: 13,
        ),
        event(
          id: 'c-btc',
          type: LedgerEventType.buyToCloseCoveredCall,
          date: DateTime(2026, 1, 28),
          ticker: 'CCC',
          pricePerShare: 0.05,
          optionId: 'c-call',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger, accountId: marginAccountId);
    final wheels = snapshot.openHoldings;
    expect(wheels, hasLength(3));
    for (final position in wheels) {
      expect(
        position.putAddback + position.callAddback,
        position.premiumAddback,
      );
    }
    expect(snapshot.position('AAA')!.putAddback, 0);
    expect(snapshot.position('AAA')!.callAddback, 40);
    expect(snapshot.position('BBB')!.putAddback, 30);
    expect(snapshot.position('BBB')!.callAddback, 0);
    expect(snapshot.position('CCC')!.putAddback, 50);
    expect(snapshot.position('CCC')!.callAddback, 20);
    final putTotal = wheels.fold<double>(
      0,
      (sum, position) => sum + position.putAddback,
    );
    final callTotal = wheels.fold<double>(
      0,
      (sum, position) => sum + position.callAddback,
    );
    expect(putTotal, snapshot.cad.putPremiumAddback);
    expect(callTotal, snapshot.cad.callPremiumAddback);
    expect(putTotal + callTotal, snapshot.cad.premiumAddback);
    expect(snapshot.cad.putPremiumAddback, 80);
    expect(snapshot.cad.callPremiumAddback, 60);
    expect(snapshot.cad.premiumAddback, 140);
  });

  test(
    'option premium split sums to the add-back total and is not double counted',
    () {
      final snapshot = computePortfolio(sampleLedger());
      expect(
        snapshot.cad.putPremiumAddback + snapshot.cad.callPremiumAddback,
        snapshot.cad.premiumAddback,
      );
      expect(
        snapshot.usd.putPremiumAddback + snapshot.usd.callPremiumAddback,
        snapshot.usd.premiumAddback,
      );
      expect(snapshot.cad.putPremiumAddback, 76);
      expect(snapshot.cad.callPremiumAddback, 116);
      expect(snapshot.cad.premiumAddback, 192);
      expect(
        snapshot.cad.portfolioValue,
        snapshot.cad.cash +
            snapshot.cad.openAcb +
            snapshot.cad.premiumAddback +
            snapshot.cad.longOptionCost,
      );
      expect(
        snapshot.cad.portfolioValue,
        isNot(
          snapshot.cad.cash +
              snapshot.cad.openAcb +
              snapshot.cad.premiumAddback +
              snapshot.cad.putPremiumAddback +
              snapshot.cad.callPremiumAddback +
              snapshot.cad.longOptionCost,
        ),
      );
    },
  );

  test('covered call premium is a gain while shares are held', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 5,
        ),
        event(
          id: 'c',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.20,
          strike: 6,
        ),
      ],
    );
    final snapshot = computePortfolio(ledger);
    expect(snapshot.cad.cash, 520);
    expect(snapshot.position('ABC')!.totalAcb, 480);
    expect(snapshot.position('ABC')!.callAddback, 20);
    expect(snapshot.cad.portfolioValue, 1020);
    expect(snapshot.cad.gainLoss, 20);
  });

  test('buying back a covered call reduces the premium gain', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 5,
        ),
        event(
          id: 'c',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.20,
        ),
        event(
          id: 'x',
          type: LedgerEventType.buyToCloseCoveredCall,
          date: DateTime(2026, 1, 4),
          ticker: 'ABC',
          pricePerShare: 0.02,
          optionId: 'c',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger);
    expect(snapshot.position('ABC')!.acbPerShare, 4.82);
    expect(snapshot.position('ABC')!.callAddback, 18);
    expect(snapshot.cad.gainLoss, 18);
  });

  test('expired covered call keeps the reduced ACB and the premium gain', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 5,
        ),
        event(
          id: 'c',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.20,
        ),
        event(
          id: 'e',
          type: LedgerEventType.expireCoveredCall,
          date: DateTime(2026, 1, 20),
          ticker: 'ABC',
          optionId: 'c',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger);
    expect(snapshot.position('ABC')!.totalAcb, 480);
    expect(snapshot.position('ABC')!.callAddback, 20);
    expect(snapshot.cad.gainLoss, 20);
  });

  test('called away shares realize profit against the reduced ACB', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 5,
        ),
        event(
          id: 'c',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.20,
          strike: 5.50,
        ),
        event(
          id: 'a',
          type: LedgerEventType.assignCoveredCall,
          date: DateTime(2026, 1, 20),
          ticker: 'ABC',
          strike: 5.50,
          optionId: 'c',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger);
    final position = snapshot.position('ABC')!;
    expect(position.closed, isTrue);
    expect(position.callAddback, 0);
    expect(position.profitLoss, 70);
    expect(snapshot.cad.cash, 1070);
    expect(snapshot.cad.gainLoss, 70);
  });

  test('short put premium is a gain immediately and after expiry', () {
    final opened = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'XYZ',
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
        ],
      ),
    );
    expect(opened.cad.cash, 2030);
    expect(opened.cad.gainLoss, 30);

    final expired = computePortfolio(
      Ledger(
        events: [
          ...opened.cashEvents,
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'XYZ',
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
          event(
            id: 'e',
            type: LedgerEventType.expirePut,
            date: DateTime(2026, 1, 20),
            ticker: 'XYZ',
            optionId: 'p',
          ),
        ],
      ),
    );
    expect(expired.cad.gainLoss, 30);
    expect(expired.position('XYZ')!.closed, isTrue);
    expect(expired.position('XYZ')!.profitLoss, 30);
  });

  test('put buyback reduces the premium gain', () {
    final snapshot = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'XYZ',
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
          event(
            id: 'c',
            type: LedgerEventType.buyToClosePut,
            date: DateTime(2026, 1, 5),
            ticker: 'XYZ',
            pricePerShare: 0.05,
            optionId: 'p',
          ),
        ],
      ),
    );
    expect(snapshot.cad.cash, 2025);
    expect(snapshot.cad.gainLoss, 25);
  });

  test('assigned put lowers starting ACB and keeps the premium as a gain', () {
    final held = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'XYZ',
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
          event(
            id: 'a',
            type: LedgerEventType.assignPut,
            date: DateTime(2026, 1, 20),
            ticker: 'XYZ',
            strike: 10,
            optionId: 'p',
          ),
        ],
      ),
    );
    final position = held.position('XYZ')!;
    expect(position.shares, 100);
    expect(position.acbPerShare, 9.70);
    expect(position.putAddback, 30);
    expect(held.cad.cash, 1030);
    expect(held.cad.portfolioValue, 2030);
    expect(held.cad.gainLoss, 30);

    final sold = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'XYZ',
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
          event(
            id: 'a',
            type: LedgerEventType.assignPut,
            date: DateTime(2026, 1, 20),
            ticker: 'XYZ',
            strike: 10,
            optionId: 'p',
          ),
          event(
            id: 's',
            type: LedgerEventType.sellStock,
            date: DateTime(2026, 2, 1),
            ticker: 'XYZ',
            shares: 100,
            pricePerShare: 10,
          ),
        ],
      ),
    );
    expect(sold.position('XYZ')!.putAddback, 0);
    expect(sold.position('XYZ')!.profitLoss, 30);
    expect(sold.cad.gainLoss, 30);
  });

  test(
    'long option premium leaves cash immediately and settles when closed',
    () {
      final held = computePortfolio(
        Ledger(
          events: [
            event(
              id: 'd',
              type: LedgerEventType.deposit,
              date: DateTime(2026, 1, 1),
              amount: 1000,
            ),
            event(
              id: 'b',
              type: LedgerEventType.buyCall,
              date: DateTime(2026, 1, 2),
              ticker: 'ABC',
              contracts: 1,
              pricePerShare: 1,
              strike: 10,
            ),
          ],
        ),
      );
      expect(held.cad.cash, 900);
      expect(held.cad.longOptionCost, 100);
      expect(held.cad.portfolioValue, 1000);
      expect(held.cad.gainLoss, 0);

      final sold = computePortfolio(
        Ledger(
          events: [
            event(
              id: 'd',
              type: LedgerEventType.deposit,
              date: DateTime(2026, 1, 1),
              amount: 1000,
            ),
            event(
              id: 'b',
              type: LedgerEventType.buyCall,
              date: DateTime(2026, 1, 2),
              ticker: 'ABC',
              contracts: 1,
              pricePerShare: 1,
            ),
            event(
              id: 's',
              type: LedgerEventType.sellCall,
              date: DateTime(2026, 1, 10),
              ticker: 'ABC',
              pricePerShare: 1.50,
              optionId: 'b',
            ),
          ],
        ),
      );
      expect(sold.cad.cash, 1050);
      expect(sold.cad.gainLoss, 50);

      final expired = computePortfolio(
        Ledger(
          events: [
            event(
              id: 'd',
              type: LedgerEventType.deposit,
              date: DateTime(2026, 1, 1),
              amount: 1000,
            ),
            event(
              id: 'b',
              type: LedgerEventType.buyPut,
              date: DateTime(2026, 1, 2),
              ticker: 'ABC',
              contracts: 1,
              pricePerShare: 0.40,
            ),
            event(
              id: 'e',
              type: LedgerEventType.expireLongPut,
              date: DateTime(2026, 1, 20),
              ticker: 'ABC',
              optionId: 'b',
            ),
          ],
        ),
      );
      expect(expired.cad.cash, 960);
      expect(expired.cad.gainLoss, -40);
    },
  );

  test('commissions reduce cash and stay out of ACB', () {
    final snapshot = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
          ),
          event(
            id: 'b',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            shares: 100,
            pricePerShare: 5,
            commission: 1,
          ),
        ],
      ),
    );
    expect(snapshot.cad.cash, 499);
    expect(snapshot.position('ABC')!.totalAcb, 500);
    expect(snapshot.cad.portfolioValue, 999);
    expect(snapshot.cad.gainLoss, -1);
  });

  test('USD short put premium lands in USD cash', () {
    final snapshot = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'cad',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
          ),
          event(
            id: 'usd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
            currency: Currency.usd,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'USDCO',
            name: 'Usd Co',
            currency: Currency.usd,
            contracts: 1,
            pricePerShare: 0.30,
            strike: 10,
          ),
        ],
      ),
    );
    expect(snapshot.cad.cash, 1000);
    expect(snapshot.usd.cash, 2030);
    expect(snapshot.usd.gainLoss, 30);
    expect(snapshot.cad.gainLoss, 0);
    expect(snapshot.position('USDCO')!.currency, Currency.usd);
  });

  test(
    'conversion moves cash between currencies without changing gain or loss',
    () {
      final snapshot = computePortfolio(
        Ledger(
          events: [
            event(
              id: 'd',
              type: LedgerEventType.deposit,
              date: DateTime(2026, 1, 1),
              amount: 1000,
            ),
            event(
              id: 'c',
              type: LedgerEventType.convert,
              date: DateTime(2026, 1, 2),
              currency: Currency.cad,
              toCurrency: Currency.usd,
              amount: 200,
              amountIn: 145,
            ),
          ],
        ),
      );
      expect(snapshot.cad.cash, 800);
      expect(snapshot.usd.cash, 145);
      expect(snapshot.cad.netDeposits, 1000);
      expect(snapshot.usd.netDeposits, 0);
      expect(snapshot.cad.portfolioValue, 800);
      expect(snapshot.usd.portfolioValue, 145);
      expect(snapshot.cad.gainLoss, 0);
      expect(snapshot.usd.gainLoss, 0);
    },
  );

  test('totals stay separate for CAD and USD positions', () {
    final snapshot = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'cad',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
          ),
          event(
            id: 'usd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 2000,
            currency: Currency.usd,
          ),
          event(
            id: 'b-cad',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            shares: 100,
            pricePerShare: 5,
          ),
          event(
            id: 'b-usd',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'USDCO',
            currency: Currency.usd,
            shares: 100,
            pricePerShare: 10,
          ),
          event(
            id: 'call',
            type: LedgerEventType.sellCoveredCall,
            date: DateTime(2026, 1, 3),
            ticker: 'USDCO',
            currency: Currency.usd,
            contracts: 1,
            pricePerShare: 0.20,
          ),
        ],
      ),
    );
    expect(snapshot.cad.cash, 500);
    expect(snapshot.cad.openAcb, 500);
    expect(snapshot.cad.portfolioValue, 1000);
    expect(snapshot.cad.gainLoss, 0);
    expect(snapshot.usd.cash, 1020);
    expect(snapshot.usd.openAcb, 980);
    expect(snapshot.usd.premiumAddback, 20);
    expect(snapshot.usd.portfolioValue, 2020);
    expect(snapshot.usd.gainLoss, 20);
    expect(snapshot.position('USDCO')!.totalAcb, 980);
  });

  test('old ledger JSON with exchange-rate fields still loads', () {
    final ledger = Ledger.fromJson({
      'version': 1,
      'events': [
        {
          'id': 'd',
          'type': 'deposit',
          'date': '2026-01-01T00:00:00.000',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'amountCad': 2000,
          'fxRate': 1,
          'currency': 'cad',
        },
        {
          'id': 'b',
          'type': 'buyStock',
          'date': '2026-01-02T00:00:00.000',
          'createdAt': '2026-01-01T00:01:00.000Z',
          'ticker': 'USDCO',
          'name': 'Usd Co',
          'currency': 'usd',
          'fxRate': 1.35,
          'shares': 100,
          'pricePerShare': 10,
        },
      ],
    });
    final snapshot = computePortfolio(ledger);
    expect(snapshot.cad.cash, 2000);
    expect(snapshot.usd.cash, -1000);
    expect(snapshot.position('USDCO')!.totalAcb, 1000);
    expect(snapshot.usd.portfolioValue, 0);
  });

  test('withdrawals reduce cash and net deposits without splitting gains', () {
    final snapshot = computePortfolio(
      Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
          ),
          event(
            id: 'w',
            type: LedgerEventType.withdrawal,
            date: DateTime(2026, 1, 2),
            amount: 200,
          ),
        ],
      ),
    );
    expect(snapshot.cad.cash, 800);
    expect(snapshot.cad.netDeposits, 800);
    expect(snapshot.cad.gainLoss, 0);
  });

  test('same stock in two accounts keeps separate ACB', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'm-dep',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 2000,
          accountId: marginAccountId,
        ),
        event(
          id: 't-dep',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 2000,
          accountId: tfsaAccountId,
        ),
        event(
          id: 'm-buy',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          name: 'Abc Co',
          shares: 100,
          pricePerShare: 5,
          accountId: marginAccountId,
        ),
        event(
          id: 't-buy',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          name: 'Abc Co',
          shares: 50,
          pricePerShare: 8,
          accountId: tfsaAccountId,
        ),
        event(
          id: 'm-call',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.40,
          accountId: marginAccountId,
        ),
      ],
    );
    final margin = computePortfolio(ledger, accountId: marginAccountId);
    final tfsa = computePortfolio(ledger, accountId: tfsaAccountId);
    final all = computePortfolio(ledger);
    expect(margin.position('ABC')!.acbPerShare, 4.6);
    expect(margin.position('ABC')!.totalAcb, 460);
    expect(tfsa.position('ABC')!.acbPerShare, 8);
    expect(tfsa.position('ABC')!.totalAcb, 400);
    expect(
      all.openHoldings.where((position) => position.ticker == 'ABC'),
      hasLength(2),
    );
    expect(all.cad.openAcb, 860);
  });

  test('transfer changes per-account net deposits but not all-accounts net deposits', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
          accountId: marginAccountId,
        ),
        event(
          id: 'x',
          type: LedgerEventType.transfer,
          date: DateTime(2026, 1, 2),
          amount: 250,
          accountId: marginAccountId,
          toAccountId: tfsaAccountId,
        ),
      ],
    );
    final margin = computePortfolio(ledger, accountId: marginAccountId);
    final tfsa = computePortfolio(ledger, accountId: tfsaAccountId);
    final all = computePortfolio(ledger);
    expect(margin.cad.cash, 750);
    expect(margin.cad.netDeposits, 750);
    expect(tfsa.cad.cash, 250);
    expect(tfsa.cad.netDeposits, 250);
    expect(all.cad.cash, 1000);
    expect(all.cad.netDeposits, 1000);
    expect(all.cad.gainLoss, 0);
    expect(margin.cad.gainLoss, 0);
    expect(tfsa.cad.gainLoss, 0);
  });

  test('account-less ledger migrates every entry to Margin', () {
    final ledger = Ledger.fromJson({
      'version': 2,
      'events': [
        {
          'id': 'd',
          'type': 'deposit',
          'date': '2026-01-01T00:00:00.000',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'amountCad': 2000,
          'fxRate': 1,
          'currency': 'cad',
        },
        {
          'id': 'b',
          'type': 'buyStock',
          'date': '2026-01-02T00:00:00.000',
          'createdAt': '2026-01-01T00:01:00.000Z',
          'ticker': 'USDCO',
          'name': 'Usd Co',
          'currency': 'usd',
          'fxRate': 1.35,
          'shares': 100,
          'pricePerShare': 10,
        },
      ],
    });
    expect(ledger.accounts.map((account) => account.name), [
      'Margin',
      'TFSA',
      'RSP',
    ]);
    expect(
      ledger.events.every((event) => event.accountId == marginAccountId),
      isTrue,
    );
    final margin = computePortfolio(ledger, accountId: marginAccountId);
    final all = computePortfolio(ledger);
    expect(margin.cad.cash, 2000);
    expect(margin.usd.cash, -1000);
    expect(margin.position('USDCO')!.accountId, marginAccountId);
    expect(all.cad.cash, 2000);
    expect(all.usd.cash, -1000);
  });

  test('margin cash may go negative and interest reduces cash without changing ACB', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 500,
          accountId: marginAccountId,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 8,
          accountId: marginAccountId,
        ),
        event(
          id: 'i',
          type: LedgerEventType.marginInterest,
          date: DateTime(2026, 1, 3),
          amount: 12,
          accountId: marginAccountId,
        ),
      ],
    );
    final snapshot = computePortfolio(ledger, accountId: marginAccountId);
    expect(snapshot.cad.cash, -312);
    expect(snapshot.position('ABC')!.totalAcb, 800);
    expect(snapshot.cad.netDeposits, 500);
    expect(snapshot.cad.portfolioValue, 488);
    expect(snapshot.cad.gainLoss, -12);
  });

  test('linked income raises stock profit and cash without changing ACB or net deposits', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          name: 'Abc Co',
          shares: 100,
          pricePerShare: 5,
        ),
        LedgerEvent(
          id: 'div',
          type: LedgerEventType.income,
          date: DateTime(2026, 2, 1),
          createdAt: DateTime.utc(2026, 2, 1),
          ticker: 'ABC',
          name: 'Abc Co',
          amount: 12,
          incomeKind: IncomeKind.dividend,
          incomeLabel: 'Dividend',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger, accountId: marginAccountId);
    final position = snapshot.position('ABC')!;
    expect(snapshot.cad.cash, 512);
    expect(snapshot.cad.netDeposits, 1000);
    expect(snapshot.cad.gainLoss, 12);
    expect(position.totalAcb, 500);
    expect(position.acbPerShare, 5);
    expect(position.premiumAddback, 0);
    expect(position.profitLoss, 12);
    expect(position.history.last.action, 'Income');
    expect(position.history.last.details, 'Dividend');
    expect(position.history.last.totalAcb, 500);
  });

  test(
    'linked income is allowed after shares are sold and stays in that account',
    () {
      final ledger = Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
            accountId: marginAccountId,
          ),
          event(
            id: 'td',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
            accountId: tfsaAccountId,
          ),
          event(
            id: 'b',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            shares: 10,
            pricePerShare: 10,
            accountId: marginAccountId,
          ),
          event(
            id: 's',
            type: LedgerEventType.sellStock,
            date: DateTime(2026, 1, 3),
            ticker: 'ABC',
            shares: 10,
            pricePerShare: 11,
            accountId: marginAccountId,
          ),
          event(
            id: 'tb',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            shares: 10,
            pricePerShare: 8,
            accountId: tfsaAccountId,
          ),
          LedgerEvent(
            id: 'div',
            type: LedgerEventType.income,
            date: DateTime(2026, 3, 1),
            createdAt: DateTime.utc(2026, 3, 1),
            accountId: marginAccountId,
            ticker: 'ABC',
            amount: 4,
            incomeKind: IncomeKind.dividend,
            incomeLabel: 'Dividend',
          ),
        ],
      );
      final margin = computePortfolio(ledger, accountId: marginAccountId);
      final tfsa = computePortfolio(ledger, accountId: tfsaAccountId);
      final closed = margin.position('ABC')!;
      expect(closed.closed, isTrue);
      expect(closed.shares, 0);
      expect(closed.totalAcb, 0);
      expect(closed.profitLoss, 14);
      expect(closed.history.map((row) => row.action), [
        'Buy',
        'Sell',
        'Income',
      ]);
      expect(margin.cad.cash, 1014);
      expect(margin.cad.netDeposits, 1000);
      expect(tfsa.position('ABC')!.profitLoss, 0);
      expect(tfsa.position('ABC')!.totalAcb, 80);
      expect(tfsa.cad.cash, 920);
    },
  );

  test('unlinked income raises cash and gain only', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 500,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 10,
          pricePerShare: 10,
        ),
        LedgerEvent(
          id: 'rebate',
          type: LedgerEventType.income,
          date: DateTime(2026, 1, 4),
          createdAt: DateTime.utc(2026, 1, 4),
          currency: Currency.usd,
          amount: 7.5,
          incomeKind: IncomeKind.securitiesLendingRebate,
          incomeLabel: 'Securities lending rebate',
        ),
      ],
    );
    final snapshot = computePortfolio(ledger, accountId: marginAccountId);
    expect(snapshot.usd.cash, 7.5);
    expect(snapshot.usd.netDeposits, 0);
    expect(snapshot.usd.gainLoss, 7.5);
    expect(snapshot.cad.cash, 400);
    expect(snapshot.cad.netDeposits, 500);
    expect(snapshot.cad.gainLoss, 0);
    expect(snapshot.position('ABC')!.totalAcb, 100);
    expect(snapshot.position('ABC')!.profitLoss, 0);
    expect(snapshot.positions, hasLength(1));
  });

  test('all-accounts totals include income from every account', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'md',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
          accountId: marginAccountId,
        ),
        event(
          id: 'td',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 400,
          currency: Currency.usd,
          accountId: tfsaAccountId,
        ),
        LedgerEvent(
          id: 'mi',
          type: LedgerEventType.income,
          date: DateTime(2026, 2, 1),
          createdAt: DateTime.utc(2026, 2, 1),
          accountId: marginAccountId,
          amount: 15,
          incomeKind: IncomeKind.interest,
          incomeLabel: 'Interest',
        ),
        LedgerEvent(
          id: 'ti',
          type: LedgerEventType.income,
          date: DateTime(2026, 2, 2),
          createdAt: DateTime.utc(2026, 2, 2),
          accountId: tfsaAccountId,
          ticker: 'USDCO',
          name: 'Usd Co',
          currency: Currency.usd,
          amount: 9,
          incomeKind: IncomeKind.dividend,
          incomeLabel: 'Dividend',
        ),
      ],
    );
    final all = computePortfolio(ledger);
    final margin = computePortfolio(ledger, accountId: marginAccountId);
    final tfsa = computePortfolio(ledger, accountId: tfsaAccountId);
    expect(margin.cad.cash, 1015);
    expect(margin.cad.netDeposits, 1000);
    expect(margin.cad.gainLoss, 15);
    expect(tfsa.usd.cash, 409);
    expect(tfsa.usd.netDeposits, 400);
    expect(tfsa.usd.gainLoss, 9);
    expect(tfsa.position('USDCO')!.profitLoss, 9);
    expect(tfsa.position('USDCO')!.totalAcb, 0);
    expect(all.cad.cash, 1015);
    expect(all.cad.netDeposits, 1000);
    expect(all.cad.gainLoss, 15);
    expect(all.usd.cash, 409);
    expect(all.usd.netDeposits, 400);
    expect(all.usd.gainLoss, 9);
  });

  test('income entries round-trip and older ledgers still load', () {
    final ledger = Ledger.fromJson({
      'version': 3,
      'accounts': [
        {'id': 'margin', 'name': 'Margin'},
      ],
      'events': [
        {
          'id': 'd',
          'type': 'deposit',
          'date': '2026-01-01T00:00:00.000',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'accountId': 'margin',
          'currency': 'cad',
          'amount': 100,
        },
        {
          'id': 'i',
          'type': 'income',
          'date': '2026-01-02T00:00:00.000',
          'createdAt': '2026-01-02T00:00:00.000Z',
          'accountId': 'margin',
          'currency': 'cad',
          'amount': 3,
          'incomeKind': 'dividend',
          'incomeLabel': 'Dividend',
          'ticker': 'ABC',
          'name': 'Abc Co',
        },
      ],
    });
    final loaded = Ledger.fromJson(ledger.toJson());
    final income = loaded.events.singleWhere(
      (event) => event.type == LedgerEventType.income,
    );
    expect(income.incomeKind, IncomeKind.dividend);
    expect(income.ticker, 'ABC');
    expect(computePortfolio(loaded).cad.cash, 103);

    final older = Ledger.fromJson({
      'version': 2,
      'events': [
        {
          'id': 'd',
          'type': 'deposit',
          'date': '2026-01-01T00:00:00.000',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'amountCad': 200,
          'currency': 'cad',
        },
      ],
    });
    expect(older.events.single.amount, 200);
    expect(computePortfolio(older).cad.cash, 200);
  });

  void expectStatementMatchesCash(Ledger ledger, {String? accountId}) {
    final snapshot = computePortfolio(ledger, accountId: accountId);
    for (final currency in Currency.values) {
      final statement = computeCashStatement(
        ledger,
        accountId: accountId,
        currency: currency,
      );
      expect(statement.endingBalance, snapshot.totals(currency).cash);
      var balance = 0.0;
      for (final row in statement.rows) {
        balance = ((balance + row.amount) * 100).round() / 100;
        expect(row.balance, balance);
      }
      if (statement.rows.isEmpty) {
        expect(statement.endingBalance, 0);
      } else {
        expect(statement.rows.last.balance, statement.endingBalance);
      }
    }
  }

  test('cash statement ending balance matches the cash card', () {
    final ledger = sampleLedger();
    expectStatementMatchesCash(ledger);
    expectStatementMatchesCash(ledger, accountId: marginAccountId);
    expectStatementMatchesCash(ledger, accountId: tfsaAccountId);
    expectStatementMatchesCash(ledger, accountId: rspAccountId);

    final marginUsd = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.usd,
    );
    expect(marginUsd.endingBalance, 740);
    expect(
      marginUsd.rows.map((row) => row.description),
      containsAll([
        'Deposit',
        'Bought NSHM 100 sh @ \$18.00',
        'Sold call NSHM 1 × \$20.00 @ \$0.40',
      ]),
    );
    expect(
      marginUsd.rows.any((row) => row.description.contains('expired')),
      isFalse,
    );
  });

  test('cash statement includes put assignment cash out and call assignment cash in', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 5000,
          currency: Currency.usd,
        ),
        event(
          id: 'put',
          type: LedgerEventType.sellPut,
          date: DateTime(2026, 1, 2),
          ticker: 'LCID',
          name: 'Lucid',
          currency: Currency.usd,
          contracts: 2,
          pricePerShare: 0.38,
          strike: 5,
        ),
        event(
          id: 'assign-put',
          type: LedgerEventType.assignPut,
          date: DateTime(2026, 1, 20),
          ticker: 'LCID',
          currency: Currency.usd,
          strike: 5,
          optionId: 'put',
        ),
        event(
          id: 'call',
          type: LedgerEventType.sellCoveredCall,
          date: DateTime(2026, 1, 21),
          ticker: 'LCID',
          currency: Currency.usd,
          contracts: 2,
          pricePerShare: 0.20,
          strike: 6,
        ),
        event(
          id: 'assign-call',
          type: LedgerEventType.assignCoveredCall,
          date: DateTime(2026, 2, 1),
          ticker: 'LCID',
          currency: Currency.usd,
          strike: 6,
          optionId: 'call',
        ),
      ],
    );
    expectStatementMatchesCash(ledger, accountId: marginAccountId);
    final statement = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.usd,
    );
    expect(statement.rows.map((row) => row.description).toList(), [
      'Deposit',
      'Sold put LCID 2 × \$5.00 @ \$0.38',
      'Assigned LCID 200 sh @ \$5.00',
      'Sold call LCID 2 × \$6.00 @ \$0.20',
      'Called away LCID 200 sh @ \$6.00',
    ]);
    expect(statement.rows[1].amount, 76);
    expect(statement.rows[2].amount, -1000);
    expect(statement.rows[4].amount, 1200);
    expect(statement.endingBalance, 5000 + 76 - 1000 + 40 + 1200);
  });

  test('cash statement shows commission on its own line', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'b',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 2),
          ticker: 'ABC',
          shares: 100,
          pricePerShare: 5,
          commission: 1,
        ),
        event(
          id: 'p',
          type: LedgerEventType.sellPut,
          date: DateTime(2026, 1, 3),
          ticker: 'ABC',
          contracts: 1,
          pricePerShare: 0.30,
          strike: 4,
          commission: 0.50,
        ),
      ],
    );
    expectStatementMatchesCash(ledger, accountId: marginAccountId);
    final statement = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.cad,
    );
    expect(
      statement.rows.map((row) => '${row.description}:${row.amount}').toList(),
      [
        'Deposit:1000.0',
        'Bought ABC 100 sh @ \$5.00:-500.0',
        'Commission:-1.0',
        'Sold put ABC 1 × \$4.00 @ \$0.30:30.0',
        'Commission:-0.5',
      ],
    );
    expect(statement.endingBalance, 528.5);
  });

  test(
    'cash statement keeps a commission that nets the trade cash to zero',
    () {
      final ledger = Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 1000,
          ),
          event(
            id: 'p',
            type: LedgerEventType.sellPut,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            contracts: 1,
            pricePerShare: 0.01,
            strike: 4,
            commission: 1,
          ),
        ],
      );
      expectStatementMatchesCash(ledger, accountId: marginAccountId);
      final statement = computeCashStatement(
        ledger,
        accountId: marginAccountId,
        currency: Currency.cad,
      );
      expect(
        statement.rows
            .map((row) => '${row.description}:${row.amount}')
            .toList(),
        [
          'Deposit:1000.0',
          'Sold put ABC 1 × \$4.00 @ \$0.01:1.0',
          'Commission:-1.0',
        ],
      );
      expect(statement.endingBalance, 1000);
    },
  );

  test('cash statement records each conversion leg in its own currency', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
        ),
        event(
          id: 'c',
          type: LedgerEventType.convert,
          date: DateTime(2026, 1, 2),
          currency: Currency.cad,
          toCurrency: Currency.usd,
          amount: 200,
          amountIn: 145,
        ),
      ],
    );
    expectStatementMatchesCash(ledger, accountId: marginAccountId);
    final cad = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.cad,
    );
    final usd = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.usd,
    );
    expect(cad.rows.last.description, 'Converted CAD→USD');
    expect(cad.rows.last.amount, -200);
    expect(cad.endingBalance, 800);
    expect(usd.rows.single.description, 'Converted CAD→USD');
    expect(usd.rows.single.amount, 145);
    expect(usd.endingBalance, 145);
  });

  test('cash statement shows both transfer legs in all accounts', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
          accountId: marginAccountId,
        ),
        event(
          id: 'x',
          type: LedgerEventType.transfer,
          date: DateTime(2026, 1, 2),
          amount: 250,
          accountId: marginAccountId,
          toAccountId: tfsaAccountId,
        ),
      ],
    );
    expectStatementMatchesCash(ledger);
    expectStatementMatchesCash(ledger, accountId: marginAccountId);
    expectStatementMatchesCash(ledger, accountId: tfsaAccountId);

    final margin = computeCashStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.cad,
    );
    expect(margin.rows.last.description, 'Transfer to TFSA');
    expect(margin.rows.last.amount, -250);
    expect(margin.endingBalance, 750);

    final tfsa = computeCashStatement(
      ledger,
      accountId: tfsaAccountId,
      currency: Currency.cad,
    );
    expect(tfsa.rows.single.description, 'Transfer from Margin');
    expect(tfsa.rows.single.amount, 250);
    expect(tfsa.endingBalance, 250);

    final all = computeCashStatement(ledger, currency: Currency.cad);
    expect(all.isAllAccounts, isTrue);
    expect(
      all.rows.map(
        (row) => '${row.accountName}:${row.description}:${row.amount}',
      ),
      [
        'Margin:Deposit:1000.0',
        'Margin:Transfer to TFSA:-250.0',
        'TFSA:Transfer from Margin:250.0',
      ],
    );
    expect(all.rows[1].balance, 750);
    expect(all.rows[2].balance, 1000);
    expect(all.endingBalance, 1000);
  });

  test(
    'cash statement omits worthless expiries and keeps other cash movers',
    () {
      final ledger = Ledger(
        events: [
          event(
            id: 'd',
            type: LedgerEventType.deposit,
            date: DateTime(2026, 1, 1),
            amount: 3000,
          ),
          event(
            id: 'buy',
            type: LedgerEventType.buyStock,
            date: DateTime(2026, 1, 2),
            ticker: 'ABC',
            shares: 100,
            pricePerShare: 10,
          ),
          event(
            id: 'call',
            type: LedgerEventType.sellCoveredCall,
            date: DateTime(2026, 1, 3),
            ticker: 'ABC',
            contracts: 1,
            pricePerShare: 0.40,
            strike: 12,
          ),
          event(
            id: 'exp',
            type: LedgerEventType.expireCoveredCall,
            date: DateTime(2026, 2, 1),
            ticker: 'ABC',
            optionId: 'call',
          ),
          event(
            id: 'w',
            type: LedgerEventType.withdrawal,
            date: DateTime(2026, 2, 2),
            amount: 50,
          ),
          event(
            id: 'i',
            type: LedgerEventType.marginInterest,
            date: DateTime(2026, 2, 3),
            amount: 12,
          ),
          event(
            id: 'inc',
            type: LedgerEventType.income,
            date: DateTime(2026, 2, 4),
            ticker: 'ABC',
            amount: 8,
          ),
          event(
            id: 'long',
            type: LedgerEventType.buyCall,
            date: DateTime(2026, 2, 5),
            ticker: 'ABC',
            contracts: 1,
            pricePerShare: 0.25,
            strike: 11,
          ),
          event(
            id: 'sell-long',
            type: LedgerEventType.sellCall,
            date: DateTime(2026, 2, 6),
            ticker: 'ABC',
            pricePerShare: 0.10,
            optionId: 'long',
          ),
        ],
      );
      expectStatementMatchesCash(ledger, accountId: marginAccountId);
      final statement = computeCashStatement(
        ledger,
        accountId: marginAccountId,
        currency: Currency.cad,
      );
      expect(statement.rows.map((row) => row.description).toList(), [
        'Deposit',
        'Bought ABC 100 sh @ \$10.00',
        'Sold call ABC 1 × \$12.00 @ \$0.40',
        'Withdrawal',
        'Margin interest',
        'Income ABC',
        'Bought call ABC 1 × \$11.00 @ \$0.25',
        'Sold call ABC 1 @ \$0.10',
      ]);
    },
  );

  void expectDepositStatementMatchesCard(Ledger ledger, {String? accountId}) {
    final snapshot = computePortfolio(ledger, accountId: accountId);
    for (final currency in Currency.values) {
      final statement = computeDepositStatement(
        ledger,
        accountId: accountId,
        currency: currency,
      );
      expect(
        statement.endingNetDeposits,
        snapshot.totals(currency).netDeposits,
      );
      expect(
        statement.endingNetDeposits,
        ((statement.totalDeposited - statement.totalWithdrawn) * 100).round() /
            100,
      );
      var balance = 0.0;
      for (final row in statement.rows) {
        balance = ((balance + row.amount) * 100).round() / 100;
        expect(row.balance, balance);
      }
      if (statement.rows.isEmpty) {
        expect(statement.endingNetDeposits, 0);
      } else {
        expect(statement.rows.last.balance, statement.endingNetDeposits);
      }
    }
  }

  test('deposit statement matches the net deposits card with transfers', () {
    final ledger = Ledger(
      events: [
        event(
          id: 'd',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 1),
          amount: 1000,
          accountId: marginAccountId,
        ),
        event(
          id: 'w',
          type: LedgerEventType.withdrawal,
          date: DateTime(2026, 1, 2),
          amount: 100,
          accountId: marginAccountId,
        ),
        event(
          id: 'x',
          type: LedgerEventType.transfer,
          date: DateTime(2026, 1, 3),
          amount: 250,
          accountId: marginAccountId,
          toAccountId: tfsaAccountId,
        ),
        event(
          id: 'buy',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 1, 4),
          ticker: 'ABC',
          shares: 10,
          pricePerShare: 5,
          accountId: marginAccountId,
        ),
        event(
          id: 'inc',
          type: LedgerEventType.income,
          date: DateTime(2026, 1, 5),
          amount: 8,
          accountId: marginAccountId,
        ),
        event(
          id: 'fx',
          type: LedgerEventType.convert,
          date: DateTime(2026, 1, 6),
          currency: Currency.cad,
          toCurrency: Currency.usd,
          amount: 50,
          amountIn: 36,
          accountId: marginAccountId,
        ),
      ],
    );

    expectDepositStatementMatchesCard(ledger, accountId: marginAccountId);
    expectDepositStatementMatchesCard(ledger, accountId: tfsaAccountId);
    expectDepositStatementMatchesCard(ledger);

    final margin = computeDepositStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.cad,
    );
    expect(
      margin.rows.map((row) => '${row.description}:${row.amount}').toList(),
      ['Deposit:1000.0', 'Withdrawal:-100.0', 'Transfer to TFSA:-250.0'],
    );
    expect(margin.totalDeposited, 1000);
    expect(margin.totalWithdrawn, 350);
    expect(margin.endingNetDeposits, 650);

    final tfsa = computeDepositStatement(
      ledger,
      accountId: tfsaAccountId,
      currency: Currency.cad,
    );
    expect(tfsa.rows.single.description, 'Transfer from Margin');
    expect(tfsa.rows.single.amount, 250);
    expect(tfsa.totalDeposited, 250);
    expect(tfsa.endingNetDeposits, 250);

    final all = computeDepositStatement(ledger, currency: Currency.cad);
    expect(all.isAllAccounts, isTrue);
    expect(
      all.rows.map(
        (row) => '${row.accountName}:${row.description}:${row.amount}',
      ),
      ['Margin:Deposit:1000.0', 'Margin:Withdrawal:-100.0'],
    );
    expect(all.endingNetDeposits, 900);
    expect(
      all.rows.any((row) => row.description.startsWith('Transfer')),
      isFalse,
    );
  });

  test('sample deposit statement matches the net deposits card', () {
    final ledger = sampleLedger();
    expectDepositStatementMatchesCard(ledger);
    expectDepositStatementMatchesCard(ledger, accountId: marginAccountId);
    expectDepositStatementMatchesCard(ledger, accountId: tfsaAccountId);
    expectDepositStatementMatchesCard(ledger, accountId: rspAccountId);

    final margin = computeDepositStatement(
      ledger,
      accountId: marginAccountId,
      currency: Currency.cad,
    );
    expect(margin.endingNetDeposits, 6000);
    expect(
      margin.rows.map((row) => row.description),
      containsAll(['Deposit', 'Transfer to TFSA']),
    );

    final all = computeDepositStatement(ledger, currency: Currency.cad);
    expect(all.endingNetDeposits, 12500);
    expect(all.rows, hasLength(3));
  });
}
