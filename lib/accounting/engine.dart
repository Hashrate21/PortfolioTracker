import '../models/ledger.dart';
import 'money.dart';

class _CashBook {
  double cad = 0;
  double usd = 0;
  double depositsCad = 0;
  double depositsUsd = 0;
  double withdrawalsCad = 0;
  double withdrawalsUsd = 0;
  double transfersInCad = 0;
  double transfersInUsd = 0;
  double transfersOutCad = 0;
  double transfersOutUsd = 0;
  double convertedOutCad = 0;
  double convertedOutUsd = 0;
  double convertedInCad = 0;
  double convertedInUsd = 0;

  double cash(Currency currency) => currency == Currency.usd ? usd : cad;

  void add(Currency currency, double amount) {
    if (currency == Currency.usd) {
      usd = roundMoney(usd + amount);
    } else {
      cad = roundMoney(cad + amount);
    }
  }
}

class _Position {
  _Position({
    required this.accountId,
    required this.accountName,
    required this.ticker,
    required this.name,
    required this.currency,
  });

  final String accountId;
  String accountName;
  final String ticker;
  String name;
  Currency currency;
  double shares = 0;
  double totalAcb = 0;
  double callAddback = 0;
  double putAddback = 0;
  double cashFlow = 0;
  DateTime? firstBuy;
  DateTime? closedOn;
  final List<OpenOption> openOptions = [];
  final List<HistoryRow> history = [];

  double get acbPerShare => shares == 0 ? 0 : totalAcb / shares;

  PositionSnapshot snapshot({
    required bool closed,
    required String accountName,
  }) {
    return PositionSnapshot(
      accountId: accountId,
      accountName: accountName,
      ticker: ticker,
      name: name,
      currency: currency,
      shares: shares,
      totalAcb: totalAcb,
      callAddback: callAddback,
      putAddback: putAddback,
      cashFlow: cashFlow,
      openOptions: List.unmodifiable(openOptions),
      history: List.unmodifiable(history),
      closed: closed,
      closedOn: closedOn,
      boughtOn: firstBuy,
    );
  }
}

class _CashMove {
  _CashMove({
    required this.eventId,
    required this.date,
    required this.createdAt,
    required this.accountId,
    required this.accountName,
    required this.currency,
    required this.description,
    required this.amount,
    required this.leg,
    this.ticker,
  });

  final String eventId;
  final DateTime date;
  final DateTime createdAt;
  final String accountId;
  final String accountName;
  final Currency currency;
  final String description;
  final double amount;
  final int leg;
  final String? ticker;
}

PortfolioSnapshot computePortfolio(Ledger ledger, {String? accountId}) {
  if (accountId != null && ledger.account(accountId) == null) {
    throw LedgerException('That account is not in this ledger.');
  }
  final accountIds = accountId == null
      ? ledger.accounts.map((account) => account.id).toList()
      : [accountId];
  final parts = [for (final id in accountIds) _computeAccount(ledger, id)];
  if (accountId != null) return parts.first;
  return _mergeAccounts(ledger, parts);
}

/// Statement of every cash movement in [currency], oldest first.
/// The ending balance matches [computePortfolio] cash for the same selection.
CashStatement computeCashStatement(
  Ledger ledger, {
  String? accountId,
  required Currency currency,
}) {
  if (accountId != null && ledger.account(accountId) == null) {
    throw LedgerException('That account is not in this ledger.');
  }
  final accountIds = accountId == null
      ? ledger.accounts.map((account) => account.id).toList()
      : [accountId];
  final movements = <_CashMove>[];
  for (final id in accountIds) {
    _computeAccount(ledger, id, movements: movements);
  }
  final filtered = [
    for (final move in movements)
      if (move.currency == currency) move,
  ]..sort(_compareCashMoves);

  var balance = 0.0;
  final rows = <CashStatementRow>[];
  for (final move in filtered) {
    balance = roundMoney(balance + move.amount);
    rows.add(
      CashStatementRow(
        eventId: move.eventId,
        date: move.date,
        accountId: move.accountId,
        accountName: move.accountName,
        description: move.description,
        amount: move.amount,
        balance: balance,
        ticker: move.ticker,
      ),
    );
  }
  return CashStatement(
    currency: currency,
    accountId: accountId,
    rows: rows,
    endingBalance: balance,
  );
}

/// Deposits and withdrawals in [currency], oldest first.
/// A single account also includes transfers in and out.
/// All accounts leaves transfers out, because they do not change combined net deposits.
/// The ending value matches [computePortfolio] net deposits for the same selection.
DepositStatement computeDepositStatement(
  Ledger ledger, {
  String? accountId,
  required Currency currency,
}) {
  if (accountId != null && ledger.account(accountId) == null) {
    throw LedgerException('That account is not in this ledger.');
  }
  final events = [...ledger.events]
    ..sort((a, b) {
      final byDate = _dateOnly(a.date).compareTo(_dateOnly(b.date));
      if (byDate != 0) return byDate;
      final byCreated = a.createdAt.compareTo(b.createdAt);
      if (byCreated != 0) return byCreated;
      return a.id.compareTo(b.id);
    });

  var deposited = 0.0;
  var withdrawn = 0.0;
  var balance = 0.0;
  final rows = <DepositStatementRow>[];
  for (final event in events) {
    if (event.currency != currency) continue;
    final signed = _depositStatementAmount(event, accountId);
    if (signed == null) continue;
    final rowAccountId =
        event.type == LedgerEventType.transfer && event.toAccountId == accountId
        ? event.toAccountId!
        : event.accountId;
    final account = ledger.account(rowAccountId);
    if (account == null) {
      throw LedgerException('Choose an account for this entry.');
    }
    if (signed > 0) {
      deposited = roundMoney(deposited + signed);
    } else {
      withdrawn = roundMoney(withdrawn - signed);
    }
    balance = roundMoney(balance + signed);
    rows.add(
      DepositStatementRow(
        eventId: event.id,
        date: event.date,
        accountId: account.id,
        accountName: account.name,
        description: _depositStatementDescription(ledger, event, account.id),
        amount: signed,
        balance: balance,
      ),
    );
  }
  return DepositStatement(
    currency: currency,
    accountId: accountId,
    rows: rows,
    totalDeposited: deposited,
    totalWithdrawn: withdrawn,
    endingNetDeposits: balance,
  );
}

double? _depositStatementAmount(LedgerEvent event, String? accountId) {
  switch (event.type) {
    case LedgerEventType.deposit:
      if (accountId != null && event.accountId != accountId) return null;
      return event.amount;
    case LedgerEventType.withdrawal:
      if (accountId != null && event.accountId != accountId) return null;
      return -event.amount;
    case LedgerEventType.transfer:
      if (accountId == null) return null;
      if (event.accountId == accountId) return -event.amount;
      if (event.toAccountId == accountId) return event.amount;
      return null;
    default:
      return null;
  }
}

String _depositStatementDescription(
  Ledger ledger,
  LedgerEvent event,
  String accountId,
) {
  final base = switch (event.type) {
    LedgerEventType.deposit => 'Deposit',
    LedgerEventType.withdrawal => 'Withdrawal',
    LedgerEventType.transfer =>
      event.accountId == accountId
          ? 'Transfer to ${_accountName(ledger, event.toAccountId)}'
          : 'Transfer from ${_accountName(ledger, event.accountId)}',
    _ => event.type.name,
  };
  final note = event.note?.trim();
  if (note == null || note.isEmpty) return base;
  return '$base · $note';
}

int _compareCashMoves(_CashMove a, _CashMove b) {
  final byDate = _dateOnly(a.date).compareTo(_dateOnly(b.date));
  if (byDate != 0) return byDate;
  final byCreated = a.createdAt.compareTo(b.createdAt);
  if (byCreated != 0) return byCreated;
  final byId = a.eventId.compareTo(b.eventId);
  if (byId != 0) return byId;
  final byLeg = a.leg.compareTo(b.leg);
  if (byLeg != 0) return byLeg;
  return a.accountId.compareTo(b.accountId);
}

PortfolioSnapshot _computeAccount(
  Ledger ledger,
  String accountId, {
  List<_CashMove>? movements,
}) {
  final account = ledger.account(accountId)!;
  final events = [...ledger.events]
    ..sort((a, b) {
      final byDate = _dateOnly(a.date).compareTo(_dateOnly(b.date));
      if (byDate != 0) return byDate;
      final byCreated = a.createdAt.compareTo(b.createdAt);
      if (byCreated != 0) return byCreated;
      return a.id.compareTo(b.id);
    });

  final cash = _CashBook();
  final positions = <String, _Position>{};
  final cashEvents = <LedgerEvent>[];

  for (final event in events) {
    _validateCommon(event);
    _validateAccount(ledger, event);
    final outgoing = event.accountId == accountId;
    final incomingTransfer =
        event.type == LedgerEventType.transfer &&
        event.toAccountId == accountId;
    if (!outgoing && !incomingTransfer) continue;
    final beforeCad = cash.cad;
    final beforeUsd = cash.usd;
    switch (event.type) {
      case LedgerEventType.deposit:
        if (event.amount <= 0) {
          throw LedgerException('Enter a deposit amount greater than zero.');
        }
        cash.add(event.currency, event.amount);
        if (event.currency == Currency.usd) {
          cash.depositsUsd = roundMoney(cash.depositsUsd + event.amount);
        } else {
          cash.depositsCad = roundMoney(cash.depositsCad + event.amount);
        }
        cashEvents.add(event);
      case LedgerEventType.withdrawal:
        if (event.amount <= 0) {
          throw LedgerException('Enter a withdrawal amount greater than zero.');
        }
        cash.add(event.currency, -event.amount);
        if (event.currency == Currency.usd) {
          cash.withdrawalsUsd = roundMoney(cash.withdrawalsUsd + event.amount);
        } else {
          cash.withdrawalsCad = roundMoney(cash.withdrawalsCad + event.amount);
        }
        cashEvents.add(event);
      case LedgerEventType.convert:
        _applyConversion(cash, event);
        cashEvents.add(event);
      case LedgerEventType.transfer:
        _applyTransfer(cash, event, accountId);
        cashEvents.add(event);
      case LedgerEventType.marginInterest:
        if (event.amount <= 0) {
          throw LedgerException('Enter an interest amount greater than zero.');
        }
        cash.add(event.currency, -event.amount);
        cashEvents.add(event);
      case LedgerEventType.income:
        cash.add(event.currency, _applyIncome(positions, event));
        cashEvents.add(event);
      case LedgerEventType.buyStock:
        cash.add(event.currency, _applyStockBuy(positions, event));
      case LedgerEventType.sellStock:
        cash.add(event.currency, _applyStockSell(positions, event));
      case LedgerEventType.sellCoveredCall:
        cash.add(event.currency, _applySellCoveredCall(positions, event));
      case LedgerEventType.buyToCloseCoveredCall:
        cash.add(event.currency, _applyBuyToCloseCall(positions, event));
      case LedgerEventType.expireCoveredCall:
        cash.add(event.currency, _applyExpireCall(positions, event));
      case LedgerEventType.assignCoveredCall:
        cash.add(event.currency, _applyAssignCall(positions, event));
      case LedgerEventType.sellPut:
        cash.add(event.currency, _applySellPut(positions, event));
      case LedgerEventType.buyToClosePut:
        cash.add(event.currency, _applyBuyToClosePut(positions, event));
      case LedgerEventType.expirePut:
        cash.add(event.currency, _applyExpirePut(positions, event));
      case LedgerEventType.assignPut:
        cash.add(event.currency, _applyAssignPut(positions, event));
      case LedgerEventType.buyCall:
        cash.add(
          event.currency,
          _applyBuyLong(positions, event, OptionKind.longCall),
        );
      case LedgerEventType.buyPut:
        cash.add(
          event.currency,
          _applyBuyLong(positions, event, OptionKind.longPut),
        );
      case LedgerEventType.sellCall:
        cash.add(
          event.currency,
          _applySellLong(positions, event, OptionKind.longCall),
        );
      case LedgerEventType.sellLongPut:
        cash.add(
          event.currency,
          _applySellLong(positions, event, OptionKind.longPut),
        );
      case LedgerEventType.expireLongCall:
        cash.add(
          event.currency,
          _applyExpireLong(positions, event, OptionKind.longCall),
        );
      case LedgerEventType.expireLongPut:
        cash.add(
          event.currency,
          _applyExpireLong(positions, event, OptionKind.longPut),
        );
    }
    if (movements != null) {
      _collectCashMoves(
        movements,
        ledger: ledger,
        event: event,
        account: account,
        beforeCad: beforeCad,
        beforeUsd: beforeUsd,
        cash: cash,
      );
    }
  }

  final snapshots = <PositionSnapshot>[];
  for (final position in positions.values) {
    final closed = position.shares == 0 && position.openOptions.isEmpty;
    if (closed) {
      position.closedOn ??= position.history.isEmpty
          ? null
          : position.history.last.date;
    }
    snapshots.add(position.snapshot(closed: closed, accountName: account.name));
  }
  snapshots.sort((a, b) => a.ticker.compareTo(b.ticker));

  return PortfolioSnapshot(
    cad: _totals(Currency.cad, cash, snapshots),
    usd: _totals(Currency.usd, cash, snapshots),
    positions: snapshots,
    cashEvents: cashEvents,
    accounts: ledger.accounts,
    accountId: accountId,
  );
}

PortfolioSnapshot _mergeAccounts(Ledger ledger, List<PortfolioSnapshot> parts) {
  var cad = parts.first.cad;
  var usd = parts.first.usd;
  final positions = <PositionSnapshot>[];
  final cashEvents = <LedgerEvent>[];
  final seen = <String>{};
  for (final part in parts) {
    if (part != parts.first) {
      cad = cad.plus(part.cad);
      usd = usd.plus(part.usd);
    }
    positions.addAll(part.positions);
    for (final event in part.cashEvents) {
      if (seen.add(event.id)) cashEvents.add(event);
    }
  }
  positions.sort((a, b) {
    final byTicker = a.ticker.compareTo(b.ticker);
    if (byTicker != 0) return byTicker;
    return a.accountName.compareTo(b.accountName);
  });
  return PortfolioSnapshot(
    cad: cad,
    usd: usd,
    positions: positions,
    cashEvents: cashEvents,
    accounts: ledger.accounts,
  );
}

CurrencyTotals _totals(
  Currency currency,
  _CashBook cash,
  List<PositionSnapshot> positions,
) {
  final open = positions.where(
    (position) => position.isOpenHolding && position.currency == currency,
  );
  final inCurrency = positions.where(
    (position) => position.currency == currency,
  );
  return CurrencyTotals(
    currency: currency,
    cash: cash.cash(currency),
    netDeposits: currency == Currency.usd
        ? roundMoney(
            cash.depositsUsd -
                cash.withdrawalsUsd +
                cash.transfersInUsd -
                cash.transfersOutUsd,
          )
        : roundMoney(
            cash.depositsCad -
                cash.withdrawalsCad +
                cash.transfersInCad -
                cash.transfersOutCad,
          ),
    openAcb: open.fold(0, (sum, position) => sum + position.totalAcb),
    premiumAddback: open.fold(
      0,
      (sum, position) => sum + position.premiumAddback,
    ),
    putPremiumAddback: open.fold(
      0,
      (sum, position) => sum + position.putAddback,
    ),
    callPremiumAddback: open.fold(
      0,
      (sum, position) => sum + position.callAddback,
    ),
    longOptionCost: inCurrency.fold(
      0,
      (sum, position) => sum + position.longOptionCost,
    ),
    convertedOut: currency == Currency.usd
        ? cash.convertedOutUsd
        : cash.convertedOutCad,
    convertedIn: currency == Currency.usd
        ? cash.convertedInUsd
        : cash.convertedInCad,
  );
}

void _applyTransfer(_CashBook cash, LedgerEvent event, String accountId) {
  final to = event.toAccountId;
  if (to == null || to == event.accountId) {
    throw LedgerException('Choose a different account to transfer into.');
  }
  if (event.amount <= 0) {
    throw LedgerException('Enter a transfer amount greater than zero.');
  }
  if (event.accountId == accountId) {
    cash.add(event.currency, -event.amount);
    if (event.currency == Currency.usd) {
      cash.transfersOutUsd = roundMoney(cash.transfersOutUsd + event.amount);
    } else {
      cash.transfersOutCad = roundMoney(cash.transfersOutCad + event.amount);
    }
  }
  if (to == accountId) {
    cash.add(event.currency, event.amount);
    if (event.currency == Currency.usd) {
      cash.transfersInUsd = roundMoney(cash.transfersInUsd + event.amount);
    } else {
      cash.transfersInCad = roundMoney(cash.transfersInCad + event.amount);
    }
  }
}

void _validateAccount(Ledger ledger, LedgerEvent event) {
  if (ledger.account(event.accountId) == null) {
    throw LedgerException('Choose an account for this entry.');
  }
  if (event.type == LedgerEventType.transfer) {
    final to = event.toAccountId;
    if (to == null || ledger.account(to) == null) {
      throw LedgerException('Choose the account this transfer goes to.');
    }
  }
}

void _applyConversion(_CashBook cash, LedgerEvent event) {
  final to = event.toCurrency;
  if (to == null || to == event.currency) {
    throw LedgerException('Choose the other currency for this conversion.');
  }
  if (event.amount <= 0 || event.amountIn <= 0) {
    throw LedgerException('Enter both the amount out and the amount in.');
  }
  cash.add(event.currency, -event.amount);
  cash.add(to, event.amountIn);
  if (event.currency == Currency.usd) {
    cash.convertedOutUsd = roundMoney(cash.convertedOutUsd + event.amount);
  } else {
    cash.convertedOutCad = roundMoney(cash.convertedOutCad + event.amount);
  }
  if (to == Currency.usd) {
    cash.convertedInUsd = roundMoney(cash.convertedInUsd + event.amountIn);
  } else {
    cash.convertedInCad = roundMoney(cash.convertedInCad + event.amountIn);
  }
}

double _applyIncome(Map<String, _Position> positions, LedgerEvent event) {
  if (event.amount <= 0) {
    throw LedgerException('Enter an income amount greater than zero.');
  }
  final cash = roundMoney(event.amount);
  if (!event.isLinkedIncome) return cash;
  final position = _ensurePosition(positions, event);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(position, event, cash, 'Income', event.incomeDisplayLabel, '—');
  return cash;
}

double _applyStockBuy(Map<String, _Position> positions, LedgerEvent event) {
  _requireTicker(event);
  _requirePositive(event.shares, 'Enter the number of shares.');
  _requireNonNegative(event.pricePerShare, 'Enter the price per share.');
  final position = _ensurePosition(positions, event);
  final cost = roundMoney(event.shares * event.pricePerShare);
  final commission = roundMoney(event.commission);
  position.shares += event.shares;
  position.totalAcb = roundMoney(position.totalAcb + cost);
  position.firstBuy ??= event.date;
  final cash = roundMoney(-(cost + commission));
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Buy',
    '${formatShares(event.shares)} shares',
    _price(event),
  );
  return cash;
}

double _applyStockSell(Map<String, _Position> positions, LedgerEvent event) {
  final position = _requireShares(positions, event, event.shares);
  final proceeds = roundMoney(event.shares * event.pricePerShare);
  final commission = roundMoney(event.commission);
  _reduceShares(position, event.shares);
  final cash = roundMoney(proceeds - commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Sell',
    '${formatShares(event.shares)} shares',
    _price(event),
  );
  return cash;
}

double _applySellCoveredCall(
  Map<String, _Position> positions,
  LedgerEvent event,
) {
  final covered = _optionShares(event);
  final position = _requireShares(positions, event, covered);
  final alreadyCovered = position.openOptions
      .where((option) => option.kind == OptionKind.coveredCall)
      .fold(0.0, (sum, option) => sum + option.sharesCovered);
  if (alreadyCovered + covered - position.shares > 0.000001) {
    throw LedgerException(
      '${position.ticker} does not have enough uncovered shares for this call.',
    );
  }
  final premium = roundMoney(covered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  position.totalAcb = roundMoney(position.totalAcb - premium);
  position.callAddback = roundMoney(position.callAddback + premium);
  position.openOptions.add(
    _openOption(position, event, OptionKind.coveredCall, covered, premium),
  );
  final cash = roundMoney(premium - commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Sell to open',
    _optionDetail(event.contracts, 'covered call'),
    _price(event),
  );
  return cash;
}

double _applyBuyToCloseCall(
  Map<String, _Position> positions,
  LedgerEvent event,
) {
  final position = _requirePosition(positions, event);
  final option = _takeOption(position, event, OptionKind.coveredCall);
  final buyback = roundMoney(option.sharesCovered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  option.buyback = buyback;
  position.totalAcb = roundMoney(position.totalAcb + buyback);
  position.callAddback = roundMoney(position.callAddback - buyback);
  final cash = roundMoney(-(buyback + commission));
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Buy to close',
    _optionDetail(option.contracts, 'covered call'),
    _price(event),
  );
  return cash;
}

double _applyExpireCall(Map<String, _Position> positions, LedgerEvent event) {
  final position = _requirePosition(positions, event);
  _takeOption(position, event, OptionKind.coveredCall);
  final cash = roundMoney(-event.commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(position, event, cash, 'Expired', 'Call expired worthless', '—');
  return cash;
}

double _applyAssignCall(Map<String, _Position> positions, LedgerEvent event) {
  final position = _requirePosition(positions, event);
  final option = _takeOption(position, event, OptionKind.coveredCall);
  final strike = event.strike > 0 ? event.strike : option.strike;
  final proceeds = roundMoney(option.sharesCovered * strike);
  final commission = roundMoney(event.commission);
  _reduceShares(position, option.sharesCovered);
  final cash = roundMoney(proceeds - commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Assigned',
    'Called away ${formatShares(option.sharesCovered)} shares',
    formatMoney(strike, currency: event.currency),
  );
  return cash;
}

double _applySellPut(Map<String, _Position> positions, LedgerEvent event) {
  _requireTicker(event);
  final covered = _optionShares(event);
  _requirePositive(covered, 'Enter the shares covered by the put.');
  _requireNonNegative(event.pricePerShare, 'Enter the premium per share.');
  final position = _ensurePosition(positions, event);
  final premium = roundMoney(covered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  position.openOptions.add(
    _openOption(position, event, OptionKind.shortPut, covered, premium),
  );
  final cash = roundMoney(premium - commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Sell to open',
    _optionDetail(event.contracts, 'put'),
    _price(event),
  );
  return cash;
}

double _applyBuyToClosePut(
  Map<String, _Position> positions,
  LedgerEvent event,
) {
  final position = _requirePosition(positions, event);
  final option = _takeOption(position, event, OptionKind.shortPut);
  final buyback = roundMoney(option.sharesCovered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  option.buyback = buyback;
  final cash = roundMoney(-(buyback + commission));
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Buy to close',
    _optionDetail(option.contracts, 'put'),
    _price(event),
  );
  return cash;
}

double _applyExpirePut(Map<String, _Position> positions, LedgerEvent event) {
  final position = _requirePosition(positions, event);
  _takeOption(position, event, OptionKind.shortPut);
  final cash = roundMoney(-event.commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(position, event, cash, 'Expired', 'Put expired worthless', '—');
  return cash;
}

double _applyAssignPut(Map<String, _Position> positions, LedgerEvent event) {
  final position = _requirePosition(positions, event);
  final option = _takeOption(position, event, OptionKind.shortPut);
  final strike = event.strike > 0 ? event.strike : option.strike;
  final cost = roundMoney(option.sharesCovered * strike);
  final commission = roundMoney(event.commission);
  position.shares += option.sharesCovered;
  position.totalAcb = roundMoney(position.totalAcb + cost - option.netPremium);
  position.putAddback = roundMoney(position.putAddback + option.netPremium);
  position.firstBuy ??= event.date;
  final cash = roundMoney(-(cost + commission));
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Assigned',
    'Put assigned, ${formatShares(option.sharesCovered)} shares',
    formatMoney(strike, currency: event.currency),
  );
  return cash;
}

double _applyBuyLong(
  Map<String, _Position> positions,
  LedgerEvent event,
  OptionKind kind,
) {
  _requireTicker(event);
  final covered = _optionShares(event);
  _requirePositive(covered, 'Enter the shares covered by the option.');
  _requireNonNegative(event.pricePerShare, 'Enter the premium per share.');
  final position = _ensurePosition(positions, event);
  final premium = roundMoney(covered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  final label = kind == OptionKind.longCall ? 'call' : 'put';
  position.openOptions.add(
    _openOption(position, event, kind, covered, premium),
  );
  final cash = roundMoney(-(premium + commission));
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Buy to open',
    _optionDetail(event.contracts, label),
    _price(event),
  );
  return cash;
}

double _applySellLong(
  Map<String, _Position> positions,
  LedgerEvent event,
  OptionKind kind,
) {
  final position = _requirePosition(positions, event);
  final option = _takeOption(position, event, kind);
  final proceeds = roundMoney(option.sharesCovered * event.pricePerShare);
  final commission = roundMoney(event.commission);
  final label = kind == OptionKind.longCall ? 'call' : 'put';
  final cash = roundMoney(proceeds - commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  _record(
    position,
    event,
    cash,
    'Sell to close',
    _optionDetail(option.contracts, label),
    _price(event),
  );
  return cash;
}

double _applyExpireLong(
  Map<String, _Position> positions,
  LedgerEvent event,
  OptionKind kind,
) {
  final position = _requirePosition(positions, event);
  _takeOption(position, event, kind);
  final cash = roundMoney(-event.commission);
  position.cashFlow = roundMoney(position.cashFlow + cash);
  final label = kind == OptionKind.longCall ? 'Call' : 'Put';
  _record(position, event, cash, 'Expired', '$label expired', '—');
  return cash;
}

OpenOption _openOption(
  _Position position,
  LedgerEvent event,
  OptionKind kind,
  double covered,
  double premium,
) {
  return OpenOption(
    id: event.id,
    kind: kind,
    ticker: position.ticker,
    currency: event.currency,
    sharesCovered: covered,
    contracts: event.contracts,
    sharesPerContract: event.sharesPerContract,
    premiumPerShare: event.pricePerShare,
    strike: event.strike,
    expiry: event.expiry,
    openedOn: event.date,
    premium: premium,
  );
}

void _reduceShares(_Position position, double sharesSold) {
  if (sharesSold - position.shares > 0.000001) {
    throw LedgerException(
      '${position.ticker} does not have ${formatShares(sharesSold)} shares to close.',
    );
  }
  final before = position.shares;
  if ((before - sharesSold).abs() < 0.000001) {
    position.shares = 0;
    position.totalAcb = 0;
    position.callAddback = 0;
    position.putAddback = 0;
    return;
  }
  final remaining = before - sharesSold;
  final keep = remaining / before;
  position.shares = remaining;
  position.totalAcb = roundMoney(position.totalAcb * keep);
  position.callAddback = roundMoney(position.callAddback * keep);
  position.putAddback = roundMoney(position.putAddback * keep);
}

OpenOption _takeOption(_Position position, LedgerEvent event, OptionKind kind) {
  final matches = position.openOptions
      .where((option) => option.kind == kind)
      .toList();
  if (matches.isEmpty) {
    throw LedgerException(
      '${position.ticker} has no open ${_kindLabel(kind)} to close.',
    );
  }
  OpenOption chosen;
  if (event.optionId != null) {
    chosen = matches.firstWhere(
      (option) => option.id == event.optionId,
      orElse: () => throw LedgerException('That option is no longer open.'),
    );
  } else if (event.strike > 0) {
    final strikeMatches = matches
        .where((option) => (option.strike - event.strike).abs() < 0.000001)
        .toList();
    chosen = (strikeMatches.isEmpty ? matches : strikeMatches).first;
  } else {
    chosen = matches.first;
  }
  position.openOptions.remove(chosen);
  return chosen;
}

_Position _requireShares(
  Map<String, _Position> positions,
  LedgerEvent event,
  double shares,
) {
  final position = _requirePosition(positions, event);
  if (shares <= 0) {
    throw LedgerException('Enter a share quantity greater than zero.');
  }
  if (position.shares + 0.000001 < shares) {
    throw LedgerException(
      '${position.ticker} only has ${formatShares(position.shares)} shares.',
    );
  }
  return position;
}

_Position _requirePosition(
  Map<String, _Position> positions,
  LedgerEvent event,
) {
  _requireTicker(event);
  final ticker = event.ticker!.trim().toUpperCase();
  final position = positions[ticker];
  if (position == null) {
    throw LedgerException('No position exists for $ticker yet.');
  }
  _requireMatchingCurrency(position, event);
  return position;
}

_Position _ensurePosition(Map<String, _Position> positions, LedgerEvent event) {
  _requireTicker(event);
  final ticker = event.ticker!.trim().toUpperCase();
  final existing = positions[ticker];
  if (existing != null) {
    _requireMatchingCurrency(existing, event);
    if (event.name != null && event.name!.trim().isNotEmpty) {
      existing.name = event.name!.trim();
    }
    return existing;
  }
  final name = (event.name == null || event.name!.trim().isEmpty)
      ? ticker
      : event.name!.trim();
  final position = _Position(
    accountId: event.accountId,
    accountName: '',
    ticker: ticker,
    name: name,
    currency: event.currency,
  );
  positions[ticker] = position;
  return position;
}

void _requireMatchingCurrency(_Position position, LedgerEvent event) {
  if (position.currency != event.currency) {
    throw LedgerException(
      '${position.ticker} is a ${currencyCode(position.currency)} position.',
    );
  }
}

void _record(
  _Position position,
  LedgerEvent event,
  double cash,
  String action,
  String details,
  String priceLabel,
) {
  position.history.add(
    HistoryRow(
      eventId: event.id,
      date: event.date,
      action: action,
      details: details,
      priceLabel: priceLabel,
      cash: cash,
      acbPerShare: position.shares == 0 ? null : position.acbPerShare,
      totalAcb: position.totalAcb,
      currency: position.currency,
    ),
  );
}

void _validateCommon(LedgerEvent event) {
  if (event.commission < 0) {
    throw LedgerException('Commission cannot be negative.');
  }
}

void _requireTicker(LedgerEvent event) {
  if (event.ticker == null || event.ticker!.trim().isEmpty) {
    throw LedgerException('Enter a ticker.');
  }
}

void _requirePositive(double value, String message) {
  if (value <= 0) throw LedgerException(message);
}

void _requireNonNegative(double value, String message) {
  if (value < 0) throw LedgerException(message);
}

double _optionShares(LedgerEvent event) {
  final covered = event.sharesCovered;
  if (covered <= 0) {
    throw LedgerException('Enter the contracts and shares per contract.');
  }
  return covered;
}

String _price(LedgerEvent event) =>
    formatMoney(event.pricePerShare, currency: event.currency);

String _optionDetail(double contracts, String label) {
  final count = formatShares(contracts);
  final noun = contracts == 1 ? label : '${label}s';
  return '$count $noun';
}

String _kindLabel(OptionKind kind) => switch (kind) {
  OptionKind.coveredCall => 'covered call',
  OptionKind.shortPut => 'short put',
  OptionKind.longCall => 'long call',
  OptionKind.longPut => 'long put',
};

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

void _collectCashMoves(
  List<_CashMove> movements, {
  required Ledger ledger,
  required LedgerEvent event,
  required Account account,
  required double beforeCad,
  required double beforeUsd,
  required _CashBook cash,
}) {
  for (final currency in Currency.values) {
    final before = currency == Currency.usd ? beforeUsd : beforeCad;
    final delta = roundMoney(cash.cash(currency) - before);
    final ticker = _moveTicker(ledger, event);
    final commission = roundMoney(event.commission);
    final splitCommission =
        currency == event.currency &&
        commission > 0 &&
        _appliesCommission(event.type);
    if (delta == 0 && !splitCommission) continue;
    if (splitCommission) {
      final gross = roundMoney(delta + commission);
      if (gross != 0) {
        movements.add(
          _cashMove(
            event: event,
            account: account,
            currency: currency,
            description: _cashMoveDescription(ledger, event, account.id),
            amount: gross,
            leg: 0,
            ticker: ticker,
          ),
        );
      }
      movements.add(
        _cashMove(
          event: event,
          account: account,
          currency: currency,
          description: 'Commission',
          amount: -commission,
          leg: 1,
          ticker: ticker,
        ),
      );
      continue;
    }
    final incomingTransfer =
        event.type == LedgerEventType.transfer &&
        event.toAccountId == account.id;
    movements.add(
      _cashMove(
        event: event,
        account: account,
        currency: currency,
        description: _cashMoveDescription(ledger, event, account.id),
        amount: delta,
        leg: incomingTransfer ? 1 : 0,
        ticker: ticker,
      ),
    );
  }
}

_CashMove _cashMove({
  required LedgerEvent event,
  required Account account,
  required Currency currency,
  required String description,
  required double amount,
  required int leg,
  required String? ticker,
}) {
  return _CashMove(
    eventId: event.id,
    date: event.date,
    createdAt: event.createdAt,
    accountId: account.id,
    accountName: account.name,
    currency: currency,
    description: description,
    amount: amount,
    leg: leg,
    ticker: ticker,
  );
}

bool _appliesCommission(LedgerEventType type) => switch (type) {
  LedgerEventType.buyStock ||
  LedgerEventType.sellStock ||
  LedgerEventType.sellCoveredCall ||
  LedgerEventType.buyToCloseCoveredCall ||
  LedgerEventType.expireCoveredCall ||
  LedgerEventType.assignCoveredCall ||
  LedgerEventType.sellPut ||
  LedgerEventType.buyToClosePut ||
  LedgerEventType.expirePut ||
  LedgerEventType.assignPut ||
  LedgerEventType.buyCall ||
  LedgerEventType.sellCall ||
  LedgerEventType.expireLongCall ||
  LedgerEventType.buyPut ||
  LedgerEventType.sellLongPut ||
  LedgerEventType.expireLongPut => true,
  _ => false,
};

LedgerEvent? _eventById(Ledger ledger, String? id) {
  if (id == null) return null;
  for (final event in ledger.events) {
    if (event.id == id) return event;
  }
  return null;
}

String? _moveTicker(Ledger ledger, LedgerEvent event) {
  final direct = event.ticker?.trim();
  if (direct != null && direct.isNotEmpty) return direct.toUpperCase();
  final open = _eventById(ledger, event.optionId);
  final fromOpen = open?.ticker?.trim();
  if (fromOpen != null && fromOpen.isNotEmpty) return fromOpen.toUpperCase();
  return null;
}

String _accountName(Ledger ledger, String? accountId) {
  if (accountId == null) return '';
  return ledger.account(accountId)?.name ?? accountId;
}

String _cashMoveDescription(
  Ledger ledger,
  LedgerEvent event,
  String accountId,
) {
  final ticker = _moveTicker(ledger, event) ?? '';
  final open = _eventById(ledger, event.optionId);
  final contracts = event.contracts > 0
      ? event.contracts
      : (open?.contracts ?? 0);
  final strike = event.strike > 0 ? event.strike : (open?.strike ?? 0);
  final assignedShares = open?.sharesCovered ?? 0;
  String px(double value) => formatMoney(value);
  String withNote(String text) {
    final note = event.note?.trim();
    if (note == null || note.isEmpty) return text;
    return '$text · $note';
  }

  return switch (event.type) {
    LedgerEventType.deposit => withNote('Deposit'),
    LedgerEventType.withdrawal => withNote('Withdrawal'),
    LedgerEventType.marginInterest => withNote('Margin interest'),
    LedgerEventType.income => withNote(
      ticker.isEmpty
          ? event.incomeDisplayLabel
          : '${event.incomeDisplayLabel} $ticker',
    ),
    LedgerEventType.convert => withNote(
      'Converted ${currencyCode(event.currency)}→${currencyCode(event.toCurrency ?? event.currency)}',
    ),
    LedgerEventType.transfer => withNote(
      event.accountId == accountId
          ? 'Transfer to ${_accountName(ledger, event.toAccountId)}'
          : 'Transfer from ${_accountName(ledger, event.accountId)}',
    ),
    LedgerEventType.buyStock =>
      'Bought $ticker ${formatShares(event.shares)} sh @ ${px(event.pricePerShare)}',
    LedgerEventType.sellStock =>
      'Sold $ticker ${formatShares(event.shares)} sh @ ${px(event.pricePerShare)}',
    LedgerEventType.sellCoveredCall =>
      'Sold call $ticker ${formatShares(contracts)} × ${px(strike)} @ ${px(event.pricePerShare)}',
    LedgerEventType.sellPut =>
      'Sold put $ticker ${formatShares(contracts)} × ${px(strike)} @ ${px(event.pricePerShare)}',
    LedgerEventType.buyToCloseCoveredCall =>
      'Bought to close call $ticker ${formatShares(contracts)} @ ${px(event.pricePerShare)}',
    LedgerEventType.buyToClosePut =>
      'Bought to close put $ticker ${formatShares(contracts)} @ ${px(event.pricePerShare)}',
    LedgerEventType.assignPut =>
      'Assigned $ticker ${formatShares(assignedShares)} sh @ ${px(strike)}',
    LedgerEventType.assignCoveredCall =>
      'Called away $ticker ${formatShares(assignedShares)} sh @ ${px(strike)}',
    LedgerEventType.buyCall =>
      'Bought call $ticker ${formatShares(contracts)} × ${px(strike)} @ ${px(event.pricePerShare)}',
    LedgerEventType.buyPut =>
      'Bought put $ticker ${formatShares(contracts)} × ${px(strike)} @ ${px(event.pricePerShare)}',
    LedgerEventType.sellCall =>
      'Sold call $ticker ${formatShares(contracts)} @ ${px(event.pricePerShare)}',
    LedgerEventType.sellLongPut =>
      'Sold put $ticker ${formatShares(contracts)} @ ${px(event.pricePerShare)}',
    LedgerEventType.expireCoveredCall ||
    LedgerEventType.expirePut ||
    LedgerEventType.expireLongCall ||
    LedgerEventType.expireLongPut => 'Commission',
  };
}
