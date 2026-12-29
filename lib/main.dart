import 'package:flutter/material.dart';

import 'storage/ledger_store.dart';
import 'storage/pricer_store.dart';
import 'theme.dart';
import 'ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await FileLedgerStore.open();
  final pricerStore = await FilePricerStore.open();
  runApp(InvestmentTrackerApp(store: store, pricerStore: pricerStore));
}

class InvestmentTrackerApp extends StatefulWidget {
  const InvestmentTrackerApp({
    super.key,
    required this.store,
    this.pricerStore,
    this.clock,
  });

  final LedgerStore store;
  final PricerStore? pricerStore;
  final DateTime Function()? clock;

  @override
  State<InvestmentTrackerApp> createState() => _InvestmentTrackerAppState();
}

class _InvestmentTrackerAppState extends State<InvestmentTrackerApp> {
  late final PricerStore _pricerStore =
      widget.pricerStore ?? MemoryPricerStore();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Investment Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(
        store: widget.store,
        pricerStore: _pricerStore,
        clock: widget.clock,
      ),
    );
  }
}
