import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../accounting/money.dart';
import '../models/ledger.dart';
import '../pricing/option_math.dart';
import '../pricing/pricer.dart';
import '../storage/pricer_store.dart';
import '../theme.dart';
import 'widgets.dart';

class PricerScreen extends StatefulWidget {
  const PricerScreen({super.key, required this.store, this.clock});

  final PricerStore store;
  final DateTime Function()? clock;

  @override
  State<PricerScreen> createState() => _PricerScreenState();
}

class _PricerScreenState extends State<PricerScreen> {
  final _spot = TextEditingController();
  final _strike = TextEditingController();
  final _expiry = TextEditingController();
  final _dte = TextEditingController();
  final _bid = TextEditingController();
  final _ask = TextEditingController();
  final _impliedVol = TextEditingController();
  final _yourVol = TextEditingController();
  final _rate = TextEditingController(text: '4.0');
  final _dividend = TextEditingController(text: '0');
  final _contracts = TextEditingController(text: '1');

  OptionRight _right = OptionRight.put;
  TradeSide _side = TradeSide.sell;
  Currency _currency = Currency.usd;
  bool _loading = true;
  Timer? _saveTimer;

  DateTime get _today {
    final now = widget.clock?.call() ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _spot.dispose();
    _strike.dispose();
    _expiry.dispose();
    _dte.dispose();
    _bid.dispose();
    _ask.dispose();
    _impliedVol.dispose();
    _yourVol.dispose();
    _rate.dispose();
    _dividend.dispose();
    _contracts.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final form = await widget.store.load();
    if (!mounted) return;
    setState(() {
      _right = form.right;
      _side = form.side;
      _currency = form.currency;
      _spot.text = form.spot;
      _strike.text = form.strike;
      _expiry.text = form.expiry;
      _dte.text = form.dte;
      _bid.text = form.bid;
      _ask.text = form.ask;
      _impliedVol.text = form.impliedVol;
      _yourVol.text = form.yourVol;
      _rate.text = form.rate;
      _dividend.text = form.dividend;
      _contracts.text = form.contracts;
      _syncDteFromExpiry();
      _loading = false;
    });
  }

  PricerForm get _form => PricerForm(
        right: _right,
        side: _side,
        currency: _currency,
        spot: _spot.text,
        strike: _strike.text,
        expiry: _expiry.text,
        dte: _dte.text,
        bid: _bid.text,
        ask: _ask.text,
        impliedVol: _impliedVol.text,
        yourVol: _yourVol.text,
        rate: _rate.text,
        dividend: _dividend.text,
        contracts: _contracts.text,
      );

  void _changed() {
    setState(_syncDteFromExpiry);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () {
      widget.store.save(_form);
    });
  }

  void _syncDteFromExpiry() {
    final expiry = DateTime.tryParse(_expiry.text.trim());
    if (expiry == null) return;
    final days = DateTime(expiry.year, expiry.month, expiry.day)
        .difference(_today)
        .inDays;
    _dte.text = days.toString();
  }

  Future<void> _pickExpiry() async {
    final initial = DateTime.tryParse(_expiry.text.trim()) ??
        _today.add(const Duration(days: 30));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(_today) ? _today : initial,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    _expiry.text =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final evaluation = evaluatePricer(_form, today: _today);
    final incomplete = _spot.text.trim().isEmpty ||
        _strike.text.trim().isEmpty ||
        _yourVol.text.trim().isEmpty ||
        (_expiry.text.trim().isEmpty && _dte.text.trim().isEmpty);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Premium Pricer',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Type the chain yourself. Nothing is fetched, and this tab does not read or write the ledger.',
            style: TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 380, child: _inputs()),
                const SizedBox(width: 16),
                Expanded(
                  child: _results(
                    evaluation: evaluation,
                    incomplete: incomplete,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputs() {
    final mid = _midText();
    return Panel(
      child: ListView(
        children: [
          const SectionLabel('CONTRACT'),
          const SizedBox(height: 10),
          _ChoiceRow(
            children: [
              _ChoiceChip(
                key: const Key('pricer-put'),
                label: 'Put',
                selected: _right == OptionRight.put,
                onTap: () {
                  _right = OptionRight.put;
                  _changed();
                },
              ),
              _ChoiceChip(
                key: const Key('pricer-call'),
                label: 'Call',
                selected: _right == OptionRight.call,
                onTap: () {
                  _right = OptionRight.call;
                  _changed();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ChoiceRow(
            children: [
              _ChoiceChip(
                key: const Key('pricer-sell'),
                label: 'Sell',
                selected: _side == TradeSide.sell,
                onTap: () {
                  _side = TradeSide.sell;
                  _changed();
                },
              ),
              _ChoiceChip(
                key: const Key('pricer-buy'),
                label: 'Buy',
                selected: _side == TradeSide.buy,
                onTap: () {
                  _side = TradeSide.buy;
                  _changed();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ChoiceRow(
            children: [
              _ChoiceChip(
                key: const Key('pricer-usd'),
                label: 'USD',
                selected: _currency == Currency.usd,
                onTap: () {
                  _currency = Currency.usd;
                  _changed();
                },
              ),
              _ChoiceChip(
                key: const Key('pricer-cad'),
                label: 'CAD',
                selected: _currency == Currency.cad,
                onTap: () {
                  _currency = Currency.cad;
                  _changed();
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          const SectionLabel('MARKET'),
          const SizedBox(height: 10),
          _field(_spot, 'Stock price', const Key('pricer-spot')),
          _field(_strike, 'Strike', const Key('pricer-strike')),
          Row(
            children: [
              Expanded(
                child: _field(
                  _expiry,
                  'Expiry (YYYY-MM-DD)',
                  const Key('pricer-expiry'),
                  keyboard: TextInputType.datetime,
                  onChanged: (_) => _changed(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Pick expiry',
                onPressed: _pickExpiry,
                icon: const Icon(Icons.calendar_today, size: 18),
              ),
            ],
          ),
          _field(
            _dte,
            'Days to expiry',
            const Key('pricer-dte'),
            keyboard: TextInputType.number,
            onChanged: (_) {
              if (_expiry.text.isNotEmpty) _expiry.clear();
              _changed();
            },
          ),
          Row(
            children: [
              Expanded(
                child: _field(_bid, 'Bid (optional)', const Key('pricer-bid')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(_ask, 'Ask (optional)', const Key('pricer-ask')),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              mid == null ? 'Mid —' : 'Mid $mid',
              key: const Key('pricer-mid'),
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          _field(
            _impliedVol,
            'Implied volatility %',
            const Key('pricer-iv'),
            hint: 'From the broker chain. Leave blank to solve from the mid.',
          ),
          const SizedBox(height: 8),
          const SectionLabel('YOUR ASSUMPTIONS'),
          const SizedBox(height: 10),
          _field(
            _yourVol,
            'Your volatility estimate %',
            const Key('pricer-your-vol'),
            tooltip:
                'Your own forecast of how much the stock will move, often historical volatility. Fair value uses this number, not the broker implied volatility.',
          ),
          _field(_rate, 'Risk-free rate %', const Key('pricer-rate')),
          _field(_dividend, 'Dividend yield %', const Key('pricer-dividend')),
          _field(
            _contracts,
            'Contracts',
            const Key('pricer-contracts'),
            keyboard: TextInputType.number,
          ),
        ],
      ),
    );
  }

  Widget _results({
    required PricerEvaluation evaluation,
    required bool incomplete,
  }) {
    if (incomplete) {
      return const Panel(
        child: Center(
          child: Text(
            'Enter stock price, strike, expiry or days to expiry, and your volatility estimate.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      );
    }
    if (evaluation.error != null) {
      return Panel(
        child: Center(
          child: Text(
            evaluation.error!,
            key: const Key('pricer-error'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.loss),
          ),
        ),
      );
    }

    final result = evaluation.result!;
    final currency = _currency;
    return ListView(
      children: [
        _FairValueCard(
          fairValue: _share(result.fairValue),
          contractValue: formatMoney(result.fairContract, currency: currency),
          europeanValue: _share(result.europeanValue),
          dte: result.dte,
        ),
        if (result.range != null) ...[
          const SizedBox(height: 12),
          _RangeCard(range: result.range!, format: _share),
        ] else if (result.bid != null || result.ask != null) ...[
          const SizedBox(height: 12),
          Panel(
            child: Text(
              [
                if (result.bid != null) 'Bid ${_share(result.bid!)}',
                if (result.ask != null) 'Ask ${_share(result.ask!)}',
              ].join('   ·   '),
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('VOLATILITY AND ODDS'),
              const SizedBox(height: 10),
              _ResultRow('Your volatility', _pct(result.yourVol)),
              _ResultRow(
                result.impliedVolSolved
                    ? 'Implied volatility solved from the mid'
                    : 'Implied volatility',
                result.impliedVol == null ? '—' : _pct(result.impliedVol!),
              ),
              _ResultRow(
                'IV vs your vol',
                result.impliedVol == null
                    ? '—'
                    : _volGap(result.impliedVol!, result.yourVol),
              ),
              _ResultRow(
                'Approx. chance of finishing in the money',
                '${_pct(result.chanceItm)}  ·  N(d2), risk-neutral',
              ),
              _ResultRow('Delta at your vol', _signed(result.greeks.delta, 3)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('TRADE MATH AT FAIR VALUE'),
              const SizedBox(height: 10),
              _ResultRow(
                'Breakeven at fair value',
                formatMoney(result.breakeven, currency: currency),
              ),
              _ResultRow(
                'Capital at risk at fair value',
                formatMoney(result.capitalAtRisk, currency: currency),
              ),
              _ResultRow(
                'Return on capital for the period at fair value',
                result.periodReturn == null ? '—' : _pct(result.periodReturn!),
              ),
              _ResultRow(
                'Annualized return on capital at fair value',
                result.annualizedReturn == null
                    ? '—'
                    : _pct(result.annualizedReturn!),
              ),
              _ResultRow(
                'Theta, premium decay per day',
                '${_share(result.greeks.thetaPerDay)} / share  ·  ${formatMoney(result.greeks.thetaPerDay * 100 * result.contracts, signed: true, currency: currency)} / position',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('GREEKS'),
              const SizedBox(height: 10),
              _GreekTable(
                yourVol: result.greeks,
                implied: result.impliedGreeks,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Model estimate only. American prices use a binomial tree at your volatility. This is not advice, a quote, or a recommendation to trade.',
          style: TextStyle(color: AppColors.faint, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    Key key, {
    String? hint,
    String? tooltip,
    TextInputType keyboard = const TextInputType.numberWithOptions(decimal: true),
    ValueChanged<String>? onChanged,
  }) {
    final field = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        key: key,
        controller: controller,
        keyboardType: keyboard,
        inputFormatters: keyboard == TextInputType.datetime
            ? null
            : [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))],
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          suffixIcon: tooltip == null
              ? null
              : Tooltip(
                  message: tooltip,
                  child: const Icon(Icons.info_outline, size: 18),
                ),
        ),
        onChanged: onChanged ?? (_) => _changed(),
      ),
    );
    return field;
  }

  String? _midText() {
    final bid = double.tryParse(_bid.text.trim());
    final ask = double.tryParse(_ask.text.trim());
    if (bid == null || ask == null) return null;
    return ((bid + ask) / 2).toStringAsFixed(4);
  }

  String _share(double value) => _signed(value, 4);

  String _pct(double value) => '${_signed(value * 100, 1)}%';

  String _signed(double value, int digits) {
    final rounded = double.parse(value.toStringAsFixed(digits));
    final text = rounded.abs().toStringAsFixed(digits);
    return rounded < 0 ? '−$text' : text;
  }

  String _volGap(double implied, double yours) {
    final gap = implied - yours;
    final points = (gap * 100).toStringAsFixed(1);
    if (gap > 0.0005) {
      return 'IV is $points vol points above your estimate';
    }
    if (gap < -0.0005) {
      return 'IV is ${points.replaceFirst('-', '')} vol points below your estimate';
    }
    return 'IV matches your estimate';
  }
}

class _FairValueCard extends StatelessWidget {
  const _FairValueCard({
    required this.fairValue,
    required this.contractValue,
    required this.europeanValue,
    required this.dte,
  });

  final String fairValue;
  final String contractValue;
  final String europeanValue;
  final int dte;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('pricer-fair-value'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fair value',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            fairValue,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              fontFeatures: tabularFigures,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$contractValue / contract  ·  $dte days',
            style: const TextStyle(color: AppColors.text, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Text(
            'European Black-Scholes-Merton  $europeanValue',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _RangeCard extends StatelessWidget {
  const _RangeCard({required this.range, required this.format});

  final QuoteRange range;
  final String Function(double value) format;

  @override
  Widget build(BuildContext context) {
    final fraction = range.fairFraction;
    final placement = range.note ??
        (fraction == null
            ? null
            : 'Fair value sits ${_percent(fraction)} of the way from bid to ask');
    return Panel(
      child: Column(
        key: const Key('pricer-range'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('BID AND ASK'),
          const SizedBox(height: 14),
          SizedBox(
            height: 92,
            child: CustomPaint(
              painter: _RangePainter(range: range, format: format),
              child: const SizedBox.expand(),
            ),
          ),
          if (placement != null) ...[
            const SizedBox(height: 8),
            Text(
              placement,
              style: const TextStyle(color: AppColors.muted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  String _percent(double fraction) {
    final pct = fraction * 100;
    final text = pct.abs().toStringAsFixed(0);
    if (pct < 0) return '−$text%';
    return '$text%';
  }
}

class _RangePainter extends CustomPainter {
  _RangePainter({required this.range, required this.format});

  final QuoteRange range;
  final String Function(double value) format;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 18.0;
    final left = inset;
    final right = size.width - inset;
    final width = right - left;
    final y = 40.0;

    double xFor(double position) => left + width * position;

    final track = Paint()
      ..color = AppColors.border
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(left, y), Offset(right, y), track);

    final spread = Paint()
      ..color = AppColors.totalRule
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(xFor(range.bidPosition), y),
      Offset(xFor(range.askPosition), y),
      spread,
    );

    void marker(double position, Color color, {double radius = 5}) {
      canvas.drawCircle(Offset(xFor(position), y), radius, Paint()..color = color);
    }

    marker(range.bidPosition, AppColors.muted, radius: 4);
    marker(range.askPosition, AppColors.muted, radius: 4);
    marker(range.midPosition, AppColors.text, radius: 4);
    marker(range.fairPosition, AppColors.gain, radius: 6);

    void label(String text, double position, double top, Color color) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: 11, height: 1.1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (xFor(position) - painter.width / 2)
          .clamp(0.0, size.width - painter.width);
      painter.paint(canvas, Offset(x, top));
    }

    label('Bid ${format(range.bid)}', range.bidPosition, 4, AppColors.muted);
    label('Ask ${format(range.ask)}', range.askPosition, 18, AppColors.muted);
    label('Mid ${format(range.mid)}', range.midPosition, 54, AppColors.text);
    label(
      'Fair ${format(range.fairValue)}',
      range.fairPosition,
      70,
      AppColors.gain,
    );
  }

  @override
  bool shouldRepaint(covariant _RangePainter oldDelegate) {
    return oldDelegate.range.fairValue != range.fairValue ||
        oldDelegate.range.bid != range.bid ||
        oldDelegate.range.ask != range.ask;
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.text,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GreekTable extends StatelessWidget {
  const _GreekTable({required this.yourVol, required this.implied});

  final OptionGreeks yourVol;
  final OptionGreeks? implied;

  @override
  Widget build(BuildContext context) {
    Widget header(String text) => Expanded(
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        );
    Widget cell(String text) => Expanded(
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: const TextStyle(fontFeatures: tabularFigures),
          ),
        );
    Widget row(String label, String yours, String? iv) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(flex: 2, child: Text(label)),
              cell(yours),
              if (implied != null) cell(iv ?? '—'),
            ],
          ),
        );

    String n(double value) {
      final rounded = double.parse(value.toStringAsFixed(4));
      final text = rounded.abs().toStringAsFixed(4);
      return rounded < 0 ? '−$text' : text;
    }

    return Column(
      children: [
        Row(
          children: [
            const Expanded(flex: 2, child: SizedBox()),
            header('Your vol'),
            if (implied != null) header('At IV'),
          ],
        ),
        row('Delta', n(yourVol.delta), implied == null ? null : n(implied!.delta)),
        row('Gamma', n(yourVol.gamma), implied == null ? null : n(implied!.gamma)),
        row(
          'Theta / day',
          n(yourVol.thetaPerDay),
          implied == null ? null : n(implied!.thetaPerDay),
        ),
        row(
          'Vega / 1 vol pt',
          n(yourVol.vegaPerVolPoint),
          implied == null ? null : n(implied!.vegaPerVolPoint),
        ),
        row(
          'Rho / 1%',
          n(yourVol.rhoPerPercent),
          implied == null ? null : n(implied!.rhoPerPercent),
        ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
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
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: selected ? Colors.black : AppColors.text,
        backgroundColor: selected ? AppColors.white : AppColors.card,
        side: BorderSide(color: selected ? AppColors.white : AppColors.border),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
    );
  }
}
