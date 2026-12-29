import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:investment_tracker/pricing/normal.dart';
import 'package:investment_tracker/pricing/option_math.dart';
import 'package:investment_tracker/pricing/pricer.dart';

void main() {
  const atm = OptionInputs(
    right: OptionRight.call,
    spot: 100,
    strike: 100,
    years: 1,
    volatility: 0.20,
    rate: 0.05,
    dividendYield: 0,
  );

  test('normal CDF matches standard values', () {
    expect(normCdf(0), closeTo(0.5, 1e-7));
    expect(normCdf(1.95996398454), closeTo(0.975, 2e-4));
    expect(normCdf(-1.95996398454), closeTo(0.025, 2e-4));
  });

  test('Black-Scholes-Merton prices a one-year ATM call and put', () {
    final call = blackScholesPrice(atm);
    final put = blackScholesPrice(
      const OptionInputs(
        right: OptionRight.put,
        spot: 100,
        strike: 100,
        years: 1,
        volatility: 0.20,
        rate: 0.05,
        dividendYield: 0,
      ),
    );
    expect(call, closeTo(10.4506, 0.001));
    expect(put, closeTo(5.5735, 0.001));
  });

  test('Black-Scholes-Merton obeys put-call parity', () {
    const spot = 100.0;
    const strike = 100.0;
    const years = 1.0;
    const rate = 0.05;
    const dividend = 0.02;
    final call = blackScholesPrice(
      const OptionInputs(
        right: OptionRight.call,
        spot: spot,
        strike: strike,
        years: years,
        volatility: 0.25,
        rate: rate,
        dividendYield: dividend,
      ),
    );
    final put = blackScholesPrice(
      const OptionInputs(
        right: OptionRight.put,
        spot: spot,
        strike: strike,
        years: years,
        volatility: 0.25,
        rate: rate,
        dividendYield: dividend,
      ),
    );
    final parity =
        spot * math.exp(-dividend * years) - strike * math.exp(-rate * years);
    expect(call - put, closeTo(parity, 1e-6));
  });

  test('European binomial converges to Black-Scholes-Merton', () {
    final binomial = binomialPrice(atm, american: false, steps: 400);
    expect(binomial, closeTo(blackScholesPrice(atm), 0.02));
  });

  test('American put is at least the European put', () {
    const put = OptionInputs(
      right: OptionRight.put,
      spot: 100,
      strike: 100,
      years: 1,
      volatility: 0.20,
      rate: 0.05,
      dividendYield: 0,
    );
    final american = binomialPrice(put, steps: 300);
    final european = blackScholesPrice(put);
    expect(american, greaterThanOrEqualTo(european - 1e-6));
    expect(american, greaterThan(european));
  });

  test('American call on a non-dividend stock matches the European call', () {
    final american = binomialPrice(atm, steps: 300);
    final european = blackScholesPrice(atm);
    expect(american, closeTo(european, 0.03));
  });

  test('Greeks have the expected signs', () {
    final call = binomialGreeks(atm, steps: 200);
    final put = binomialGreeks(
      const OptionInputs(
        right: OptionRight.put,
        spot: 100,
        strike: 100,
        years: 1,
        volatility: 0.20,
        rate: 0.05,
        dividendYield: 0,
      ),
      steps: 200,
    );
    expect(call.delta, inInclusiveRange(0, 1));
    expect(put.delta, inInclusiveRange(-1, 0));
    expect(call.gamma, greaterThan(0));
    expect(put.gamma, greaterThan(0));
    expect(call.vegaPerVolPoint, greaterThan(0));
    expect(put.vegaPerVolPoint, greaterThan(0));
    expect(call.thetaPerDay, lessThan(0));
    expect(put.thetaPerDay, lessThan(0));
    expect(call.rhoPerPercent, greaterThan(0));
    expect(put.rhoPerPercent, lessThan(0));
  });

  test('implied volatility round-trips an American price', () {
    const inputs = OptionInputs(
      right: OptionRight.put,
      spot: 5.20,
      strike: 5,
      years: 30 / 365,
      volatility: 0.55,
      rate: 0.04,
      dividendYield: 0,
    );
    final price = binomialPrice(inputs, steps: 200);
    final solved = impliedVolatility(inputs, price, steps: 200);
    expect(solved, isNotNull);
    expect(solved!, closeTo(0.55, 0.005));
  });

  test('short put trade math uses fair value as the premium', () {
    final evaluation = evaluatePricer(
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
        rate: '4.0',
        dividend: '0',
        contracts: '1',
      ),
      today: DateTime(2026, 12, 29),
    );
    expect(evaluation.error, isNull);
    final result = evaluation.result!;
    expect(result.dte, 30);
    expect(result.mid, closeTo(0.22, 1e-9));
    expect(result.fairValue, greaterThan(0));
    expect(result.breakeven, closeTo(5 - result.fairValue, 1e-9));
    expect(result.capitalAtRisk, closeTo((5 - result.fairValue) * 100, 1e-9));
    expect(
      result.periodReturn,
      closeTo(result.fairValue * 100 / result.capitalAtRisk, 1e-9),
    );
    expect(result.range, isNotNull);
  });

  test('fair value still prices when bid and ask are blank', () {
    final evaluation = evaluatePricer(
      const PricerForm(
        right: OptionRight.call,
        side: TradeSide.sell,
        spot: '2.78',
        strike: '4.50',
        dte: '52',
        yourVol: '105.94',
        rate: '4.0',
        dividend: '0',
        contracts: '1',
      ),
      today: DateTime(2026, 12, 29),
    );
    expect(evaluation.error, isNull);
    final result = evaluation.result!;
    expect(result.fairValue, greaterThan(0));
    expect(result.bid, isNull);
    expect(result.ask, isNull);
    expect(result.mid, isNull);
    expect(result.range, isNull);
    expect(result.impliedVol, isNull);
    expect(result.impliedGreeks, isNull);
    expect(result.breakeven, closeTo(4.50 + result.fairValue, 1e-9));
    expect(result.capitalAtRisk, closeTo(2.78 * 100, 1e-9));
    expect(
      result.periodReturn,
      closeTo(result.fairValue * 100 / result.capitalAtRisk, 1e-9),
    );
  });

  test('range bar places fair value inside and outside the spread', () {
    final inside = quoteRange(bid: 0.05, ask: 0.11, fairValue: 0.08);
    expect(inside.bidPosition, closeTo(0, 1e-9));
    expect(inside.askPosition, closeTo(1, 1e-9));
    expect(inside.midPosition, closeTo(0.5, 1e-9));
    expect(inside.fairPosition, closeTo(0.5, 1e-9));
    expect(inside.fairFraction, closeTo(0.5, 1e-9));
    expect(inside.note, isNull);

    final below = quoteRange(bid: 0.05, ask: 0.11, fairValue: 0.03);
    expect(below.low, lessThan(0.03));
    expect(below.fairPosition, lessThan(below.bidPosition));
    expect(below.bidPosition, greaterThan(0));
    expect(below.askPosition, closeTo(1, 1e-9));
    expect(below.note, 'Fair value is below the bid');
    expect(below.fairFraction, lessThan(0));

    final above = quoteRange(bid: 0.05, ask: 0.11, fairValue: 0.14);
    expect(above.high, greaterThan(0.14));
    expect(above.fairPosition, greaterThan(above.askPosition));
    expect(above.bidPosition, closeTo(0, 1e-9));
    expect(above.askPosition, lessThan(1));
    expect(above.note, 'Fair value is above the ask');
    expect(above.fairFraction, greaterThan(1));
  });

  test('expiry in the past and non-positive prices are rejected', () {
    final past = evaluatePricer(
      const PricerForm(
        spot: '5.20',
        strike: '5',
        expiry: '2026-12-01',
        yourVol: '55',
      ),
      today: DateTime(2026, 12, 29),
    );
    expect(past.error, 'Expiry is in the past.');

    final zeroSpot = evaluatePricer(
      const PricerForm(spot: '0', strike: '5', dte: '30', yourVol: '55'),
      today: DateTime(2026, 12, 29),
    );
    expect(zeroSpot.error, contains('stock price'));
  });
}
