import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investment_tracker/data/sample_ledger.dart';
import 'package:investment_tracker/main.dart';
import 'package:investment_tracker/models/ledger.dart';
import 'package:investment_tracker/storage/ledger_store.dart';
import 'package:investment_tracker/storage/pricer_store.dart';

void main() {
  testWidgets(
    'portfolio overview shows CAD and USD totals and opens a USD stock',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        InvestmentTrackerApp(store: MemoryLedgerStore(sampleLedger())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Investment Tracker'), findsOneWidget);
      expect(find.text('All accounts'), findsOneWidget);
      expect(find.text('Margin'), findsWidgets);
      expect(find.text('TFSA'), findsWidgets);
      expect(find.text(r'$8,251.00 CAD'), findsWidgets);
      expect(find.text(r'$746.00 USD'), findsWidgets);
      expect(find.text(r'$12,791.00 CAD'), findsWidgets);
      expect(find.text(r'$2,546.00 USD'), findsWidgets);
      expect(find.text('Northshore Mining'), findsWidgets);
      expect(find.text('Call open'), findsWidgets);
      expect(find.text('CAD positions'), findsOneWidget);
      expect(find.text('USD positions'), findsOneWidget);
      expect(find.text('CAD total'), findsOneWidget);
      expect(find.text('USD total'), findsOneWidget);
      expect(find.text(r'$0.00 USD'), findsNothing);
      expect(find.text('510'), findsOneWidget);
      expect(find.text('100'), findsWidgets);
      expect(find.text(r'$4,348.00 CAD'), findsWidgets);
      expect(find.text(r'$1,760.00 USD'), findsWidgets);

      await tester.tap(find.text('TFSA').first);
      await tester.pumpAndSettle();
      expect(find.text(r'$4,210.00 CAD'), findsWidgets);
      expect(find.text('Maple Ridge Corp'), findsWidgets);
      expect(find.text(r'$5.80 CAD'), findsWidgets);

      await tester.tap(find.text('All accounts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Northshore Mining').first);
      await tester.pumpAndSettle();

      expect(find.text('Trade history'), findsOneWidget);
      expect(find.text(r'$17.60 USD'), findsWidgets);
      expect(find.text(r'+$40.00 USD'), findsWidgets);
      expect(find.text('Sell to open'), findsWidgets);
    },
  );

  testWidgets('premium pricer tab prices a typed short put without the ledger', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pricerStore = MemoryPricerStore();
    await tester.pumpWidget(
      InvestmentTrackerApp(
        store: MemoryLedgerStore(sampleLedger()),
        pricerStore: pricerStore,
        clock: () => DateTime(2026, 12, 29),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tracker'), findsOneWidget);
    expect(find.text('Premium Pricer'), findsOneWidget);
    expect(find.text('All accounts'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-pricer')));
    await tester.pumpAndSettle();

    expect(find.text('All accounts'), findsNothing);
    expect(find.text('+ Add trade'), findsNothing);
    expect(
      find.text(
        'Enter stock price, strike, expiry or days to expiry, and your volatility estimate.',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('pricer-spot')), '5.20');
    await tester.enterText(find.byKey(const Key('pricer-strike')), '5');
    await tester.enterText(find.byKey(const Key('pricer-dte')), '30');
    await tester.enterText(find.byKey(const Key('pricer-bid')), '0.20');
    await tester.enterText(find.byKey(const Key('pricer-ask')), '0.24');
    await tester.enterText(find.byKey(const Key('pricer-iv')), '65');
    await tester.enterText(find.byKey(const Key('pricer-your-vol')), '55');
    await tester.pumpAndSettle();

    expect(find.text('Fair value'), findsOneWidget);
    expect(find.byKey(const Key('pricer-fair-value')), findsOneWidget);
    expect(find.byKey(const Key('pricer-range')), findsOneWidget);
    expect(find.text('Premium cheap'), findsNothing);
    expect(find.text('Edge vs fair value'), findsNothing);
    expect(find.textContaining('0.2240'), findsWidgets);
    expect(find.text(r'$4.78 USD'), findsOneWidget);
    expect(find.text(r'$477.60 USD'), findsOneWidget);
    expect(find.textContaining('Mid 0.2200'), findsOneWidget);
    expect(find.textContaining('at fair value'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Model estimate only'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Model estimate only'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Fair value'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );

    await tester.tap(find.byKey(const Key('tab-tracker')));
    await tester.pumpAndSettle();
    expect(find.text('All accounts'), findsOneWidget);
    expect(find.text(r'$8,251.00 CAD'), findsWidgets);

    await tester.tap(find.byKey(const Key('tab-pricer')));
    await tester.pumpAndSettle();
    expect(find.text('Fair value'), findsOneWidget);
    expect((await pricerStore.load()).spot, '5.20');

    await tester.enterText(find.byKey(const Key('pricer-bid')), '');
    await tester.enterText(find.byKey(const Key('pricer-ask')), '');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pricer-range')), findsNothing);
    expect(find.text('Fair value'), findsOneWidget);
    expect(find.textContaining('0.2240'), findsWidgets);
  });

  testWidgets('portfolio breakdown lines up CAD and USD columns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      InvestmentTrackerApp(store: MemoryLedgerStore(sampleLedger())),
    );
    await tester.pumpAndSettle();

    expect(find.text('+ Add trade'), findsOneWidget);
    expect(find.text('Deposit'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Withdrawal'), findsOneWidget);
    expect(find.text('Interest'), findsOneWidget);
    expect(find.text('Convert'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Put premium'), findsWidgets);
    expect(find.text('Call premiums'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('How portfolio value is made up'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('CAD'), findsWidgets);
    expect(find.text('USD'), findsWidgets);
    expect(find.text('Option premiums'), findsOneWidget);
    expect(find.text('Option premiums on shares still held'), findsOneWidget);
    expect(find.text('Put premium from assignment'), findsNothing);
    expect(find.text('Call premiums (net)'), findsNothing);
    expect(find.text('Portfolio value'), findsWidgets);
    expect(find.text(r'$12,791.00'), findsOneWidget);
    expect(find.text(r'$2,546.00'), findsOneWidget);
  });

  testWidgets('portfolio omits a currency section with no open positions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ledger = Ledger(
      events: [
        LedgerEvent(
          id: 'dep',
          type: LedgerEventType.deposit,
          date: DateTime(2026, 1, 2),
          createdAt: DateTime.utc(2026, 1, 2),
          amount: 1000,
        ),
        LedgerEvent(
          id: 'buy',
          type: LedgerEventType.buyStock,
          date: DateTime(2026, 3, 2),
          createdAt: DateTime.utc(2026, 3, 2),
          ticker: 'MRDG',
          name: 'Maple Ridge Corp',
          shares: 100,
          pricePerShare: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      InvestmentTrackerApp(store: MemoryLedgerStore(ledger)),
    );
    await tester.pumpAndSettle();

    expect(find.text('CAD positions'), findsOneWidget);
    expect(find.text('CAD total'), findsOneWidget);
    expect(find.text('USD positions'), findsNothing);
    expect(find.text('USD total'), findsNothing);
    expect(find.text('Maple Ridge Corp'), findsWidgets);
  });

  testWidgets(
    'all-accounts close-out lists an expired TFSA put and assigns it there',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = MemoryLedgerStore(_expiredOptionLedger());
      await tester.pumpWidget(InvestmentTrackerApp(store: store));
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Add trade'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buy stock'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Put assigned').last);
      await tester.pumpAndSettle();

      final optionDropdown = find.ancestor(
        of: find.text('Select open option'),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      await tester.ensureVisible(optionDropdown);
      await tester.pumpAndSettle();
      expect(find.text('Select open option'), findsOneWidget);
      await tester.tap(optionDropdown);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('TFSA · LCID · Short put · 2 · strike \$5.00 USD'),
        findsWidgets,
      );
      expect(find.textContaining('Oct 2, 2026'), findsWidgets);

      await tester.tap(find.textContaining('TFSA · LCID · Short put').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save trade'));
      await tester.tap(find.text('Save trade'));
      await tester.pumpAndSettle();

      final saved = await store.load();
      final assignment = saved.events.singleWhere(
        (event) => event.type == LedgerEventType.assignPut,
      );
      expect(assignment.accountId, tfsaAccountId);
      expect(assignment.ticker, 'LCID');
      expect(assignment.optionId, 'lcid-put');
      expect(assignment.currency, Currency.usd);
    },
  );

  testWidgets(
    'close-out actions list past-expiry options and explain an empty selector',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        InvestmentTrackerApp(store: MemoryLedgerStore(_expiredOptionLedger())),
      );
      await tester.pumpAndSettle();

      const actions = {
        'Put expired worthless': 'TFSA · LCID · Short put',
        'Buy to close put': 'TFSA · LCID · Short put',
        'Covered call assigned': 'Margin · CLEN · Covered call',
        'Covered call expired worthless': 'Margin · CLEN · Covered call',
        'Sell call': 'RRSP · LONG · Long call',
        'Long call expired': 'RRSP · LONG · Long call',
        'Sell put': 'RRSP · LONG · Long put',
        'Long put expired': 'RRSP · LONG · Long put',
      };

      for (final entry in actions.entries) {
        await tester.tap(find.text('+ Add trade'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buy stock'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(entry.key).last);
        await tester.pumpAndSettle();
        final optionDropdown = find.ancestor(
          of: find.text('Select open option'),
          matching: find.byType(DropdownButtonFormField<String>),
        );
        await tester.ensureVisible(optionDropdown);
        await tester.pumpAndSettle();
        await tester.tap(optionDropdown);
        await tester.pumpAndSettle();
        expect(find.textContaining(entry.value), findsWidgets);
        await tester.tap(find.textContaining(entry.value).last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Cancel'));
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('RRSP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Add trade'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buy stock'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Put assigned').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('No open short put in RRSP.'));
      expect(find.text('No open short put in RRSP.'), findsOneWidget);
      expect(find.text('Select open option'), findsNothing);
    },
  );

  testWidgets(
    'cash cards open a statement whose ending balance matches the card',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        InvestmentTrackerApp(store: MemoryLedgerStore(sampleLedger())),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Margin').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('summary-cash-usd')));
      await tester.pumpAndSettle();

      expect(find.text('Cash'), findsWidgets);
      expect(find.text('Margin · USD statement, oldest first'), findsOneWidget);
      expect(find.byKey(const Key('cash-ending-balance')), findsOneWidget);
      expect(find.text(r'$740.00 USD'), findsWidgets);
      expect(find.text('Bought NSHM 100 sh @ \$18.00'), findsOneWidget);
      expect(find.text('Sold call NSHM 1 × \$20.00 @ \$0.40'), findsOneWidget);
      expect(find.text('Account'), findsNothing);

      await tester.tap(find.byKey(const Key('cash-currency-cad')));
      await tester.pumpAndSettle();
      expect(find.text('Margin · CAD statement, oldest first'), findsOneWidget);
      expect(find.text(r'$2,281.00 CAD'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Assigned RVRB 200 sh @ \$5.00'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Assigned RVRB 200 sh @ \$5.00'), findsOneWidget);
      expect(find.text('Sold put RVRB 2 × \$5.00 @ \$0.38'), findsOneWidget);

      await tester.tap(find.text('All accounts'));
      await tester.pumpAndSettle();
      expect(
        find.text('All accounts · CAD statement, oldest first'),
        findsOneWidget,
      );
      expect(find.text('Account'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Transfer to TFSA'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Transfer to TFSA'), findsOneWidget);
      expect(find.text('Transfer from Margin'), findsOneWidget);
      expect(find.text(r'$8,251.00 CAD'), findsWidgets);

      await tester.tap(find.byKey(const Key('cash-currency-usd')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Bought NSHM 100 sh @ \$18.00'),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Bought NSHM 100 sh @ \$18.00'));
      await tester.pumpAndSettle();
      expect(find.text('Trade history'), findsOneWidget);
      expect(find.text('Northshore Mining'), findsWidgets);

      await tester.tap(find.byKey(const Key('tab-cash')));
      await tester.pumpAndSettle();
      expect(
        find.text('All accounts · USD statement, oldest first'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('tab-portfolio')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('portfolio-cash-cad')));
      await tester.pumpAndSettle();
      expect(
        find.text('All accounts · CAD statement, oldest first'),
        findsOneWidget,
      );
      expect(find.text(r'$8,251.00 CAD'), findsWidgets);
    },
  );

  testWidgets('stock detail stays available and remembers the last stock', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      InvestmentTrackerApp(
        key: const Key('empty-ledger'),
        store: MemoryLedgerStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('No stocks to show yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsNothing);
    expect(
      find.text('Open positions · click a stock to see its trades'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      InvestmentTrackerApp(
        key: const Key('sample-ledger'),
        store: MemoryLedgerStore(sampleLedger()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('No stocks to show yet'), findsNothing);
    await tester.tap(find.byKey(const Key('tab-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsOneWidget);
    expect(
      find.text(
        '50 shares held · covered calls written against this position · Margin · CAD',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Northshore Mining').first);
    await tester.pumpAndSettle();
    expect(
      find.text(
        '100 shares held · covered calls written against this position · Margin · USD',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('tab-portfolio')));
    await tester.pumpAndSettle();
    expect(
      find.text('Open positions · click a stock to see its trades'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('tab-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsOneWidget);
    expect(
      find.text(
        '100 shares held · covered calls written against this position · Margin · USD',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('All open positions'));
    await tester.pumpAndSettle();
    expect(
      find.text('Open positions · click a stock to see its trades'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('tab-cash')));
    await tester.pumpAndSettle();
    expect(
      find.text('All accounts · CAD statement, oldest first'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('tab-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsOneWidget);
    expect(
      find.text(
        '100 shares held · covered calls written against this position · Margin · USD',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('TFSA').first);
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsOneWidget);
    expect(
      find.text(
        '50 shares held · covered calls written against this position · TFSA · CAD',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '100 shares held · covered calls written against this position · Margin · USD',
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('tab-portfolio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-stock')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '50 shares held · covered calls written against this position · TFSA · CAD',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('All accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Trade history'), findsOneWidget);
    expect(
      find.text(
        '100 shares held · covered calls written against this position · Margin · USD',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'portfolio and net deposits cards open their views and match the card',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        InvestmentTrackerApp(store: MemoryLedgerStore(sampleLedger())),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Northshore Mining').first);
      await tester.pumpAndSettle();
      expect(find.text('Trade history'), findsOneWidget);

      await tester.tap(find.byKey(const Key('summary-portfolio-value')));
      await tester.pumpAndSettle();
      expect(
        find.text('Open positions · click a stock to see its trades'),
        findsOneWidget,
      );

      await tester.tap(find.text('Margin').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('summary-deposits-cad')));
      await tester.pumpAndSettle();
      expect(find.text('Margin · CAD statement, oldest first'), findsOneWidget);
      expect(find.byKey(const Key('deposits-ending-balance')), findsOneWidget);
      expect(find.text(r'$6,000.00 CAD'), findsWidgets);
      expect(find.text('Deposit'), findsWidgets);
      expect(find.text('Transfer to TFSA'), findsOneWidget);
      expect(find.text('Bought MRDG 100 sh @ \$5.00'), findsNothing);
      expect(find.text('Account'), findsNothing);

      await tester.tap(find.byKey(const Key('deposits-currency-usd')));
      await tester.pumpAndSettle();
      expect(find.text('Margin · USD statement, oldest first'), findsOneWidget);
      expect(find.text(r'$2,500.00 USD'), findsWidgets);

      await tester.tap(find.text('All accounts'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('deposits-currency-cad')));
      await tester.pumpAndSettle();
      expect(
        find.text('All accounts · CAD statement, oldest first'),
        findsOneWidget,
      );
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Transfer to TFSA'), findsNothing);
      expect(find.text('Transfer from Margin'), findsNothing);
      expect(find.text(r'$12,500.00 CAD'), findsWidgets);

      await tester.tap(find.byKey(const Key('summary-deposits-usd')));
      await tester.pumpAndSettle();
      expect(
        find.text('All accounts · USD statement, oldest first'),
        findsOneWidget,
      );
      expect(find.text(r'$2,500.00 USD'), findsWidgets);

      await tester.tap(find.byKey(const Key('tab-deposits')));
      await tester.pumpAndSettle();
      expect(find.text('Deposits'), findsWidgets);
    },
  );

  testWidgets('portfolio summary cards share one height', (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      InvestmentTrackerApp(store: MemoryLedgerStore(sampleLedger())),
    );
    await tester.pumpAndSettle();

    final open = tester.getSize(find.byKey(const Key('portfolio-card-open')));
    final acb = tester.getSize(find.byKey(const Key('portfolio-card-acb')));
    final premiums = tester.getSize(
      find.byKey(const Key('portfolio-card-premiums')),
    );
    final cash = tester.getSize(find.byKey(const Key('portfolio-card-cash')));
    expect(open.height, acb.height);
    expect(premiums.height, acb.height);
    expect(cash.height, acb.height);
    expect(open.height, greaterThan(acb.height - 1));

    final openCaption = tester.getBottomLeft(find.text('610 shares in total'));
    final acbCaption = tester.getBottomLeft(
      find.text('Open positions, per currency'),
    );
    expect(openCaption.dy, closeTo(acbCaption.dy, 1));

    await tester.tap(find.text('Northshore Mining').first);
    await tester.pumpAndSettle();
    final shares = tester.getSize(find.byKey(const Key('stock-card-shares')));
    final stockAcb = tester.getSize(find.byKey(const Key('stock-card-acb')));
    final totalAcb = tester.getSize(
      find.byKey(const Key('stock-card-total-acb')),
    );
    final pnl = tester.getSize(find.byKey(const Key('stock-card-pnl')));
    expect(shares.height, stockAcb.height);
    expect(totalAcb.height, stockAcb.height);
    expect(pnl.height, stockAcb.height);
  });
}

Ledger _expiredOptionLedger() {
  return Ledger(
    accounts: const [
      Account(id: marginAccountId, name: 'Margin'),
      Account(id: tfsaAccountId, name: 'TFSA'),
      Account(id: rspAccountId, name: 'RRSP'),
    ],
    events: [
      LedgerEvent(
        id: 'tfsa-dep',
        type: LedgerEventType.deposit,
        date: DateTime(2026, 7, 27),
        createdAt: DateTime.utc(2026, 7, 27),
        accountId: tfsaAccountId,
        currency: Currency.usd,
        amount: 2000,
      ),
      LedgerEvent(
        id: 'lcid-put',
        type: LedgerEventType.sellPut,
        date: DateTime(2026, 8, 19),
        createdAt: DateTime.utc(2026, 8, 19),
        accountId: tfsaAccountId,
        ticker: 'LCID',
        name: 'Lucid Group',
        currency: Currency.usd,
        contracts: 2,
        pricePerShare: 0.38,
        strike: 5,
        expiry: DateTime(2026, 10, 2),
      ),
      LedgerEvent(
        id: 'm-dep',
        type: LedgerEventType.deposit,
        date: DateTime(2026, 1, 2),
        createdAt: DateTime.utc(2026, 1, 2),
        accountId: marginAccountId,
        amount: 2000,
      ),
      LedgerEvent(
        id: 'clen-buy',
        type: LedgerEventType.buyStock,
        date: DateTime(2026, 3, 5),
        createdAt: DateTime.utc(2026, 3, 5),
        accountId: marginAccountId,
        ticker: 'CLEN',
        name: 'Cedar Lane Energy',
        shares: 50,
        pricePerShare: 12,
      ),
      LedgerEvent(
        id: 'clen-call',
        type: LedgerEventType.sellCoveredCall,
        date: DateTime(2026, 4, 20),
        createdAt: DateTime.utc(2026, 4, 20),
        accountId: marginAccountId,
        ticker: 'CLEN',
        name: 'Cedar Lane Energy',
        contracts: 1,
        sharesPerContract: 50,
        pricePerShare: 0.40,
        strike: 13,
        expiry: DateTime(2026, 7, 17),
      ),
      LedgerEvent(
        id: 'rsp-dep',
        type: LedgerEventType.deposit,
        date: DateTime(2026, 1, 9),
        createdAt: DateTime.utc(2026, 1, 9),
        accountId: rspAccountId,
        currency: Currency.usd,
        amount: 2000,
      ),
      LedgerEvent(
        id: 'long-call',
        type: LedgerEventType.buyCall,
        date: DateTime(2026, 5, 1),
        createdAt: DateTime.utc(2026, 5, 1),
        accountId: rspAccountId,
        ticker: 'LONG',
        name: 'Long Co',
        currency: Currency.usd,
        contracts: 1,
        pricePerShare: 0.50,
        strike: 10,
        expiry: DateTime(2026, 8, 21),
      ),
      LedgerEvent(
        id: 'long-put',
        type: LedgerEventType.buyPut,
        date: DateTime(2026, 5, 2),
        createdAt: DateTime.utc(2026, 5, 2),
        accountId: rspAccountId,
        ticker: 'LONG',
        name: 'Long Co',
        currency: Currency.usd,
        contracts: 1,
        pricePerShare: 0.40,
        strike: 8,
        expiry: DateTime(2026, 8, 21),
      ),
    ],
  );
}
