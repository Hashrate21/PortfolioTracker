import 'package:flutter/material.dart';

import '../accounting/engine.dart';
import '../accounting/money.dart';
import '../models/ledger.dart';
import '../theme.dart';

Future<LedgerEvent?> showCashDialog(
  BuildContext context, {
  required LedgerEventType type,
  required List<Account> accounts,
  required String accountId,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _CashDialog(
      type: type,
      accounts: accounts,
      accountId: accountId,
      existing: existing,
    ),
  );
}

Future<LedgerEvent?> showConvertDialog(
  BuildContext context, {
  required List<Account> accounts,
  required String accountId,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _ConvertDialog(
      accounts: accounts,
      accountId: accountId,
      existing: existing,
    ),
  );
}

Future<LedgerEvent?> showTransferDialog(
  BuildContext context, {
  required List<Account> accounts,
  required String accountId,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _TransferDialog(
      accounts: accounts,
      accountId: accountId,
      existing: existing,
    ),
  );
}

Future<LedgerEvent?> showInterestDialog(
  BuildContext context, {
  required List<Account> accounts,
  required String accountId,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _InterestDialog(
      accounts: accounts,
      accountId: accountId,
      existing: existing,
    ),
  );
}

Future<LedgerEvent?> showIncomeDialog(
  BuildContext context, {
  required Ledger ledger,
  required List<Account> accounts,
  required String accountId,
  String? ticker,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _IncomeDialog(
      ledger: ledger,
      accounts: accounts,
      accountId: accountId,
      initialTicker: ticker,
      existing: existing,
    ),
  );
}

Future<LedgerEvent?> showCashMovementEditor(
  BuildContext context, {
  required LedgerEvent event,
  required List<Account> accounts,
  required Ledger ledger,
}) {
  return switch (event.type) {
    LedgerEventType.deposit || LedgerEventType.withdrawal => showCashDialog(
        context,
        type: event.type,
        accounts: accounts,
        accountId: event.accountId,
        existing: event,
      ),
    LedgerEventType.convert => showConvertDialog(
        context,
        accounts: accounts,
        accountId: event.accountId,
        existing: event,
      ),
    LedgerEventType.transfer => showTransferDialog(
        context,
        accounts: accounts,
        accountId: event.accountId,
        existing: event,
      ),
    LedgerEventType.marginInterest => showInterestDialog(
        context,
        accounts: accounts,
        accountId: event.accountId,
        existing: event,
      ),
    LedgerEventType.income => showIncomeDialog(
        context,
        ledger: ledger,
        accounts: accounts,
        accountId: event.accountId,
        existing: event,
      ),
    _ => Future<LedgerEvent?>.value(),
  };
}

Future<LedgerEvent?> showTradeDialog(
  BuildContext context, {
  required Ledger ledger,
  required PortfolioSnapshot snapshot,
  String? ticker,
  required String accountId,
  bool allAccounts = false,
  LedgerEvent? existing,
}) {
  return showDialog<LedgerEvent>(
    context: context,
    builder: (context) => _TradeDialog(
      ledger: ledger,
      snapshot: snapshot,
      initialTicker: ticker,
      accountId: accountId,
      allAccounts: allAccounts,
      existing: existing,
    ),
  );
}

Future<Ledger?> showAccountsDialog(
  BuildContext context, {
  required Ledger ledger,
}) {
  return showDialog<Ledger>(
    context: context,
    builder: (context) => _AccountsDialog(ledger: ledger),
  );
}

class _CashDialog extends StatefulWidget {
  const _CashDialog({
    required this.type,
    required this.accounts,
    required this.accountId,
    this.existing,
  });
  final LedgerEventType type;
  final List<Account> accounts;
  final String accountId;
  final LedgerEvent? existing;

  @override
  State<_CashDialog> createState() => _CashDialogState();
}

class _CashDialogState extends State<_CashDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  Currency _currency = Currency.cad;
  late String _accountId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountId = widget.existing?.accountId ?? widget.accountId;
    final existing = widget.existing;
    if (existing != null) {
      _date = existing.date;
      _currency = existing.currency;
      _amount.text = existing.amount.toString();
      _note.text = existing.note ?? '';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deposit = widget.type == LedgerEventType.deposit;
    return AlertDialog(
      title: Text(deposit ? 'Deposit' : 'Withdrawal'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            _AccountField(
              accounts: widget.accounts,
              accountId: _accountId,
              onChanged: (value) => setState(() => _accountId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Currency>(
              key: ValueKey(_currency),
              initialValue: _currency,
              decoration: const InputDecoration(labelText: 'Currency'),
              items: const [
                DropdownMenuItem(value: Currency.cad, child: Text('CAD')),
                DropdownMenuItem(value: Currency.usd, child: Text('USD')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _currency = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount (${_currency == Currency.usd ? 'USD' : 'CAD'})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.loss)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.existing == null
                ? (deposit ? 'Add deposit' : 'Add withdrawal')
                : 'Save',
          ),
        ),
      ],
    );
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    Navigator.pop(
      context,
      LedgerEvent(
        id: widget.existing?.id ?? newEventId(),
        type: widget.type,
        date: _date,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
        accountId: _accountId,
        amount: amount,
        currency: _currency,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }
}

class _ConvertDialog extends StatefulWidget {
  const _ConvertDialog({
    required this.accounts,
    required this.accountId,
    this.existing,
  });

  final List<Account> accounts;
  final String accountId;
  final LedgerEvent? existing;

  @override
  State<_ConvertDialog> createState() => _ConvertDialogState();
}

class _ConvertDialogState extends State<_ConvertDialog> {
  final _amountOut = TextEditingController();
  final _amountIn = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  Currency _from = Currency.cad;
  late String _accountId;
  String? _error;

  Currency get _to => _from == Currency.cad ? Currency.usd : Currency.cad;

  @override
  void initState() {
    super.initState();
    _accountId = widget.existing?.accountId ?? widget.accountId;
    final existing = widget.existing;
    if (existing != null) {
      _date = existing.date;
      _from = existing.currency;
      _amountOut.text = existing.amount.toString();
      _amountIn.text = existing.amountIn.toString();
      _note.text = existing.note ?? '';
    }
  }

  @override
  void dispose() {
    _amountOut.dispose();
    _amountIn.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Convert currency'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            _AccountField(
              accounts: widget.accounts,
              accountId: _accountId,
              onChanged: (value) => setState(() => _accountId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Currency>(
              key: ValueKey(_from),
              initialValue: _from,
              decoration: const InputDecoration(labelText: 'From'),
              items: const [
                DropdownMenuItem(value: Currency.cad, child: Text('CAD to USD')),
                DropdownMenuItem(value: Currency.usd, child: Text('USD to CAD')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _from = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountOut,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount out (${_from == Currency.usd ? 'USD' : 'CAD'})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountIn,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount in (${_to == Currency.usd ? 'USD' : 'CAD'})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.loss)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Save conversion' : 'Save'),
        ),
      ],
    );
  }

  void _submit() {
    final amountOut = double.tryParse(_amountOut.text.trim());
    final amountIn = double.tryParse(_amountIn.text.trim());
    if (amountOut == null || amountOut <= 0 || amountIn == null || amountIn <= 0) {
      setState(() => _error = 'Enter both the amount out and the amount in.');
      return;
    }
    Navigator.pop(
      context,
      LedgerEvent(
        id: widget.existing?.id ?? newEventId(),
        type: LedgerEventType.convert,
        date: _date,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
        accountId: _accountId,
        currency: _from,
        toCurrency: _to,
        amount: amountOut,
        amountIn: amountIn,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }
}

class _TradeDialog extends StatefulWidget {
  const _TradeDialog({
    required this.ledger,
    required this.snapshot,
    required this.accountId,
    required this.allAccounts,
    this.initialTicker,
    this.existing,
  });

  final Ledger ledger;
  final PortfolioSnapshot snapshot;
  final String accountId;
  final bool allAccounts;
  final String? initialTicker;
  final LedgerEvent? existing;

  @override
  State<_TradeDialog> createState() => _TradeDialogState();
}

class _TradeDialogState extends State<_TradeDialog> {
  LedgerEventType _type = LedgerEventType.buyStock;
  Currency _currency = Currency.cad;
  DateTime _date = DateTime.now();
  DateTime? _expiry;
  final _ticker = TextEditingController();
  final _name = TextEditingController();
  final _shares = TextEditingController();
  final _contracts = TextEditingController(text: '1');
  final _sharesPerContract = TextEditingController(text: '100');
  final _price = TextEditingController();
  final _strike = TextEditingController();
  final _commission = TextEditingController(text: '0');
  late String _accountId;
  String? _optionId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountId = widget.existing?.accountId ?? widget.accountId;
    final existing = widget.existing;
    if (existing != null) {
      _type = existing.type;
      _currency = existing.currency;
      _date = existing.date;
      _expiry = existing.expiry;
      _ticker.text = existing.ticker ?? '';
      _name.text = existing.name ?? '';
      _shares.text = existing.shares == 0 ? '' : existing.shares.toString();
      _contracts.text = existing.contracts == 0 ? '1' : existing.contracts.toString();
      _sharesPerContract.text = existing.sharesPerContract.toString();
      _price.text =
          existing.pricePerShare == 0 ? '' : existing.pricePerShare.toString();
      _strike.text = existing.strike == 0 ? '' : existing.strike.toString();
      _commission.text = existing.commission.toString();
      _optionId = existing.optionId;
      return;
    }
    final ticker = widget.initialTicker;
    if (ticker != null) {
      _ticker.text = ticker;
      final position =
          widget.snapshot.position(ticker, accountId: _accountId);
      if (position != null) {
        _name.text = position.name;
        _currency = position.currency;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _name.dispose();
    _shares.dispose();
    _contracts.dispose();
    _sharesPerContract.dispose();
    _price.dispose();
    _strike.dispose();
    _commission.dispose();
    super.dispose();
  }

  bool get _isStock =>
      _type == LedgerEventType.buyStock || _type == LedgerEventType.sellStock;

  bool get _opensOption =>
      _type == LedgerEventType.sellCoveredCall ||
      _type == LedgerEventType.sellPut ||
      _type == LedgerEventType.buyCall ||
      _type == LedgerEventType.buyPut;

  bool get _closesOption =>
      _type == LedgerEventType.buyToCloseCoveredCall ||
      _type == LedgerEventType.expireCoveredCall ||
      _type == LedgerEventType.assignCoveredCall ||
      _type == LedgerEventType.buyToClosePut ||
      _type == LedgerEventType.expirePut ||
      _type == LedgerEventType.assignPut ||
      _type == LedgerEventType.sellCall ||
      _type == LedgerEventType.expireLongCall ||
      _type == LedgerEventType.sellLongPut ||
      _type == LedgerEventType.expireLongPut;

  bool get _needsPrice =>
      _isStock ||
      _opensOption ||
      _type == LedgerEventType.buyToCloseCoveredCall ||
      _type == LedgerEventType.buyToClosePut ||
      _type == LedgerEventType.sellCall ||
      _type == LedgerEventType.sellLongPut;

  bool get _needsStrike =>
      _opensOption ||
      _type == LedgerEventType.assignCoveredCall ||
      _type == LedgerEventType.assignPut;

  OptionKind? get _closeKind => switch (_type) {
        LedgerEventType.buyToCloseCoveredCall ||
        LedgerEventType.expireCoveredCall ||
        LedgerEventType.assignCoveredCall =>
          OptionKind.coveredCall,
        LedgerEventType.buyToClosePut ||
        LedgerEventType.expirePut ||
        LedgerEventType.assignPut =>
          OptionKind.shortPut,
        LedgerEventType.sellCall || LedgerEventType.expireLongCall => OptionKind.longCall,
        LedgerEventType.sellLongPut || LedgerEventType.expireLongPut => OptionKind.longPut,
        _ => null,
      };

  List<_OpenOptionChoice> get _openChoices {
    final kind = _closeKind;
    if (kind == null) return const [];
    final ticker = _ticker.text.trim().toUpperCase();
    final snapshot = widget.allAccounts
        ? computePortfolio(widget.ledger)
        : computePortfolio(widget.ledger, accountId: _accountId);
    final choices = <_OpenOptionChoice>[];
    for (final position in snapshot.positions) {
      if (!widget.allAccounts && position.accountId != _accountId) continue;
      if (ticker.isNotEmpty && position.ticker != ticker) continue;
      for (final option in position.openOptions) {
        if (option.kind != kind) continue;
        choices.add(
          _OpenOptionChoice(
            option: option,
            accountId: position.accountId,
            accountName: position.accountName,
            positionName: position.name,
          ),
        );
      }
    }
    return choices;
  }

  String get _noOptionMessage {
    final ticker = _ticker.text.trim().toUpperCase();
    final kind = switch (_closeKind) {
      OptionKind.coveredCall => 'covered call',
      OptionKind.shortPut => 'short put',
      OptionKind.longCall => 'long call',
      OptionKind.longPut => 'long put',
      null => 'option',
    };
    final where = widget.allAccounts
        ? 'any account'
        : widget.ledger.accountName(_accountId);
    if (ticker.isEmpty) {
      return 'No open $kind in $where.';
    }
    return 'No open $kind for $ticker in $where.';
  }

  void _applyChoice(_OpenOptionChoice choice) {
    _optionId = choice.option.id;
    _accountId = choice.accountId;
    _ticker.text = choice.option.ticker;
    _name.text = choice.positionName;
    _currency = choice.option.currency;
    if (choice.option.strike > 0) {
      _strike.text = choice.option.strike.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add trade' : 'Edit trade'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<LedgerEventType>(
                key: ValueKey(_type),
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Action'),
                items: [
                  for (final type in _tradeTypes)
                    DropdownMenuItem(value: type, child: Text(_typeLabel(type))),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _type = value;
                    _optionId = null;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
              const SizedBox(height: 12),
              _AccountField(
                accounts: widget.ledger.accounts,
                accountId: _accountId,
                onChanged: (value) => setState(() {
                  _accountId = value;
                  _optionId = null;
                }),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ticker,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Ticker'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Currency>(
                key: ValueKey(_currency),
                initialValue: _currency,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Currency'),
                items: const [
                  DropdownMenuItem(value: Currency.cad, child: Text('CAD')),
                  DropdownMenuItem(value: Currency.usd, child: Text('USD')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _currency = value);
                },
              ),
              if (_isStock) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _shares,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Shares'),
                ),
              ],
              if (_opensOption) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _contracts,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Contracts'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _sharesPerContract,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Shares / contract'),
                      ),
                    ),
                  ],
                ),
              ],
              if (_closesOption) ...[
                const SizedBox(height: 12),
                if (_openChoices.isEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _noOptionMessage,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey('${_ticker.text}-$_type-$_optionId-${_openChoices.length}'),
                    initialValue: _openChoices.any((choice) => choice.option.id == _optionId)
                        ? _optionId
                        : null,
                    isExpanded: true,
                    hint: const Text('Select open option'),
                    decoration: const InputDecoration(labelText: 'Open option'),
                    items: [
                      for (final choice in _openChoices)
                        DropdownMenuItem(
                          value: choice.option.id,
                          child: Text(
                            _optionChoiceLabel(
                              choice,
                              includeAccount: widget.allAccounts,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        final choice = _openChoices.cast<_OpenOptionChoice?>().firstWhere(
                              (item) => item?.option.id == value,
                              orElse: () => null,
                            );
                        if (choice != null) _applyChoice(choice);
                      });
                    },
                  ),
              ],
              if (_needsPrice) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: _isStock ? 'Price per share' : 'Premium per share',
                  ),
                ),
              ],
              if (_needsStrike) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _strike,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Strike'),
                ),
              ],
              if (_opensOption) ...[
                const SizedBox(height: 12),
                _DateField(
                  date: _expiry ?? _date,
                  label: 'Expiry',
                  onChanged: (value) => setState(() => _expiry = value),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _commission,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Commission (${_currency == Currency.usd ? 'USD' : 'CAD'})',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.loss)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Save trade' : 'Save'),
        ),
      ],
    );
  }

  void _submit() {
    final ticker = _ticker.text.trim().toUpperCase();
    if (ticker.isEmpty) {
      setState(() => _error = 'Enter a ticker.');
      return;
    }
    if (_closesOption && _openChoices.isEmpty) {
      setState(() => _error = _noOptionMessage);
      return;
    }
    if (_closesOption && (_optionId == null || _optionId!.isEmpty)) {
      setState(() => _error = 'Choose the open option this event closes.');
      return;
    }
    if (_closesOption) {
      final choice = _openChoices.cast<_OpenOptionChoice?>().firstWhere(
            (item) => item?.option.id == _optionId,
            orElse: () => null,
          );
      if (choice == null) {
        setState(() => _error = 'Choose the open option this event closes.');
        return;
      }
      _accountId = choice.accountId;
      _currency = choice.option.currency;
    }
    final event = LedgerEvent(
      id: widget.existing?.id ?? newEventId(),
      type: _type,
      date: _date,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      accountId: _accountId,
      ticker: ticker,
      name: _name.text.trim().isEmpty ? ticker : _name.text.trim(),
      currency: _currency,
      shares: double.tryParse(_shares.text.trim()) ?? 0,
      contracts: double.tryParse(_contracts.text.trim()) ?? 0,
      sharesPerContract: double.tryParse(_sharesPerContract.text.trim()) ?? 100,
      pricePerShare: double.tryParse(_price.text.trim()) ?? 0,
      strike: double.tryParse(_strike.text.trim()) ?? 0,
      expiry: _expiry,
      commission: double.tryParse(_commission.text.trim()) ?? 0,
      optionId: _optionId,
    );
    try {
      computePortfolio(widget.ledger.copyWithEvent(event));
    } on LedgerException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.pop(context, event);
  }
}

class _AccountField extends StatelessWidget {
  const _AccountField({
    required this.accounts,
    required this.accountId,
    required this.onChanged,
    this.label = 'Account',
  });

  final List<Account> accounts;
  final String accountId;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final value = accounts.any((account) => account.id == accountId)
        ? accountId
        : accounts.first.id;
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final account in accounts)
          DropdownMenuItem(value: account.id, child: Text(account.name)),
      ],
      onChanged: (next) {
        if (next == null) return;
        onChanged(next);
      },
    );
  }
}

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({
    required this.accounts,
    required this.accountId,
    this.existing,
  });

  final List<Account> accounts;
  final String accountId;
  final LedgerEvent? existing;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  Currency _currency = Currency.cad;
  late String _from;
  late String _to;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _from = existing?.accountId ?? widget.accountId;
    _to = existing?.toAccountId ??
        widget.accounts
            .firstWhere(
              (account) => account.id != _from,
              orElse: () => widget.accounts.first,
            )
            .id;
    if (existing != null) {
      _date = existing.date;
      _currency = existing.currency;
      _amount.text = existing.amount.toString();
      _note.text = existing.note ?? '';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Transfer between accounts' : 'Edit transfer'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            _AccountField(
              accounts: widget.accounts,
              accountId: _from,
              label: 'From account',
              onChanged: (value) => setState(() => _from = value),
            ),
            const SizedBox(height: 12),
            _AccountField(
              accounts: widget.accounts,
              accountId: _to,
              label: 'To account',
              onChanged: (value) => setState(() => _to = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Currency>(
              key: ValueKey(_currency),
              initialValue: _currency,
              decoration: const InputDecoration(labelText: 'Currency'),
              items: const [
                DropdownMenuItem(value: Currency.cad, child: Text('CAD')),
                DropdownMenuItem(value: Currency.usd, child: Text('USD')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _currency = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount (${_currency == Currency.usd ? 'USD' : 'CAD'})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.loss)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save transfer')),
      ],
    );
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    if (_from == _to) {
      setState(() => _error = 'Choose two different accounts.');
      return;
    }
    Navigator.pop(
      context,
      LedgerEvent(
        id: widget.existing?.id ?? newEventId(),
        type: LedgerEventType.transfer,
        date: _date,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
        accountId: _from,
        toAccountId: _to,
        currency: _currency,
        amount: amount,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }
}

class _InterestDialog extends StatefulWidget {
  const _InterestDialog({
    required this.accounts,
    required this.accountId,
    this.existing,
  });

  final List<Account> accounts;
  final String accountId;
  final LedgerEvent? existing;

  @override
  State<_InterestDialog> createState() => _InterestDialogState();
}

class _InterestDialogState extends State<_InterestDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  Currency _currency = Currency.cad;
  late String _accountId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountId = widget.existing?.accountId ?? widget.accountId;
    final existing = widget.existing;
    if (existing != null) {
      _date = existing.date;
      _currency = existing.currency;
      _amount.text = existing.amount.toString();
      _note.text = existing.note ?? '';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Margin interest' : 'Edit interest'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
            const SizedBox(height: 12),
            _AccountField(
              accounts: widget.accounts,
              accountId: _accountId,
              onChanged: (value) => setState(() => _accountId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Currency>(
              key: ValueKey(_currency),
              initialValue: _currency,
              decoration: const InputDecoration(labelText: 'Currency'),
              items: const [
                DropdownMenuItem(value: Currency.cad, child: Text('CAD')),
                DropdownMenuItem(value: Currency.usd, child: Text('USD')),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _currency = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount (${_currency == Currency.usd ? 'USD' : 'CAD'})',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Interest reduces cash and is not added to adjusted cost base.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.loss)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save interest')),
      ],
    );
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    Navigator.pop(
      context,
      LedgerEvent(
        id: widget.existing?.id ?? newEventId(),
        type: LedgerEventType.marginInterest,
        date: _date,
        createdAt: widget.existing?.createdAt ?? DateTime.now(),
        accountId: _accountId,
        currency: _currency,
        amount: amount,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }
}

class _IncomeDialog extends StatefulWidget {
  const _IncomeDialog({
    required this.ledger,
    required this.accounts,
    required this.accountId,
    this.initialTicker,
    this.existing,
  });

  final Ledger ledger;
  final List<Account> accounts;
  final String accountId;
  final String? initialTicker;
  final LedgerEvent? existing;

  @override
  State<_IncomeDialog> createState() => _IncomeDialogState();
}

class _IncomeDialogState extends State<_IncomeDialog> {
  static const _none = '';
  static const _custom = '__custom__';

  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _ticker = TextEditingController();
  final _name = TextEditingController();
  final _customLabel = TextEditingController();
  DateTime _date = DateTime.now();
  Currency _currency = Currency.cad;
  IncomeKind _kind = IncomeKind.dividend;
  late String _accountId;
  String _stockChoice = _none;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountId = widget.existing?.accountId ?? widget.accountId;
    final existing = widget.existing;
    if (existing != null) {
      _date = existing.date;
      _currency = existing.currency;
      _kind = existing.incomeKind ?? IncomeKind.other;
      _amount.text = existing.amount == 0 ? '' : existing.amount.toString();
      _note.text = existing.note ?? '';
      _customLabel.text = existing.incomeLabel ?? '';
      final ticker = existing.ticker?.trim().toUpperCase() ?? '';
      if (ticker.isEmpty) {
        _stockChoice = _none;
      } else if (_stocksInAccount().any((position) => position.ticker == ticker)) {
        _stockChoice = ticker;
        _ticker.text = ticker;
        _name.text = existing.name ?? ticker;
      } else {
        _stockChoice = _custom;
        _ticker.text = ticker;
        _name.text = existing.name ?? '';
      }
      return;
    }
    final ticker = widget.initialTicker?.trim().toUpperCase();
    if (ticker != null && ticker.isNotEmpty) {
      final match = _stocksInAccount().where((position) => position.ticker == ticker);
      if (match.isNotEmpty) {
        _applyStock(match.first);
      }
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _ticker.dispose();
    _name.dispose();
    _customLabel.dispose();
    super.dispose();
  }

  List<PositionSnapshot> _stocksInAccount() {
    final snapshot = computePortfolio(widget.ledger, accountId: _accountId);
    final positions = [...snapshot.positions]
      ..sort((a, b) => a.ticker.compareTo(b.ticker));
    return positions;
  }

  void _applyStock(PositionSnapshot position) {
    _stockChoice = position.ticker;
    _ticker.text = position.ticker;
    _name.text = position.name;
    _currency = position.currency;
  }

  void _onAccountChanged(String accountId) {
    setState(() {
      _accountId = accountId;
      final ticker = _ticker.text.trim().toUpperCase();
      final match = _stocksInAccount().where((position) => position.ticker == ticker);
      if (_stockChoice != _none && _stockChoice != _custom && match.isEmpty) {
        _stockChoice = ticker.isEmpty ? _none : _custom;
      } else if (match.isNotEmpty && _stockChoice != _none) {
        _applyStock(match.first);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final stocks = _stocksInAccount();
    final choice = _stockChoice == _custom ||
            _stockChoice == _none ||
            stocks.any((position) => position.ticker == _stockChoice)
        ? _stockChoice
        : _custom;
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add income' : 'Edit income'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DateField(date: _date, onChanged: (value) => setState(() => _date = value)),
              const SizedBox(height: 12),
              _AccountField(
                accounts: widget.accounts,
                accountId: _accountId,
                onChanged: _onAccountChanged,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Currency>(
                key: ValueKey('income-currency-$_currency'),
                initialValue: _currency,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Currency'),
                items: const [
                  DropdownMenuItem(value: Currency.cad, child: Text('CAD')),
                  DropdownMenuItem(value: Currency.usd, child: Text('USD')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _currency = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (${_currency == Currency.usd ? 'USD' : 'CAD'})',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<IncomeKind>(
                key: ValueKey(_kind),
                initialValue: _kind,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Income kind'),
                items: [
                  for (final kind in IncomeKind.values)
                    DropdownMenuItem(value: kind, child: Text(incomeKindLabel(kind))),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _kind = value);
                },
              ),
              if (_kind == IncomeKind.other) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _customLabel,
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('income-stock-$_accountId-$choice'),
                initialValue: choice,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Stock (optional)'),
                items: [
                  const DropdownMenuItem(value: _none, child: Text('No stock')),
                  for (final position in stocks)
                    DropdownMenuItem(
                      value: position.ticker,
                      child: Text('${position.ticker} · ${position.name}'),
                    ),
                  const DropdownMenuItem(value: _custom, child: Text('Type a stock')),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _stockChoice = value;
                    if (value == _none) {
                      _ticker.clear();
                      _name.clear();
                    } else if (value == _custom) {
                      _ticker.clear();
                      _name.clear();
                    } else {
                      final position = stocks.firstWhere((item) => item.ticker == value);
                      _applyStock(position);
                    }
                  });
                },
              ),
              if (choice == _custom) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ticker,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Ticker'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Income adds to cash and counts as a gain. It is not a deposit and does not change adjusted cost base.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.loss)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Save income' : 'Save'),
        ),
      ],
    );
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    if (_kind == IncomeKind.other && _customLabel.text.trim().isEmpty) {
      setState(() => _error = 'Enter a label for this income.');
      return;
    }
    final linked = _stockChoice != _none;
    final ticker = linked ? _ticker.text.trim().toUpperCase() : '';
    if (linked && ticker.isEmpty) {
      setState(() => _error = 'Enter a ticker, or choose No stock.');
      return;
    }
    final label = _kind == IncomeKind.other
        ? _customLabel.text.trim()
        : incomeKindLabel(_kind);
    final event = LedgerEvent(
      id: widget.existing?.id ?? newEventId(),
      type: LedgerEventType.income,
      date: _date,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      accountId: _accountId,
      ticker: linked ? ticker : null,
      name: linked
          ? (_name.text.trim().isEmpty ? ticker : _name.text.trim())
          : null,
      currency: _currency,
      amount: amount,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      incomeKind: _kind,
      incomeLabel: label,
    );
    try {
      final base = widget.existing == null
          ? widget.ledger
          : widget.ledger.withoutEvent(widget.existing!.id);
      computePortfolio(base.copyWithEvent(event));
    } on LedgerException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.pop(context, event);
  }
}

class _AccountsDialog extends StatefulWidget {
  const _AccountsDialog({required this.ledger});
  final Ledger ledger;

  @override
  State<_AccountsDialog> createState() => _AccountsDialogState();
}

class _AccountsDialogState extends State<_AccountsDialog> {
  late List<Account> _accounts;
  final _name = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _accounts = [...widget.ledger.accounts];
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Accounts'),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            Expanded(
              child: ListView.separated(
                itemCount: _accounts.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final account = _accounts[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(account.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Rename',
                          onPressed: () => _rename(account),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () => _delete(account),
                          icon: const Icon(Icons.delete_outline, size: 18),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'New account name'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _add, child: const Text('Add')),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.loss)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            widget.ledger.withAccounts(_accounts),
          ),
          child: const Text('Save accounts'),
        ),
      ],
    );
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter an account name.');
      return;
    }
    if (_accounts.any((account) => account.name.toLowerCase() == name.toLowerCase())) {
      setState(() => _error = 'An account with that name already exists.');
      return;
    }
    setState(() {
      _accounts.add(
        Account(
          id: 'acct-${DateTime.now().microsecondsSinceEpoch}',
          name: name,
        ),
      );
      _name.clear();
      _error = null;
    });
  }

  Future<void> _rename(Account account) async {
    final controller = TextEditingController(text: account.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename account'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Account name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    if (_accounts.any(
      (item) => item.id != account.id && item.name.toLowerCase() == name.toLowerCase(),
    )) {
      setState(() => _error = 'An account with that name already exists.');
      return;
    }
    setState(() {
      _accounts = [
        for (final item in _accounts)
          if (item.id == account.id) item.copyWith(name: name) else item,
      ];
      _error = null;
    });
  }

  void _delete(Account account) {
    if (widget.ledger.accountHasEntries(account.id)) {
      setState(() {
        _error = '${account.name} has entries, so it cannot be deleted.';
      });
      return;
    }
    if (_accounts.length == 1) {
      setState(() => _error = 'Keep at least one account.');
      return;
    }
    setState(() {
      _accounts.removeWhere((item) => item.id == account.id);
      _error = null;
    });
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.date,
    required this.onChanged,
    this.label = 'Date',
  });

  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(1990),
          lastDate: DateTime(2100),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Text(formatDate(date)),
      ),
    );
  }
}

const _tradeTypes = [
  LedgerEventType.buyStock,
  LedgerEventType.sellStock,
  LedgerEventType.sellCoveredCall,
  LedgerEventType.buyToCloseCoveredCall,
  LedgerEventType.expireCoveredCall,
  LedgerEventType.assignCoveredCall,
  LedgerEventType.sellPut,
  LedgerEventType.buyToClosePut,
  LedgerEventType.expirePut,
  LedgerEventType.assignPut,
  LedgerEventType.buyCall,
  LedgerEventType.sellCall,
  LedgerEventType.expireLongCall,
  LedgerEventType.buyPut,
  LedgerEventType.sellLongPut,
  LedgerEventType.expireLongPut,
];

String _typeLabel(LedgerEventType type) => switch (type) {
      LedgerEventType.buyStock => 'Buy stock',
      LedgerEventType.sellStock => 'Sell stock',
      LedgerEventType.sellCoveredCall => 'Sell to open covered call',
      LedgerEventType.buyToCloseCoveredCall => 'Buy to close covered call',
      LedgerEventType.expireCoveredCall => 'Covered call expired worthless',
      LedgerEventType.assignCoveredCall => 'Covered call assigned',
      LedgerEventType.sellPut => 'Sell to open put',
      LedgerEventType.buyToClosePut => 'Buy to close put',
      LedgerEventType.expirePut => 'Put expired worthless',
      LedgerEventType.assignPut => 'Put assigned',
      LedgerEventType.buyCall => 'Buy call',
      LedgerEventType.sellCall => 'Sell call',
      LedgerEventType.expireLongCall => 'Long call expired',
      LedgerEventType.buyPut => 'Buy put',
      LedgerEventType.sellLongPut => 'Sell put',
      LedgerEventType.expireLongPut => 'Long put expired',
      _ => type.name,
    };

class _OpenOptionChoice {
  const _OpenOptionChoice({
    required this.option,
    required this.accountId,
    required this.accountName,
    required this.positionName,
  });

  final OpenOption option;
  final String accountId;
  final String accountName;
  final String positionName;
}

String _optionChoiceLabel(
  _OpenOptionChoice choice, {
  required bool includeAccount,
}) {
  final option = choice.option;
  final kind = switch (option.kind) {
    OptionKind.coveredCall => 'Covered call',
    OptionKind.shortPut => 'Short put',
    OptionKind.longCall => 'Long call',
    OptionKind.longPut => 'Long put',
  };
  final expiry = option.expiry == null ? '' : ' · ${formatDate(option.expiry!)}';
  final account = includeAccount ? '${choice.accountName} · ' : '';
  return '$account${option.ticker} · $kind · ${formatShares(option.contracts)} · strike ${formatMoney(option.strike, currency: option.currency)}$expiry';
}

String newEventId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${UniqueKey().hashCode}';
