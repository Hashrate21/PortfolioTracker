import 'package:flutter/material.dart';

import '../accounting/engine.dart';
import '../accounting/money.dart';
import '../models/ledger.dart';
import '../storage/ledger_store.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final LedgerStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _MainView { portfolio, cash, deposits, stock }

class _HomeScreenState extends State<HomeScreen> {
  Ledger _ledger = Ledger();
  PortfolioSnapshot? _snapshot;
  String? _selectedAccountId;
  String? _selectedPositionKey;
  final Map<String, String> _lastPositionByAccount = {};
  _MainView _view = _MainView.portfolio;
  Currency _cashCurrency = Currency.cad;
  Currency _depositCurrency = Currency.cad;
  String? _loadError;
  bool _loading = true;

  String get _defaultAccountId => _selectedAccountId ?? marginAccountId;

  String get _accountSelectionKey => _selectedAccountId ?? '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final ledger = await widget.store.load();
      final snapshot = computePortfolio(ledger, accountId: _selectedAccountId);
      if (!mounted) return;
      setState(() {
        _ledger = ledger;
        _snapshot = snapshot;
        _loadError = null;
        _loading = false;
        if (_selectedAccountId != null &&
            ledger.account(_selectedAccountId!) == null) {
          _selectedAccountId = null;
        }
        _syncStockSelection(snapshot);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _commit(Ledger next) async {
    try {
      computePortfolio(next);
      final snapshot = computePortfolio(next, accountId: _selectedAccountId);
      await widget.store.save(next);
      if (!mounted) return;
      setState(() {
        _ledger = next;
        _snapshot = snapshot;
        if (_selectedAccountId != null &&
            next.account(_selectedAccountId!) == null) {
          _selectedAccountId = null;
        }
        _syncStockSelection(snapshot);
      });
    } on LedgerException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError(error.toString());
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addTrade() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final selected = _selectedPositionKey == null
        ? null
        : snapshot.positionByKey(_selectedPositionKey!);
    final event = await showTradeDialog(
      context,
      ledger: _ledger,
      snapshot: snapshot,
      ticker: selected?.ticker,
      accountId: selected?.accountId ?? _defaultAccountId,
      allAccounts: _selectedAccountId == null,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _addCash(LedgerEventType type) async {
    final event = await showCashDialog(
      context,
      type: type,
      accounts: _ledger.accounts,
      accountId: _defaultAccountId,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _convert() async {
    final event = await showConvertDialog(
      context,
      accounts: _ledger.accounts,
      accountId: _defaultAccountId,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _transfer() async {
    final event = await showTransferDialog(
      context,
      accounts: _ledger.accounts,
      accountId: _defaultAccountId,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _interest() async {
    final event = await showInterestDialog(
      context,
      accounts: _ledger.accounts,
      accountId: _defaultAccountId,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _income() async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final selected = _selectedPositionKey == null
        ? null
        : snapshot.positionByKey(_selectedPositionKey!);
    final event = await showIncomeDialog(
      context,
      ledger: _ledger,
      accounts: _ledger.accounts,
      accountId: selected?.accountId ?? _defaultAccountId,
      ticker: selected?.ticker,
    );
    if (event == null) return;
    await _commit(_ledger.copyWithEvent(event));
  }

  Future<void> _editEvent(String id) async {
    LedgerEvent? existing;
    for (final event in _ledger.events) {
      if (event.id == id) existing = event;
    }
    if (existing == null) return;
    final LedgerEvent? updated;
    if (existing.isCashMovement) {
      updated = await showCashMovementEditor(
        context,
        event: existing,
        accounts: _ledger.accounts,
        ledger: _ledger,
      );
    } else {
      final snapshot = computePortfolio(_ledger, accountId: existing.accountId);
      updated = await showTradeDialog(
        context,
        ledger: _ledger.withoutEvent(existing.id),
        snapshot: snapshot,
        existing: existing,
        accountId: existing.accountId,
        allAccounts: false,
      );
    }
    if (updated == null) return;
    await _commit(_ledger.replaceEvent(updated));
  }

  Future<void> _manageAccounts() async {
    final next = await showAccountsDialog(context, ledger: _ledger);
    if (next == null) return;
    await _commit(next);
  }

  void _openCash(Currency currency) {
    setState(() {
      _view = _MainView.cash;
      _cashCurrency = currency;
    });
  }

  void _openDeposits(Currency currency) {
    setState(() {
      _view = _MainView.deposits;
      _depositCurrency = currency;
    });
  }

  void _openPortfolio() {
    setState(() {
      _view = _MainView.portfolio;
      _selectedPositionKey = null;
    });
  }

  void _openPosition(String key) {
    setState(() {
      _selectedPositionKey = key;
      _lastPositionByAccount[_accountSelectionKey] = key;
      _view = _MainView.stock;
    });
  }

  void _openStockDetail() {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final key = _stockDetailKey(snapshot);
    if (key == null) return;
    _openPosition(key);
  }

  String? _stockDetailKey(PortfolioSnapshot snapshot) {
    final remembered = _lastPositionByAccount[_accountSelectionKey];
    if (remembered != null && snapshot.positionByKey(remembered) != null) {
      return remembered;
    }
    if (snapshot.sidebarHoldings.isNotEmpty) {
      return snapshot.sidebarHoldings.first.key;
    }
    if (snapshot.pastPositions.isNotEmpty) {
      return snapshot.pastPositions.first.key;
    }
    return null;
  }

  void _syncStockSelection(PortfolioSnapshot snapshot) {
    final remembered = _lastPositionByAccount[_accountSelectionKey];
    if (remembered != null && snapshot.positionByKey(remembered) == null) {
      _lastPositionByAccount.remove(_accountSelectionKey);
    }
    if (_view != _MainView.stock) {
      if (_selectedPositionKey != null &&
          snapshot.positionByKey(_selectedPositionKey!) == null) {
        _selectedPositionKey = null;
      }
      return;
    }
    final key = _stockDetailKey(snapshot);
    if (key == null) {
      _selectedPositionKey = null;
      _view = _MainView.portfolio;
      return;
    }
    _selectedPositionKey = key;
    _lastPositionByAccount[_accountSelectionKey] = key;
  }

  Future<void> _selectAccount(String? accountId) async {
    setState(() {
      _selectedAccountId = accountId;
    });
    try {
      final snapshot = computePortfolio(_ledger, accountId: accountId);
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _syncStockSelection(snapshot);
      });
    } on LedgerException catch (error) {
      _showError(error.message);
    }
  }

  Future<void> _deleteEvent(String id) async {
    await _commit(_ledger.withoutEvent(id));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      return Scaffold(
        body: Center(
          child: Text(
            'Could not load the ledger.\n$_loadError',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final snapshot = _snapshot!;
    final selected = _selectedPositionKey == null
        ? null
        : snapshot.positionByKey(_selectedPositionKey!);
    final stockDetailKey = _stockDetailKey(snapshot);
    final canOpenStock = stockDetailKey != null;

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          children: [
            _Header(
              onAddTrade: _addTrade,
              onDeposit: () => _addCash(LedgerEventType.deposit),
              onWithdrawal: () => _addCash(LedgerEventType.withdrawal),
              onConvert: _convert,
              onTransfer: _transfer,
              onInterest: _interest,
              onIncome: _income,
            ),
            const SizedBox(height: 12),
            _AccountBar(
              accounts: _ledger.accounts,
              selectedAccountId: _selectedAccountId,
              onSelect: _selectAccount,
              onManage: _manageAccounts,
            ),
            const SizedBox(height: 12),
            _SummaryRow(
              snapshot: snapshot,
              onCashTap: _openCash,
              onPortfolioTap: _openPortfolio,
              onDepositsTap: _openDeposits,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 320,
                    child: _Sidebar(
                      snapshot: snapshot,
                      selectedKey: _view == _MainView.stock
                          ? _selectedPositionKey
                          : null,
                      portfolioSelected: _view == _MainView.portfolio,
                      onSelectPortfolio: _openPortfolio,
                      onSelectPosition: _openPosition,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _view == _MainView.cash
                        ? _CashView(
                            ledger: _ledger,
                            snapshot: snapshot,
                            currency: _cashCurrency,
                            canOpenStock: canOpenStock,
                            onCurrency: (currency) =>
                                setState(() => _cashCurrency = currency),
                            onOpenPortfolio: _openPortfolio,
                            onOpenDeposits: () =>
                                _openDeposits(_depositCurrency),
                            onOpenStock: canOpenStock ? _openStockDetail : null,
                            onOpenPosition: _openPosition,
                            onDelete: _deleteEvent,
                            onEdit: _editEvent,
                          )
                        : _view == _MainView.deposits
                        ? _DepositsView(
                            ledger: _ledger,
                            snapshot: snapshot,
                            currency: _depositCurrency,
                            canOpenStock: canOpenStock,
                            onCurrency: (currency) =>
                                setState(() => _depositCurrency = currency),
                            onOpenPortfolio: _openPortfolio,
                            onOpenCash: () => _openCash(_cashCurrency),
                            onOpenStock: canOpenStock ? _openStockDetail : null,
                            onDelete: _deleteEvent,
                            onEdit: _editEvent,
                          )
                        : selected == null || _view != _MainView.stock
                        ? _PortfolioView(
                            snapshot: snapshot,
                            canOpenStock: canOpenStock,
                            onOpenPosition: _openPosition,
                            onOpenCash: _openCash,
                            onOpenDeposits: () =>
                                _openDeposits(_depositCurrency),
                            onOpenPortfolio: _openPortfolio,
                            onOpenStock: canOpenStock ? _openStockDetail : null,
                          )
                        : _StockDetailView(
                            position: selected,
                            onDelete: _deleteEvent,
                            onEdit: _editEvent,
                            onOpenPortfolio: _openPortfolio,
                            onOpenCash: () => _openCash(selected.currency),
                            onOpenDeposits: () =>
                                _openDeposits(selected.currency),
                            onOpenStock: () => _openPosition(selected.key),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onAddTrade,
    required this.onDeposit,
    required this.onWithdrawal,
    required this.onConvert,
    required this.onTransfer,
    required this.onInterest,
    required this.onIncome,
  });

  final VoidCallback onAddTrade;
  final VoidCallback onDeposit;
  final VoidCallback onWithdrawal;
  final VoidCallback onConvert;
  final VoidCallback onTransfer;
  final VoidCallback onInterest;
  final VoidCallback onIncome;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppColors.white,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Investment Tracker',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const Spacer(),
        PrimaryButton(label: '+ Add trade', onPressed: onAddTrade),
        const ActionGroupDivider(),
        GhostButton(
          label: 'Deposit',
          onPressed: onDeposit,
          accent: AppColors.gain,
        ),
        const SizedBox(width: 8),
        GhostButton(
          label: 'Income',
          onPressed: onIncome,
          accent: AppColors.gain,
        ),
        const ActionGroupDivider(),
        GhostButton(
          label: 'Withdrawal',
          onPressed: onWithdrawal,
          accent: AppColors.outflow,
        ),
        const SizedBox(width: 8),
        GhostButton(
          label: 'Interest',
          onPressed: onInterest,
          accent: AppColors.outflow,
        ),
        const ActionGroupDivider(),
        GhostButton(label: 'Convert', onPressed: onConvert),
        const SizedBox(width: 8),
        GhostButton(label: 'Transfer', onPressed: onTransfer),
      ],
    );
  }
}

class _AccountBar extends StatelessWidget {
  const _AccountBar({
    required this.accounts,
    required this.selectedAccountId,
    required this.onSelect,
    required this.onManage,
  });

  final List<Account> accounts;
  final String? selectedAccountId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _AccountChip(
                  label: 'All accounts',
                  selected: selectedAccountId == null,
                  onTap: () => onSelect(null),
                ),
                for (final account in accounts) ...[
                  const SizedBox(width: 8),
                  _AccountChip(
                    label: account.name,
                    selected: selectedAccountId == account.id,
                    onTap: () => onSelect(account.id),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GhostButton(label: 'Accounts', onPressed: onManage),
      ],
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.cardAlt : AppColors.card,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.white : AppColors.border,
            ),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.snapshot,
    required this.onCashTap,
    required this.onPortfolioTap,
    required this.onDepositsTap,
  });

  final PortfolioSnapshot snapshot;
  final ValueChanged<Currency> onCashTap;
  final VoidCallback onPortfolioTap;
  final ValueChanged<Currency> onDepositsTap;

  @override
  Widget build(BuildContext context) {
    return MetricCardRow(
      children: [
        MetricCard(
          label: 'Cash balance',
          value: formatMoney(snapshot.cad.cash, currency: Currency.cad),
          secondaryValue: formatMoney(
            snapshot.usd.cash,
            currency: Currency.usd,
          ),
          caption: 'CAD and USD kept separately',
          onTap: () => onCashTap(Currency.cad),
          onValueTap: () => onCashTap(Currency.cad),
          onSecondaryTap: () => onCashTap(Currency.usd),
          valueKey: const Key('summary-cash-cad'),
          secondaryKey: const Key('summary-cash-usd'),
        ),
        MetricCard(
          label: 'Portfolio value',
          value: formatMoney(
            snapshot.cad.portfolioValue,
            currency: Currency.cad,
          ),
          secondaryValue: formatMoney(
            snapshot.usd.portfolioValue,
            currency: Currency.usd,
          ),
          caption: 'Cash + ACB + premiums, per currency',
          onTap: onPortfolioTap,
          valueKey: const Key('summary-portfolio-value'),
        ),
        MetricCard(
          label: 'Net deposits',
          value: formatMoney(snapshot.cad.netDeposits, currency: Currency.cad),
          secondaryValue: formatMoney(
            snapshot.usd.netDeposits,
            currency: Currency.usd,
          ),
          caption: 'Deposits minus withdrawals, per currency',
          onTap: () => onDepositsTap(Currency.cad),
          onValueTap: () => onDepositsTap(Currency.cad),
          onSecondaryTap: () => onDepositsTap(Currency.usd),
          valueKey: const Key('summary-deposits-cad'),
          secondaryKey: const Key('summary-deposits-usd'),
        ),
        MetricCard(
          label: 'Total gain / loss',
          value: formatMoney(
            snapshot.cad.gainLoss,
            signed: true,
            currency: Currency.cad,
          ),
          secondaryValue: formatMoney(
            snapshot.usd.gainLoss,
            signed: true,
            currency: Currency.usd,
          ),
          caption: 'Conversions are not a gain or loss',
          valueColor: pnlColor(snapshot.cad.gainLoss),
          secondaryColor: pnlColor(snapshot.usd.gainLoss),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.snapshot,
    required this.selectedKey,
    required this.portfolioSelected,
    required this.onSelectPortfolio,
    required this.onSelectPosition,
  });

  final PortfolioSnapshot snapshot;
  final String? selectedKey;
  final bool portfolioSelected;
  final VoidCallback onSelectPortfolio;
  final ValueChanged<String> onSelectPosition;

  @override
  Widget build(BuildContext context) {
    final holdings = snapshot.sidebarHoldings;
    final past = snapshot.pastPositions;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                const Text(
                  'Stocks',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Text(
                  '${snapshot.positions.length} total',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SidebarTile(
            title: 'Portfolio',
            subtitle: 'All open positions',
            trailing: '${snapshot.openHoldings.length} open',
            selected: portfolioSelected,
            onTap: onSelectPortfolio,
          ),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: SectionLabel('HOLDINGS'),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              children: [
                if (holdings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'No open positions',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                for (final position in holdings)
                  _SidebarTile(
                    title: position.name,
                    subtitle: _holdingSubtitle(position),
                    trailing: position.shares > 0
                        ? formatMoney(
                            position.acbPerShare,
                            currency: position.currency,
                          )
                        : 'Option',
                    trailingCaption: position.shares > 0
                        ? 'ACB ${currencyCode(position.currency)}'
                        : 'No shares',
                    selected: selectedKey == position.key,
                    onTap: () => onSelectPosition(position.key),
                  ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: SectionLabel('PAST POSITIONS'),
                ),
                const SizedBox(height: 6),
                if (past.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'No closed stocks',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                for (final position in past)
                  _SidebarTile(
                    title: position.name,
                    subtitle: position.boughtOn == null
                        ? '${position.ticker} · income${snapshot.isAllAccounts ? ' · ${position.accountName}' : ''}'
                        : '${position.ticker} · sold ${position.closedOn == null ? '' : formatMonthYear(position.closedOn!)}${snapshot.isAllAccounts ? ' · ${position.accountName}' : ''}',
                    trailing: formatMoney(
                      position.profitLoss,
                      signed: true,
                      currency: position.currency,
                    ),
                    trailingCaption: 'profit / loss',
                    trailingColor: pnlColor(position.profitLoss),
                    selected: selectedKey == position.key,
                    onTap: () => onSelectPosition(position.key),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _holdingSubtitle(PositionSnapshot position) {
    final account = snapshot.isAllAccounts ? ' · ${position.accountName}' : '';
    if (position.shares > 0) {
      final call = position.hasOpenCoveredCall ? ' · call open' : '';
      return '${position.ticker} · ${formatShares(position.shares)} shares$call$account';
    }
    if (position.hasOpenShortPut) {
      return '${position.ticker} · put open$account';
    }
    return '${position.ticker} · option open$account';
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.selected,
    required this.onTap,
    this.trailingCaption,
    this.trailingColor,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final String? trailingCaption;
  final Color? trailingColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? AppColors.cardAlt : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      trailing,
                      style: TextStyle(
                        color: trailingColor ?? AppColors.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (trailingCaption != null)
                      Text(
                        trailingCaption!,
                        style: const TextStyle(
                          color: AppColors.faint,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PortfolioView extends StatelessWidget {
  const _PortfolioView({
    required this.snapshot,
    required this.canOpenStock,
    required this.onOpenPosition,
    required this.onOpenCash,
    required this.onOpenDeposits,
    required this.onOpenPortfolio,
    required this.onOpenStock,
  });

  final PortfolioSnapshot snapshot;
  final bool canOpenStock;
  final ValueChanged<String> onOpenPosition;
  final ValueChanged<Currency> onOpenCash;
  final VoidCallback onOpenDeposits;
  final VoidCallback onOpenPortfolio;
  final VoidCallback? onOpenStock;

  @override
  Widget build(BuildContext context) {
    final holdings = snapshot.openHoldings;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Portfolio',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 4),
              Text(
                'Open positions · click a stock to see its trades',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: _ViewSwitcher(
              view: _MainView.portfolio,
              canOpenStock: canOpenStock,
              onOpenPortfolio: onOpenPortfolio,
              onOpenCash: () => onOpenCash(Currency.cad),
              onOpenDeposits: onOpenDeposits,
              onOpenStock: onOpenStock,
            ),
          ),
          const SizedBox(height: 16),
          MetricCardRow(
            children: [
              MetricCard(
                key: const Key('portfolio-card-open'),
                label: 'Open positions',
                value: '${holdings.length}',
                caption: '${formatShares(snapshot.sharesHeld)} shares in total',
              ),
              MetricCard(
                key: const Key('portfolio-card-acb'),
                label: 'Total adjusted cost base',
                value: formatMoney(
                  snapshot.cad.openAcb,
                  currency: Currency.cad,
                ),
                secondaryValue: formatMoney(
                  snapshot.usd.openAcb,
                  currency: Currency.usd,
                ),
                caption: 'Open positions, per currency',
              ),
              MetricCard(
                key: const Key('portfolio-card-premiums'),
                label: 'Option premiums',
                value: formatMoney(
                  snapshot.cad.premiumAddback,
                  currency: Currency.cad,
                ),
                secondaryValue: formatMoney(
                  snapshot.usd.premiumAddback,
                  currency: Currency.usd,
                ),
                caption: 'On shares still held',
              ),
              MetricCard(
                key: const Key('portfolio-card-cash'),
                label: 'Cash balance',
                value: formatMoney(snapshot.cad.cash, currency: Currency.cad),
                secondaryValue: formatMoney(
                  snapshot.usd.cash,
                  currency: Currency.usd,
                ),
                caption: 'Not invested in shares',
                onTap: () => onOpenCash(Currency.cad),
                onValueTap: () => onOpenCash(Currency.cad),
                onSecondaryTap: () => onOpenCash(Currency.usd),
                valueKey: const Key('portfolio-cash-cad'),
                secondaryKey: const Key('portfolio-cash-usd'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView(
              children: [
                Row(
                  children: [
                    const Text(
                      'Open positions',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      'Past positions are listed on the left',
                      style: TextStyle(color: AppColors.faint, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (holdings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Add a deposit, then record a stock purchase to start the portfolio.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  )
                else
                  _HoldingsTable(
                    holdings: holdings,
                    snapshot: snapshot,
                    onOpenPosition: onOpenPosition,
                  ),
                const SizedBox(height: 12),
                const Text(
                  'How portfolio value is made up',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const _BreakdownHeader(),
                _BreakdownRow(
                  label: 'Cash balance',
                  cad: snapshot.cad.cash,
                  usd: snapshot.usd.cash,
                ),
                _BreakdownRow(
                  label: 'Total adjusted cost base of open positions',
                  cad: snapshot.cad.openAcb,
                  usd: snapshot.usd.openAcb,
                ),
                _BreakdownRow(
                  label: 'Option premiums on shares still held',
                  cad: snapshot.cad.premiumAddback,
                  usd: snapshot.usd.premiumAddback,
                ),
                if (snapshot.cad.longOptionCost != 0 ||
                    snapshot.usd.longOptionCost != 0)
                  _BreakdownRow(
                    label: 'Long options held at cost',
                    cad: snapshot.cad.longOptionCost,
                    usd: snapshot.usd.longOptionCost,
                  ),
                _BreakdownRow(
                  label: 'Portfolio value',
                  cad: snapshot.cad.portfolioValue,
                  usd: snapshot.usd.portfolioValue,
                  emphasize: true,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Option premiums (from puts that were assigned and covered calls) lower ACB, so they are added back once while you hold the shares, and the add-back stops when shares are sold or called away. The per-stock split is in the open positions table.',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewSwitcher extends StatelessWidget {
  const _ViewSwitcher({
    required this.view,
    required this.canOpenStock,
    required this.onOpenPortfolio,
    required this.onOpenCash,
    required this.onOpenDeposits,
    required this.onOpenStock,
  });

  final _MainView view;
  final bool canOpenStock;
  final VoidCallback onOpenPortfolio;
  final VoidCallback onOpenCash;
  final VoidCallback onOpenDeposits;
  final VoidCallback? onOpenStock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _TabChip(
            key: const Key('tab-portfolio'),
            label: 'Portfolio',
            selected: view == _MainView.portfolio,
            onTap: onOpenPortfolio,
          ),
          _TabChip(
            key: const Key('tab-cash'),
            label: 'Cash',
            selected: view == _MainView.cash,
            onTap: onOpenCash,
          ),
          _TabChip(
            key: const Key('tab-deposits'),
            label: 'Deposits',
            selected: view == _MainView.deposits,
            onTap: onOpenDeposits,
          ),
          _TabChip(
            key: const Key('tab-stock'),
            label: 'Stock detail',
            selected: view == _MainView.stock,
            onTap: canOpenStock ? onOpenStock : null,
            tooltip: canOpenStock ? null : 'No stocks to show yet',
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.tooltip,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final chip = Material(
      color: selected ? AppColors.cardAlt : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? AppColors.text
                  : onTap == null
                  ? AppColors.faint
                  : AppColors.muted,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
    if (tooltip == null) return chip;
    return Tooltip(message: tooltip!, child: chip);
  }
}

class _CashView extends StatelessWidget {
  const _CashView({
    required this.ledger,
    required this.snapshot,
    required this.currency,
    required this.canOpenStock,
    required this.onCurrency,
    required this.onOpenPortfolio,
    required this.onOpenDeposits,
    required this.onOpenStock,
    required this.onOpenPosition,
    required this.onDelete,
    required this.onEdit,
  });

  final Ledger ledger;
  final PortfolioSnapshot snapshot;
  final Currency currency;
  final bool canOpenStock;
  final ValueChanged<Currency> onCurrency;
  final VoidCallback onOpenPortfolio;
  final VoidCallback onOpenDeposits;
  final VoidCallback? onOpenStock;
  final ValueChanged<String> onOpenPosition;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(String id) onEdit;

  @override
  Widget build(BuildContext context) {
    final statement = computeCashStatement(
      ledger,
      accountId: snapshot.accountId,
      currency: currency,
    );
    final accountLabel = snapshot.isAllAccounts
        ? 'All accounts'
        : snapshot.accounts
              .firstWhere(
                (account) => account.id == snapshot.accountId,
                orElse: () => const Account(id: '', name: 'Account'),
              )
              .name;
    final code = currencyCode(currency);
    final showAccount = snapshot.isAllAccounts;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cash',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '$accountLabel · $code statement, oldest first',
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: _ViewSwitcher(
              view: _MainView.cash,
              canOpenStock: canOpenStock,
              onOpenPortfolio: onOpenPortfolio,
              onOpenCash: () {},
              onOpenDeposits: onOpenDeposits,
              onOpenStock: onOpenStock,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _CurrencyToggle(currency: currency, onCurrency: onCurrency),
              const Spacer(),
              Text(
                formatMoney(statement.endingBalance, currency: currency),
                key: const Key('cash-ending-balance'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _TableHeader(
            cells: [
              const _HeaderCell('Date', flex: 2),
              if (showAccount) const _HeaderCell('Account', flex: 2),
              const _HeaderCell('Description', flex: 5),
              const _HeaderCell('In', flex: 2, align: TextAlign.right),
              const _HeaderCell('Out', flex: 2, align: TextAlign.right),
              const _HeaderCell('Balance', flex: 2, align: TextAlign.right),
              const _HeaderCell('', flex: 1),
            ],
          ),
          Expanded(
            child: statement.rows.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No cash movements in this currency yet.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  )
                : ListView.builder(
                    key: ValueKey('${snapshot.accountId}-$currency'),
                    itemCount: statement.rows.length,
                    itemBuilder: (context, index) {
                      final row = statement.rows[index];
                      final positionKey = row.linkedPositionKey;
                      final canJump =
                          positionKey != null &&
                          snapshot.positionByKey(positionKey) != null;
                      return InkWell(
                        onTap: canJump
                            ? () => onOpenPosition(positionKey)
                            : null,
                        child: _TableRow(
                          cells: [
                            _BodyCell(formatDate(row.date), flex: 2),
                            if (showAccount)
                              _BodyCell(row.accountName, flex: 2),
                            _BodyCell(row.description, flex: 5),
                            _BodyCell(
                              row.cashIn == 0
                                  ? '—'
                                  : formatMoney(row.cashIn, currency: currency),
                              flex: 2,
                              align: TextAlign.right,
                              color: row.cashIn == 0
                                  ? AppColors.faint
                                  : AppColors.gain,
                            ),
                            _BodyCell(
                              row.cashOut == 0
                                  ? '—'
                                  : formatMoney(
                                      row.cashOut,
                                      currency: currency,
                                    ),
                              flex: 2,
                              align: TextAlign.right,
                              color: row.cashOut == 0
                                  ? AppColors.faint
                                  : AppColors.outflow,
                            ),
                            _BodyCell(
                              formatMoney(row.balance, currency: currency),
                              flex: 2,
                              align: TextAlign.right,
                            ),
                            Expanded(
                              flex: 1,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: PopupMenuButton<String>(
                                  tooltip: 'Edit or delete',
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(
                                    Icons.more_horiz,
                                    size: 18,
                                    color: AppColors.faint,
                                  ),
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      onEdit(row.eventId);
                                    } else if (value == 'delete') {
                                      onDelete(row.eventId);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Edit'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          _TableRow(
            emphasize: true,
            cells: [
              const _BodyCell('Ending balance', flex: 2, emphasize: true),
              if (showAccount) const _BodyCell('', flex: 2, emphasize: true),
              _BodyCell('$code cash', flex: 5, emphasize: true),
              const _BodyCell('', flex: 2, emphasize: true),
              const _BodyCell('', flex: 2, emphasize: true),
              _BodyCell(
                formatMoney(statement.endingBalance, currency: currency),
                flex: 2,
                align: TextAlign.right,
                emphasize: true,
              ),
              const _BodyCell('', flex: 1, emphasize: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _DepositsView extends StatelessWidget {
  const _DepositsView({
    required this.ledger,
    required this.snapshot,
    required this.currency,
    required this.canOpenStock,
    required this.onCurrency,
    required this.onOpenPortfolio,
    required this.onOpenCash,
    required this.onOpenStock,
    required this.onDelete,
    required this.onEdit,
  });

  final Ledger ledger;
  final PortfolioSnapshot snapshot;
  final Currency currency;
  final bool canOpenStock;
  final ValueChanged<Currency> onCurrency;
  final VoidCallback onOpenPortfolio;
  final VoidCallback onOpenCash;
  final VoidCallback? onOpenStock;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(String id) onEdit;

  @override
  Widget build(BuildContext context) {
    final statement = computeDepositStatement(
      ledger,
      accountId: snapshot.accountId,
      currency: currency,
    );
    final accountLabel = snapshot.isAllAccounts
        ? 'All accounts'
        : snapshot.accounts
              .firstWhere(
                (account) => account.id == snapshot.accountId,
                orElse: () => const Account(id: '', name: 'Account'),
              )
              .name;
    final code = currencyCode(currency);
    final showAccount = snapshot.isAllAccounts;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Deposits',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '$accountLabel · $code statement, oldest first',
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: _ViewSwitcher(
              view: _MainView.deposits,
              canOpenStock: canOpenStock,
              onOpenPortfolio: onOpenPortfolio,
              onOpenCash: onOpenCash,
              onOpenDeposits: () {},
              onOpenStock: onOpenStock,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _CurrencyToggle(
                currency: currency,
                onCurrency: onCurrency,
                cadKey: const Key('deposits-currency-cad'),
                usdKey: const Key('deposits-currency-usd'),
              ),
              const Spacer(),
              Text(
                formatMoney(statement.endingNetDeposits, currency: currency),
                key: const Key('deposits-ending-balance'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              _DepositSummary(
                label: 'Deposited',
                value: formatMoney(
                  statement.totalDeposited,
                  currency: currency,
                ),
              ),
              _DepositSummary(
                label: 'Withdrawn',
                value: formatMoney(
                  statement.totalWithdrawn,
                  currency: currency,
                ),
              ),
              _DepositSummary(
                label: 'Net',
                value: formatMoney(
                  statement.endingNetDeposits,
                  currency: currency,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _TableHeader(
            cells: [
              const _HeaderCell('Date', flex: 2),
              if (showAccount) const _HeaderCell('Account', flex: 2),
              const _HeaderCell('Description', flex: 5),
              const _HeaderCell('In', flex: 2, align: TextAlign.right),
              const _HeaderCell('Out', flex: 2, align: TextAlign.right),
              const _HeaderCell(
                'Running net deposits',
                flex: 3,
                align: TextAlign.right,
              ),
              const _HeaderCell('', flex: 1),
            ],
          ),
          Expanded(
            child: statement.rows.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No deposits or withdrawals in this currency yet.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  )
                : ListView.builder(
                    key: ValueKey('deposits-${snapshot.accountId}-$currency'),
                    itemCount: statement.rows.length,
                    itemBuilder: (context, index) {
                      final row = statement.rows[index];
                      return _TableRow(
                        cells: [
                          _BodyCell(formatDate(row.date), flex: 2),
                          if (showAccount) _BodyCell(row.accountName, flex: 2),
                          _BodyCell(row.description, flex: 5),
                          _BodyCell(
                            row.amountIn == 0
                                ? '—'
                                : formatMoney(row.amountIn, currency: currency),
                            flex: 2,
                            align: TextAlign.right,
                            color: row.amountIn == 0
                                ? AppColors.faint
                                : AppColors.gain,
                          ),
                          _BodyCell(
                            row.amountOut == 0
                                ? '—'
                                : formatMoney(
                                    row.amountOut,
                                    currency: currency,
                                  ),
                            flex: 2,
                            align: TextAlign.right,
                            color: row.amountOut == 0
                                ? AppColors.faint
                                : AppColors.outflow,
                          ),
                          _BodyCell(
                            formatMoney(row.balance, currency: currency),
                            flex: 3,
                            align: TextAlign.right,
                          ),
                          Expanded(
                            flex: 1,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: PopupMenuButton<String>(
                                tooltip: 'Edit or delete',
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.more_horiz,
                                  size: 18,
                                  color: AppColors.faint,
                                ),
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    onEdit(row.eventId);
                                  } else if (value == 'delete') {
                                    onDelete(row.eventId);
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
          _TableRow(
            emphasize: true,
            cells: [
              const _BodyCell('Net deposits', flex: 2, emphasize: true),
              if (showAccount) const _BodyCell('', flex: 2, emphasize: true),
              _BodyCell('$code net deposits', flex: 5, emphasize: true),
              const _BodyCell('', flex: 2, emphasize: true),
              const _BodyCell('', flex: 2, emphasize: true),
              _BodyCell(
                formatMoney(statement.endingNetDeposits, currency: currency),
                flex: 3,
                align: TextAlign.right,
                emphasize: true,
              ),
              const _BodyCell('', flex: 1, emphasize: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _DepositSummary extends StatelessWidget {
  const _DepositSummary({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label  ',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFeatures: tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyToggle extends StatelessWidget {
  const _CurrencyToggle({
    required this.currency,
    required this.onCurrency,
    this.cadKey = const Key('cash-currency-cad'),
    this.usdKey = const Key('cash-currency-usd'),
  });

  final Currency currency;
  final ValueChanged<Currency> onCurrency;
  final Key cadKey;
  final Key usdKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _TabChip(
            key: cadKey,
            label: 'CAD',
            selected: currency == Currency.cad,
            onTap: () => onCurrency(Currency.cad),
          ),
          _TabChip(
            key: usdKey,
            label: 'USD',
            selected: currency == Currency.usd,
            onTap: () => onCurrency(Currency.usd),
          ),
        ],
      ),
    );
  }
}

class _HoldingsTable extends StatelessWidget {
  const _HoldingsTable({
    required this.holdings,
    required this.snapshot,
    required this.onOpenPosition,
  });

  final List<PositionSnapshot> holdings;
  final PortfolioSnapshot snapshot;
  final ValueChanged<String> onOpenPosition;

  @override
  Widget build(BuildContext context) {
    final cad = holdings
        .where((position) => position.currency == Currency.cad)
        .toList();
    final usd = holdings
        .where((position) => position.currency == Currency.usd)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cad.isNotEmpty)
          _CurrencyHoldingsSection(
            currency: Currency.cad,
            holdings: cad,
            openAcb: snapshot.cad.openAcb,
            putPremium: snapshot.cad.putPremiumAddback,
            callPremium: snapshot.cad.callPremiumAddback,
            showAccount: snapshot.isAllAccounts,
            onOpenPosition: onOpenPosition,
          ),
        if (cad.isNotEmpty && usd.isNotEmpty) const SizedBox(height: 18),
        if (usd.isNotEmpty)
          _CurrencyHoldingsSection(
            currency: Currency.usd,
            holdings: usd,
            openAcb: snapshot.usd.openAcb,
            putPremium: snapshot.usd.putPremiumAddback,
            callPremium: snapshot.usd.callPremiumAddback,
            showAccount: snapshot.isAllAccounts,
            onOpenPosition: onOpenPosition,
          ),
      ],
    );
  }
}

class _CurrencyHoldingsSection extends StatelessWidget {
  const _CurrencyHoldingsSection({
    required this.currency,
    required this.holdings,
    required this.openAcb,
    required this.putPremium,
    required this.callPremium,
    required this.showAccount,
    required this.onOpenPosition,
  });

  final Currency currency;
  final List<PositionSnapshot> holdings;
  final double openAcb;
  final double putPremium;
  final double callPremium;
  final bool showAccount;
  final ValueChanged<String> onOpenPosition;

  @override
  Widget build(BuildContext context) {
    final shares = holdings.fold<double>(
      0,
      (sum, position) => sum + position.shares,
    );
    final openCalls = holdings
        .where((position) => position.hasOpenCoveredCall)
        .length;
    final code = currencyCode(currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$code positions',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _TableHeader(
          cells: [
            const _HeaderCell('Stock', flex: 3),
            if (showAccount) const _HeaderCell('Account', flex: 2),
            const _HeaderCell('Shares', flex: 1, align: TextAlign.right),
            const _HeaderCell('ACB / share', flex: 2, align: TextAlign.right),
            const _HeaderCell('Total ACB', flex: 2, align: TextAlign.right),
            const _HeaderCell('Put premium', flex: 2, align: TextAlign.right),
            const _HeaderCell('Call premiums', flex: 2, align: TextAlign.right),
            const _HeaderCell('Covered call', flex: 2, align: TextAlign.right),
          ],
        ),
        for (final position in holdings)
          InkWell(
            onTap: () => onOpenPosition(position.key),
            child: _TableRow(
              cells: [
                _BodyCell('${position.name}  ${position.ticker}', flex: 3),
                if (showAccount) _BodyCell(position.accountName, flex: 2),
                _BodyCell(
                  formatShares(position.shares),
                  flex: 1,
                  align: TextAlign.right,
                ),
                _BodyCell(
                  formatMoney(
                    position.acbPerShare,
                    currency: position.currency,
                  ),
                  flex: 2,
                  align: TextAlign.right,
                ),
                _BodyCell(
                  formatMoney(position.totalAcb, currency: position.currency),
                  flex: 2,
                  align: TextAlign.right,
                ),
                _BodyCell(
                  _premiumCell(position.putAddback, position.currency),
                  flex: 2,
                  align: TextAlign.right,
                ),
                _BodyCell(
                  _premiumCell(position.callAddback, position.currency),
                  flex: 2,
                  align: TextAlign.right,
                ),
                _BodyCell(
                  position.hasOpenCoveredCall ? 'Call open' : 'No',
                  flex: 2,
                  align: TextAlign.right,
                ),
              ],
            ),
          ),
        _TableRow(
          emphasize: true,
          cells: [
            _BodyCell('$code total', flex: 3, emphasize: true),
            if (showAccount) const _BodyCell('', flex: 2, emphasize: true),
            _BodyCell(
              formatShares(shares),
              flex: 1,
              align: TextAlign.right,
              emphasize: true,
            ),
            const _BodyCell('', flex: 2, emphasize: true),
            _BodyCell(
              formatMoney(openAcb, currency: currency),
              flex: 2,
              align: TextAlign.right,
              emphasize: true,
            ),
            _BodyCell(
              _premiumCell(putPremium, currency),
              flex: 2,
              align: TextAlign.right,
              emphasize: true,
            ),
            _BodyCell(
              _premiumCell(callPremium, currency),
              flex: 2,
              align: TextAlign.right,
              emphasize: true,
            ),
            _BodyCell(
              openCalls == 1 ? '1 open' : '$openCalls open',
              flex: 2,
              align: TextAlign.right,
              emphasize: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _StockDetailView extends StatelessWidget {
  const _StockDetailView({
    required this.position,
    required this.onDelete,
    required this.onEdit,
    required this.onOpenPortfolio,
    required this.onOpenCash,
    required this.onOpenDeposits,
    required this.onOpenStock,
  });

  final PositionSnapshot position;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function(String id) onEdit;
  final VoidCallback onOpenPortfolio;
  final VoidCallback onOpenCash;
  final VoidCallback onOpenDeposits;
  final VoidCallback onOpenStock;

  @override
  Widget build(BuildContext context) {
    final currency = position.currency;
    final status = position.closed
        ? 'Closed position'
        : position.hasOpenCoveredCall
        ? 'Open position · call open'
        : position.shares > 0
        ? 'Open position'
        : 'Open option';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: position.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextSpan(
                  text: '  ${position.ticker}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            position.shares > 0
                ? '${formatShares(position.shares)} shares held${_wroteCoveredCalls(position) ? ' · covered calls written against this position' : ''} · ${position.accountName} · ${currencyCode(currency)}'
                : 'No shares currently held · ${position.accountName} · ${currencyCode(currency)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(status, style: const TextStyle(fontSize: 12)),
              ),
              const Spacer(),
              _ViewSwitcher(
                view: _MainView.stock,
                canOpenStock: true,
                onOpenPortfolio: onOpenPortfolio,
                onOpenCash: onOpenCash,
                onOpenDeposits: onOpenDeposits,
                onOpenStock: onOpenStock,
              ),
            ],
          ),
          const SizedBox(height: 16),
          MetricCardRow(
            children: [
              MetricCard(
                key: const Key('stock-card-shares'),
                label: 'Shares held',
                value: formatShares(position.shares),
                caption: position.boughtOn == null
                    ? 'No share purchase yet'
                    : 'Bought ${formatDate(position.boughtOn!)}',
              ),
              MetricCard(
                key: const Key('stock-card-acb'),
                label: 'Adjusted cost base',
                value: position.shares == 0
                    ? '—'
                    : formatMoney(position.acbPerShare, currency: currency),
                caption: 'Per share in ${currencyCode(currency)}',
              ),
              MetricCard(
                key: const Key('stock-card-total-acb'),
                label: 'Total adjusted cost base',
                value: formatMoney(position.totalAcb, currency: currency),
                caption: position.shares == 0
                    ? 'No shares held'
                    : '${formatShares(position.shares)} shares × ${formatMoney(position.acbPerShare, currency: currency)}',
              ),
              MetricCard(
                key: const Key('stock-card-pnl'),
                label: 'Total profit / loss',
                value: formatMoney(
                  position.profitLoss,
                  signed: true,
                  currency: currency,
                ),
                caption: position.closed
                    ? 'Realized on this stock'
                    : 'Net premium and realized amounts',
                valueColor: pnlColor(position.profitLoss),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Text(
                'Trade history',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                '${currencyCode(currency)} prices, cash, and adjusted cost base',
                style: const TextStyle(color: AppColors.faint, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const _TableHeader(
            cells: [
              _HeaderCell('Date', flex: 2),
              _HeaderCell('Action', flex: 2),
              _HeaderCell('Details', flex: 3),
              _HeaderCell('Price', flex: 2, align: TextAlign.right),
              _HeaderCell('Cash', flex: 2, align: TextAlign.right),
              _HeaderCell('ACB / share', flex: 2, align: TextAlign.right),
              _HeaderCell('Total ACB', flex: 2, align: TextAlign.right),
              _HeaderCell('', flex: 1),
            ],
          ),
          Expanded(
            child: ListView.builder(
              itemCount: position.history.length,
              itemBuilder: (context, index) {
                final row = position.history[index];
                return _TableRow(
                  cells: [
                    _BodyCell(formatDate(row.date), flex: 2),
                    _BodyCell(
                      row.action,
                      flex: 2,
                      color: row.action == 'Income' ? AppColors.gain : null,
                    ),
                    _BodyCell(row.details, flex: 3),
                    _BodyCell(row.priceLabel, flex: 2, align: TextAlign.right),
                    _BodyCell(
                      formatMoney(row.cash, signed: true, currency: currency),
                      flex: 2,
                      align: TextAlign.right,
                      color: pnlColor(row.cash),
                    ),
                    _BodyCell(
                      row.acbPerShare == null
                          ? '—'
                          : formatMoney(row.acbPerShare!, currency: currency),
                      flex: 2,
                      align: TextAlign.right,
                    ),
                    _BodyCell(
                      formatMoney(row.totalAcb, currency: currency),
                      flex: 2,
                      align: TextAlign.right,
                    ),
                    Expanded(
                      flex: 1,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: PopupMenuButton<String>(
                          tooltip: 'Edit or delete',
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.more_horiz,
                            size: 18,
                            color: AppColors.faint,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              onEdit(row.eventId);
                            } else if (value == 'delete') {
                              onDelete(row.eventId);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Adjusted cost base: a put assignment lowers starting ACB by the net put premium. Selling a covered call lowers it by the premium. Buying the call back adds that cost back. If the call expires worthless, the reduced amount stays. Those option premiums count as a gain while the shares are held. Commissions reduce cash and are not added to the adjusted cost base.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}

bool _wroteCoveredCalls(PositionSnapshot position) {
  return position.history.any(
    (row) =>
        row.details.contains('covered call') ||
        row.details.contains('Call expired'),
  );
}

const _breakdownColumnWidth = 128.0;

class _BreakdownHeader extends StatelessWidget {
  const _BreakdownHeader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: SizedBox.shrink()),
          _BreakdownAmount(text: 'CAD', header: true),
          _BreakdownAmount(text: 'USD', header: true),
        ],
      ),
    );
  }
}

String _premiumCell(double amount, Currency currency) =>
    amount == 0 ? '—' : formatMoney(amount, currency: currency);

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.cad,
    required this.usd,
    this.emphasize = false,
  });

  final String label;
  final double cad;
  final double usd;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasize ? AppColors.white : AppColors.muted,
              fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
        _BreakdownAmount(text: formatMoney(cad), emphasize: emphasize),
        _BreakdownAmount(text: formatMoney(usd), emphasize: emphasize),
      ],
    );
    if (!emphasize) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: row,
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: const BoxDecoration(
        color: AppColors.totalBand,
        border: Border(top: BorderSide(color: AppColors.totalRule, width: 1.5)),
      ),
      child: row,
    );
  }
}

class _BreakdownAmount extends StatelessWidget {
  const _BreakdownAmount({
    required this.text,
    this.emphasize = false,
    this.header = false,
  });

  final String text;
  final bool emphasize;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _breakdownColumnWidth,
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: TextStyle(
          color: header
              ? AppColors.muted
              : emphasize
              ? AppColors.white
              : AppColors.text,
          fontSize: header ? 12 : 14,
          fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.cells});
  final List<_HeaderCell> cells;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(children: cells),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(
    this.text, {
    required this.flex,
    this.align = TextAlign.left,
  });
  final String text;
  final int flex;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(color: AppColors.muted, fontSize: 12),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.cells, this.emphasize = false});
  final List<Widget> cells;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: emphasize ? 13 : 10,
        horizontal: emphasize ? 6 : 0,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: emphasize
              ? const BorderSide(color: AppColors.totalRule, width: 1.5)
              : BorderSide.none,
          bottom: BorderSide(
            color: emphasize ? AppColors.totalRule : AppColors.border,
          ),
        ),
        color: emphasize ? AppColors.totalBand : Colors.transparent,
      ),
      child: Row(children: cells),
    );
  }
}

class _BodyCell extends StatelessWidget {
  const _BodyCell(
    this.text, {
    required this.flex,
    this.align = TextAlign.left,
    this.color,
    this.emphasize = false,
  });

  final String text;
  final int flex;
  final TextAlign align;
  final Color? color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color ?? (emphasize ? AppColors.white : AppColors.text),
          height: 1.3,
          fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
          fontFeatures: align == TextAlign.right ? tabularFigures : null,
        ),
      ),
    );
  }
}
