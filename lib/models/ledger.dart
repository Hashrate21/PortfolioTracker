enum Currency { cad, usd }

enum LedgerEventType {
  deposit,
  withdrawal,
  convert,
  transfer,
  marginInterest,
  income,
  buyStock,
  sellStock,
  sellCoveredCall,
  buyToCloseCoveredCall,
  expireCoveredCall,
  assignCoveredCall,
  sellPut,
  buyToClosePut,
  expirePut,
  assignPut,
  buyCall,
  sellCall,
  expireLongCall,
  buyPut,
  sellLongPut,
  expireLongPut,
}

enum OptionKind { coveredCall, shortPut, longCall, longPut }

enum IncomeKind { securitiesLendingRebate, dividend, interest, other }

String incomeKindLabel(IncomeKind kind) => switch (kind) {
  IncomeKind.securitiesLendingRebate => 'Securities lending rebate',
  IncomeKind.dividend => 'Dividend',
  IncomeKind.interest => 'Interest',
  IncomeKind.other => 'Other',
};

const marginAccountId = 'margin';
const tfsaAccountId = 'tfsa';
const rspAccountId = 'rsp';

class Account {
  const Account({required this.id, required this.name});

  final String id;
  final String name;

  Account copyWith({String? name}) => Account(id: id, name: name ?? this.name);

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  factory Account.fromJson(Map<String, Object?> json) {
    return Account(id: json['id']! as String, name: json['name']! as String);
  }
}

const defaultAccounts = [
  Account(id: marginAccountId, name: 'Margin'),
  Account(id: tfsaAccountId, name: 'TFSA'),
  Account(id: rspAccountId, name: 'RSP'),
];

class LedgerException implements Exception {
  LedgerException(this.message);
  final String message;

  @override
  String toString() => message;
}

class LedgerEvent {
  LedgerEvent({
    required this.id,
    required this.type,
    required this.date,
    required this.createdAt,
    this.accountId = marginAccountId,
    this.toAccountId,
    this.ticker,
    this.name,
    this.currency = Currency.cad,
    this.shares = 0,
    this.contracts = 0,
    this.sharesPerContract = 100,
    this.pricePerShare = 0,
    this.strike = 0,
    this.expiry,
    this.commission = 0,
    this.amount = 0,
    this.toCurrency,
    this.amountIn = 0,
    this.note,
    this.optionId,
    this.incomeKind,
    this.incomeLabel,
  });

  final String id;
  final LedgerEventType type;
  final DateTime date;
  final DateTime createdAt;
  final String accountId;
  final String? toAccountId;
  final String? ticker;
  final String? name;
  final Currency currency;
  final double shares;
  final double contracts;
  final double sharesPerContract;
  final double pricePerShare;
  final double strike;
  final DateTime? expiry;
  final double commission;
  final double amount;
  final Currency? toCurrency;
  final double amountIn;
  final String? note;
  final String? optionId;
  final IncomeKind? incomeKind;
  final String? incomeLabel;

  double get sharesCovered => contracts * sharesPerContract;

  bool get isCashMovement =>
      type == LedgerEventType.deposit ||
      type == LedgerEventType.withdrawal ||
      type == LedgerEventType.convert ||
      type == LedgerEventType.transfer ||
      type == LedgerEventType.marginInterest ||
      type == LedgerEventType.income;

  bool get isLinkedIncome =>
      type == LedgerEventType.income &&
      ticker != null &&
      ticker!.trim().isNotEmpty;

  String get incomeDisplayLabel {
    final custom = incomeLabel?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final kind = incomeKind;
    if (kind == null) return 'Income';
    return incomeKindLabel(kind);
  }

  bool involvesAccount(String id) => accountId == id || toAccountId == id;

  LedgerEvent copyWith({
    String? accountId,
    String? toAccountId,
    DateTime? date,
    String? ticker,
    String? name,
    Currency? currency,
    double? shares,
    double? contracts,
    double? sharesPerContract,
    double? pricePerShare,
    double? strike,
    DateTime? expiry,
    double? commission,
    double? amount,
    Currency? toCurrency,
    double? amountIn,
    String? note,
    String? optionId,
    IncomeKind? incomeKind,
    String? incomeLabel,
    bool clearNote = false,
    bool clearTicker = false,
    bool clearName = false,
  }) {
    return LedgerEvent(
      id: id,
      type: type,
      date: date ?? this.date,
      createdAt: createdAt,
      accountId: accountId ?? this.accountId,
      toAccountId: toAccountId ?? this.toAccountId,
      ticker: clearTicker ? null : (ticker ?? this.ticker),
      name: clearName ? null : (name ?? this.name),
      currency: currency ?? this.currency,
      shares: shares ?? this.shares,
      contracts: contracts ?? this.contracts,
      sharesPerContract: sharesPerContract ?? this.sharesPerContract,
      pricePerShare: pricePerShare ?? this.pricePerShare,
      strike: strike ?? this.strike,
      expiry: expiry ?? this.expiry,
      commission: commission ?? this.commission,
      amount: amount ?? this.amount,
      toCurrency: toCurrency ?? this.toCurrency,
      amountIn: amountIn ?? this.amountIn,
      note: clearNote ? null : (note ?? this.note),
      optionId: optionId ?? this.optionId,
      incomeKind: incomeKind ?? this.incomeKind,
      incomeLabel: incomeLabel ?? this.incomeLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'date': date.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'accountId': accountId,
    'toAccountId': toAccountId,
    'ticker': ticker,
    'name': name,
    'currency': currency.name,
    'shares': shares,
    'contracts': contracts,
    'sharesPerContract': sharesPerContract,
    'pricePerShare': pricePerShare,
    'strike': strike,
    'expiry': expiry?.toIso8601String(),
    'commission': commission,
    'amount': amount,
    'toCurrency': toCurrency?.name,
    'amountIn': amountIn,
    'note': note,
    'optionId': optionId,
    'incomeKind': incomeKind?.name,
    'incomeLabel': incomeLabel,
  };

  factory LedgerEvent.fromJson(
    Map<String, Object?> json, {
    String fallbackAccountId = marginAccountId,
  }) {
    final type = LedgerEventType.values.byName(json['type']! as String);
    final legacyCadAmount = (json['amountCad'] as num?)?.toDouble();
    final amount = (json['amount'] as num?)?.toDouble() ?? legacyCadAmount ?? 0;
    final currencyName = json['currency'] as String?;
    final currency = currencyName == null
        ? Currency.cad
        : Currency.values.byName(currencyName);
    final accountId = (json['accountId'] as String?)?.trim();
    return LedgerEvent(
      id: json['id']! as String,
      type: type,
      date: DateTime.parse(json['date']! as String),
      createdAt: DateTime.parse(json['createdAt']! as String),
      accountId: (accountId == null || accountId.isEmpty)
          ? fallbackAccountId
          : accountId,
      toAccountId: json['toAccountId'] as String?,
      ticker: json['ticker'] as String?,
      name: json['name'] as String?,
      currency: currency,
      shares: (json['shares'] as num?)?.toDouble() ?? 0,
      contracts: (json['contracts'] as num?)?.toDouble() ?? 0,
      sharesPerContract: (json['sharesPerContract'] as num?)?.toDouble() ?? 100,
      pricePerShare: (json['pricePerShare'] as num?)?.toDouble() ?? 0,
      strike: (json['strike'] as num?)?.toDouble() ?? 0,
      expiry: json['expiry'] == null
          ? null
          : DateTime.parse(json['expiry']! as String),
      commission: (json['commission'] as num?)?.toDouble() ?? 0,
      amount: amount,
      toCurrency: json['toCurrency'] == null
          ? null
          : Currency.values.byName(json['toCurrency']! as String),
      amountIn: (json['amountIn'] as num?)?.toDouble() ?? 0,
      note: json['note'] as String?,
      optionId: json['optionId'] as String?,
      incomeKind: _incomeKindFromJson(json['incomeKind']),
      incomeLabel: json['incomeLabel'] as String?,
    );
  }
}

IncomeKind? _incomeKindFromJson(Object? raw) {
  if (raw is! String || raw.isEmpty) return null;
  for (final kind in IncomeKind.values) {
    if (kind.name == raw) return kind;
  }
  return IncomeKind.other;
}

class Ledger {
  Ledger({List<Account>? accounts, List<LedgerEvent>? events})
    : accounts = List.of(accounts ?? defaultAccounts),
      events = List.of(events ?? const []);

  final List<Account> accounts;
  final List<LedgerEvent> events;

  Account? account(String id) {
    for (final account in accounts) {
      if (account.id == id) return account;
    }
    return null;
  }

  String accountName(String id) => account(id)?.name ?? id;

  bool accountHasEntries(String id) =>
      events.any((event) => event.involvesAccount(id));

  Ledger copyWithEvent(LedgerEvent event) =>
      Ledger(accounts: accounts, events: [...events, event]);

  Ledger replaceEvent(LedgerEvent event) => Ledger(
    accounts: accounts,
    events: [
      for (final existing in events)
        if (existing.id == event.id) event else existing,
    ],
  );

  Ledger withoutEvent(String id) => Ledger(
    accounts: accounts,
    events: events.where((event) => event.id != id).toList(),
  );

  Ledger withAccounts(List<Account> next) =>
      Ledger(accounts: next, events: events);

  Map<String, Object?> toJson() => {
    'version': 3,
    'accounts': accounts.map((account) => account.toJson()).toList(),
    'events': events.map((event) => event.toJson()).toList(),
  };

  factory Ledger.fromJson(Map<String, Object?> json) {
    final rawAccounts = json['accounts'];
    final accounts = <Account>[];
    if (rawAccounts is List && rawAccounts.isNotEmpty) {
      for (final raw in rawAccounts) {
        accounts.add(Account.fromJson(Map<String, Object?>.from(raw as Map)));
      }
    } else {
      accounts.addAll(defaultAccounts);
    }
    if (!accounts.any((account) => account.id == marginAccountId)) {
      accounts.insert(0, const Account(id: marginAccountId, name: 'Margin'));
    }
    final fallback = accounts.any((account) => account.id == marginAccountId)
        ? marginAccountId
        : accounts.first.id;
    final rawEvents = (json['events'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final events = rawEvents
        .map(
          (event) => LedgerEvent.fromJson(
            Map<String, Object?>.from(event),
            fallbackAccountId: fallback,
          ),
        )
        .toList();
    for (final event in events) {
      if (!accounts.any((account) => account.id == event.accountId)) {
        accounts.add(Account(id: event.accountId, name: event.accountId));
      }
      final toId = event.toAccountId;
      if (toId != null && !accounts.any((account) => account.id == toId)) {
        accounts.add(Account(id: toId, name: toId));
      }
    }
    return Ledger(accounts: accounts, events: events);
  }
}

class OpenOption {
  OpenOption({
    required this.id,
    required this.kind,
    required this.ticker,
    required this.currency,
    required this.sharesCovered,
    required this.contracts,
    required this.sharesPerContract,
    required this.premiumPerShare,
    required this.strike,
    required this.openedOn,
    required this.premium,
    this.expiry,
    this.buyback = 0,
  });

  final String id;
  final OptionKind kind;
  final String ticker;
  final Currency currency;
  final double sharesCovered;
  final double contracts;
  final double sharesPerContract;
  final double premiumPerShare;
  final double strike;
  final DateTime? expiry;
  final DateTime openedOn;
  final double premium;
  double buyback;

  double get netPremium => premium - buyback;
}

class HistoryRow {
  HistoryRow({
    required this.eventId,
    required this.date,
    required this.action,
    required this.details,
    required this.priceLabel,
    required this.cash,
    required this.acbPerShare,
    required this.totalAcb,
    required this.currency,
  });

  final String eventId;
  final DateTime date;
  final String action;
  final String details;
  final String priceLabel;
  final double cash;
  final double? acbPerShare;
  final double totalAcb;
  final Currency currency;
}

String positionKey(String accountId, String ticker) => '$accountId::$ticker';

class CashStatementRow {
  const CashStatementRow({
    required this.eventId,
    required this.date,
    required this.accountId,
    required this.accountName,
    required this.description,
    required this.amount,
    required this.balance,
    this.ticker,
  });

  final String eventId;
  final DateTime date;
  final String accountId;
  final String accountName;
  final String description;
  final double amount;
  final double balance;
  final String? ticker;

  double get cashIn => amount > 0 ? amount : 0;
  double get cashOut => amount < 0 ? -amount : 0;

  String? get linkedPositionKey {
    final symbol = ticker?.trim();
    if (symbol == null || symbol.isEmpty) return null;
    return positionKey(accountId, symbol.toUpperCase());
  }
}

class CashStatement {
  const CashStatement({
    required this.currency,
    required this.rows,
    required this.endingBalance,
    this.accountId,
  });

  final Currency currency;
  final String? accountId;
  final List<CashStatementRow> rows;
  final double endingBalance;

  bool get isAllAccounts => accountId == null;
}

class DepositStatementRow {
  const DepositStatementRow({
    required this.eventId,
    required this.date,
    required this.accountId,
    required this.accountName,
    required this.description,
    required this.amount,
    required this.balance,
  });

  final String eventId;
  final DateTime date;
  final String accountId;
  final String accountName;
  final String description;
  final double amount;
  final double balance;

  double get amountIn => amount > 0 ? amount : 0;
  double get amountOut => amount < 0 ? -amount : 0;
}

class DepositStatement {
  const DepositStatement({
    required this.currency,
    required this.rows,
    required this.totalDeposited,
    required this.totalWithdrawn,
    required this.endingNetDeposits,
    this.accountId,
  });

  final Currency currency;
  final String? accountId;
  final List<DepositStatementRow> rows;
  final double totalDeposited;
  final double totalWithdrawn;
  final double endingNetDeposits;

  bool get isAllAccounts => accountId == null;
}

class PositionSnapshot {
  PositionSnapshot({
    required this.accountId,
    required this.accountName,
    required this.ticker,
    required this.name,
    required this.currency,
    required this.shares,
    required this.totalAcb,
    required this.callAddback,
    required this.putAddback,
    required this.cashFlow,
    required this.openOptions,
    required this.history,
    required this.closed,
    this.closedOn,
    this.boughtOn,
  });

  final String accountId;
  final String accountName;
  final String ticker;
  final String name;
  final Currency currency;
  final double shares;
  final double totalAcb;
  final double callAddback;
  final double putAddback;
  final double cashFlow;
  final List<OpenOption> openOptions;
  final List<HistoryRow> history;
  final bool closed;
  final DateTime? closedOn;
  final DateTime? boughtOn;

  String get key => positionKey(accountId, ticker);

  double get acbPerShare => shares == 0 ? 0 : totalAcb / shares;
  double get premiumAddback => callAddback + putAddback;

  double get longOptionCost => openOptions
      .where(
        (option) =>
            option.kind == OptionKind.longCall ||
            option.kind == OptionKind.longPut,
      )
      .fold(0, (sum, option) => sum + option.premium);

  bool get hasOpenCoveredCall =>
      openOptions.any((option) => option.kind == OptionKind.coveredCall);

  bool get hasOpenShortPut =>
      openOptions.any((option) => option.kind == OptionKind.shortPut);

  bool get isOpenHolding => shares > 0;
  bool get isOpenOptionOnly => shares == 0 && openOptions.isNotEmpty && !closed;

  double get profitLoss =>
      cashFlow + totalAcb + premiumAddback + longOptionCost;
}

class CurrencyTotals {
  const CurrencyTotals({
    required this.currency,
    required this.cash,
    required this.netDeposits,
    required this.openAcb,
    required this.premiumAddback,
    required this.putPremiumAddback,
    required this.callPremiumAddback,
    required this.longOptionCost,
    required this.convertedOut,
    required this.convertedIn,
  });

  final Currency currency;
  final double cash;
  final double netDeposits;
  final double openAcb;
  final double premiumAddback;
  final double putPremiumAddback;
  final double callPremiumAddback;
  final double longOptionCost;
  final double convertedOut;
  final double convertedIn;

  double get portfolioValue => cash + openAcb + premiumAddback + longOptionCost;

  /// Conversions move cash between currencies and are not treated as gain or loss.
  double get gainLoss =>
      portfolioValue - netDeposits + convertedOut - convertedIn;

  CurrencyTotals plus(CurrencyTotals other) {
    double add(double left, double right) =>
        ((left + right) * 100).round() / 100;
    return CurrencyTotals(
      currency: currency,
      cash: add(cash, other.cash),
      netDeposits: add(netDeposits, other.netDeposits),
      openAcb: add(openAcb, other.openAcb),
      premiumAddback: add(premiumAddback, other.premiumAddback),
      putPremiumAddback: add(putPremiumAddback, other.putPremiumAddback),
      callPremiumAddback: add(callPremiumAddback, other.callPremiumAddback),
      longOptionCost: add(longOptionCost, other.longOptionCost),
      convertedOut: add(convertedOut, other.convertedOut),
      convertedIn: add(convertedIn, other.convertedIn),
    );
  }
}

class PortfolioSnapshot {
  PortfolioSnapshot({
    required this.cad,
    required this.usd,
    required this.positions,
    required this.cashEvents,
    required this.accounts,
    this.accountId,
  });

  final CurrencyTotals cad;
  final CurrencyTotals usd;
  final List<PositionSnapshot> positions;
  final List<LedgerEvent> cashEvents;
  final List<Account> accounts;
  final String? accountId;

  bool get isAllAccounts => accountId == null;

  CurrencyTotals totals(Currency currency) =>
      currency == Currency.usd ? usd : cad;

  List<PositionSnapshot> get openHoldings =>
      positions.where((position) => position.isOpenHolding).toList();

  List<PositionSnapshot> get openOptionOnly =>
      positions.where((position) => position.isOpenOptionOnly).toList();

  List<PositionSnapshot> get pastPositions =>
      positions.where((position) => position.closed).toList();

  List<PositionSnapshot> get sidebarHoldings => [
    ...openHoldings,
    ...openOptionOnly,
  ];

  double get sharesHeld =>
      openHoldings.fold(0, (sum, position) => sum + position.shares);

  int get openCoveredCallCount =>
      openHoldings.where((position) => position.hasOpenCoveredCall).length;

  PositionSnapshot? position(String ticker, {String? accountId}) {
    for (final position in positions) {
      if (position.ticker != ticker) continue;
      if (accountId != null && position.accountId != accountId) continue;
      return position;
    }
    return null;
  }

  PositionSnapshot? positionByKey(String key) {
    for (final position in positions) {
      if (position.key == key) return position;
    }
    return null;
  }
}
