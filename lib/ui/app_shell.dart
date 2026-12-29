import 'package:flutter/material.dart';

import '../storage/ledger_store.dart';
import '../storage/pricer_store.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'pricer_screen.dart';

enum AppTab { tracker, pricer }

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.store,
    required this.pricerStore,
    this.clock,
  });

  final LedgerStore store;
  final PricerStore pricerStore;
  final DateTime Function()? clock;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppTab _tab = AppTab.tracker;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _TopTabs(
            tab: _tab,
            onSelect: (tab) => setState(() => _tab = tab),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab == AppTab.tracker ? 0 : 1,
              children: [
                HomeScreen(store: widget.store),
                PricerScreen(
                  store: widget.pricerStore,
                  clock: widget.clock,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTabs extends StatelessWidget {
  const _TopTabs({required this.tab, required this.onSelect});

  final AppTab tab;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          _TabButton(
            key: const Key('tab-tracker'),
            label: 'Tracker',
            selected: tab == AppTab.tracker,
            onTap: () => onSelect(AppTab.tracker),
          ),
          const SizedBox(width: 8),
          _TabButton(
            key: const Key('tab-pricer'),
            label: 'Premium Pricer',
            selected: tab == AppTab.pricer,
            onTap: () => onSelect(AppTab.pricer),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.white : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.white : AppColors.muted,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
