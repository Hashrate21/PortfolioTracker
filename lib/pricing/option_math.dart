import 'dart:math' as math;

import 'normal.dart';

enum OptionRight { call, put }

enum TradeSide { sell, buy }

class OptionInputs {
  const OptionInputs({
    required this.right,
    required this.spot,
    required this.strike,
    required this.years,
    required this.volatility,
    required this.rate,
    required this.dividendYield,
  });

  final OptionRight right;
  final double spot;
  final double strike;
  final double years;
  final double volatility;
  final double rate;
  final double dividendYield;

  double get intrinsic => right == OptionRight.call
      ? math.max(spot - strike, 0)
      : math.max(strike - spot, 0);
}

class OptionGreeks {
  const OptionGreeks({
    required this.delta,
    required this.gamma,
    required this.thetaPerDay,
    required this.vegaPerVolPoint,
    required this.rhoPerPercent,
  });

  final double delta;
  final double gamma;
  final double thetaPerDay;
  final double vegaPerVolPoint;
  final double rhoPerPercent;
}

class BlackScholesResult {
  const BlackScholesResult({
    required this.price,
    required this.d1,
    required this.d2,
    required this.greeks,
  });

  final double price;
  final double d1;
  final double d2;
  final OptionGreeks greeks;
}

const binomialSteps = 300;

double blackScholesPrice(OptionInputs inputs) =>
    blackScholes(inputs).price;

BlackScholesResult blackScholes(OptionInputs inputs) {
  final spot = inputs.spot;
  final strike = inputs.strike;
  final years = inputs.years;
  final vol = inputs.volatility;
  final rate = inputs.rate;
  final dividend = inputs.dividendYield;

  if (years <= 0 || vol <= 0) {
    final price = inputs.intrinsic;
    final itm = inputs.right == OptionRight.call ? spot > strike : spot < strike;
    return BlackScholesResult(
      price: price,
      d1: itm ? double.infinity : double.negativeInfinity,
      d2: itm ? double.infinity : double.negativeInfinity,
      greeks: OptionGreeks(
        delta: inputs.right == OptionRight.call
            ? (spot > strike ? 1 : 0)
            : (spot < strike ? -1 : 0),
        gamma: 0,
        thetaPerDay: 0,
        vegaPerVolPoint: 0,
        rhoPerPercent: 0,
      ),
    );
  }

  final sqrtT = math.sqrt(years);
  final d1 = (math.log(spot / strike) +
          (rate - dividend + 0.5 * vol * vol) * years) /
      (vol * sqrtT);
  final d2 = d1 - vol * sqrtT;
  final dfR = math.exp(-rate * years);
  final dfQ = math.exp(-dividend * years);
  final price = inputs.right == OptionRight.call
      ? spot * dfQ * normCdf(d1) - strike * dfR * normCdf(d2)
      : strike * dfR * normCdf(-d2) - spot * dfQ * normCdf(-d1);

  final delta = inputs.right == OptionRight.call
      ? dfQ * normCdf(d1)
      : dfQ * (normCdf(d1) - 1);
  final gamma = dfQ * normPdf(d1) / (spot * vol * sqrtT);
  final vega = spot * dfQ * normPdf(d1) * sqrtT;
  final thetaYear = inputs.right == OptionRight.call
      ? -spot * dfQ * normPdf(d1) * vol / (2 * sqrtT) -
          rate * strike * dfR * normCdf(d2) +
          dividend * spot * dfQ * normCdf(d1)
      : -spot * dfQ * normPdf(d1) * vol / (2 * sqrtT) +
          rate * strike * dfR * normCdf(-d2) -
          dividend * spot * dfQ * normCdf(-d1);
  final rho = inputs.right == OptionRight.call
      ? strike * years * dfR * normCdf(d2)
      : -strike * years * dfR * normCdf(-d2);

  return BlackScholesResult(
    price: price,
    d1: d1,
    d2: d2,
    greeks: OptionGreeks(
      delta: delta,
      gamma: gamma,
      thetaPerDay: thetaYear / 365,
      vegaPerVolPoint: vega / 100,
      rhoPerPercent: rho / 100,
    ),
  );
}

double chanceInTheMoney(OptionInputs inputs) {
  if (inputs.years <= 0 || inputs.volatility <= 0) {
    final itm = inputs.right == OptionRight.call
        ? inputs.spot > inputs.strike
        : inputs.spot < inputs.strike;
    return itm ? 1 : 0;
  }
  final result = blackScholes(inputs);
  return inputs.right == OptionRight.call
      ? normCdf(result.d2)
      : normCdf(-result.d2);
}

double binomialPrice(
  OptionInputs inputs, {
  bool american = true,
  int steps = binomialSteps,
}) {
  if (inputs.years <= 0) return inputs.intrinsic;
  if (inputs.volatility <= 0) {
    return _zeroVolPrice(inputs, american: american);
  }
  if (steps < 1) {
    throw ArgumentError('Binomial steps must be positive.');
  }

  final tree = _treeFactors(inputs, steps);
  final dt = inputs.years / tree.steps;
  final up = tree.up;
  final down = tree.down;
  final discount = math.exp(-inputs.rate * dt);
  final probability = tree.probability;
  steps = tree.steps;

  final values = List<double>.filled(steps + 1, 0);
  for (var i = 0; i <= steps; i++) {
    final spot = inputs.spot * math.pow(up, steps - i) * math.pow(down, i);
    values[i] = _intrinsic(inputs.right, spot, inputs.strike);
  }

  for (var step = steps - 1; step >= 0; step--) {
    for (var i = 0; i <= step; i++) {
      final continued =
          discount * (probability * values[i] + (1 - probability) * values[i + 1]);
      if (!american) {
        values[i] = continued;
        continue;
      }
      final spot = inputs.spot * math.pow(up, step - i) * math.pow(down, i);
      values[i] = math.max(continued, _intrinsic(inputs.right, spot, inputs.strike));
    }
  }
  return values[0];
}

OptionGreeks binomialGreeks(OptionInputs inputs, {int steps = binomialSteps}) {
  final price = binomialPrice(inputs, steps: steps);
  final spotBump = math.max(inputs.spot * 0.01, 0.01);
  final upSpot = binomialPrice(_copy(inputs, spot: inputs.spot + spotBump), steps: steps);
  final downSpot = binomialPrice(
    _copy(inputs, spot: math.max(inputs.spot - spotBump, 0.0001)),
    steps: steps,
  );
  final delta = (upSpot - downSpot) / (2 * spotBump);
  final gamma = (upSpot - 2 * price + downSpot) / (spotBump * spotBump);

  const volBump = 0.01;
  final volUp = binomialPrice(
    _copy(inputs, volatility: inputs.volatility + volBump),
    steps: steps,
  );
  final volDown = binomialPrice(
    _copy(inputs, volatility: math.max(inputs.volatility - volBump, 0.0001)),
    steps: steps,
  );
  final vegaPerVolPoint = inputs.volatility > volBump
      ? (volUp - volDown) / 2
      : volUp - price;

  final day = 1 / 365;
  final thetaPerDay = inputs.years > day
      ? binomialPrice(_copy(inputs, years: inputs.years - day), steps: steps) -
          price
      : inputs.intrinsic - price;

  const rateBump = 0.01;
  final rateUp = binomialPrice(_copy(inputs, rate: inputs.rate + rateBump), steps: steps);
  final rateDown = binomialPrice(_copy(inputs, rate: inputs.rate - rateBump), steps: steps);
  final rhoPerPercent = (rateUp - rateDown) / 2;

  return OptionGreeks(
    delta: delta,
    gamma: gamma,
    thetaPerDay: thetaPerDay,
    vegaPerVolPoint: vegaPerVolPoint,
    rhoPerPercent: rhoPerPercent,
  );
}

/// Back out the volatility that reprices [target] with the American binomial model.
double? impliedVolatility(
  OptionInputs inputs,
  double target, {
  int steps = 200,
}) {
  if (target <= 0 || inputs.years <= 0) return null;
  final intrinsic = inputs.intrinsic;
  if (target + 1e-8 < intrinsic) return null;

  var low = 0.0001;
  var high = 5.0;
  final lowPrice = binomialPrice(_copy(inputs, volatility: low), steps: steps);
  final highPrice = binomialPrice(_copy(inputs, volatility: high), steps: steps);
  if (target < lowPrice - 1e-6 || target > highPrice + 1e-4) return null;

  for (var i = 0; i < 60; i++) {
    final mid = (low + high) / 2;
    final price = binomialPrice(_copy(inputs, volatility: mid), steps: steps);
    if ((price - target).abs() < 1e-5) return mid;
    if (price > target) {
      high = mid;
    } else {
      low = mid;
    }
  }
  return (low + high) / 2;
}

double _zeroVolPrice(OptionInputs inputs, {required bool american}) {
  final forward = inputs.spot * math.exp((inputs.rate - inputs.dividendYield) * inputs.years);
  final discounted = math.exp(-inputs.rate * inputs.years);
  final european = inputs.right == OptionRight.call
      ? discounted * math.max(forward - inputs.strike, 0)
      : discounted * math.max(inputs.strike - forward, 0);
  if (!american) return european;
  return math.max(european, inputs.intrinsic);
}

double _intrinsic(OptionRight right, double spot, double strike) {
  return right == OptionRight.call
      ? math.max(spot - strike, 0)
      : math.max(strike - spot, 0);
}

class _TreeFactors {
  const _TreeFactors({
    required this.steps,
    required this.up,
    required this.down,
    required this.probability,
  });

  final int steps;
  final double up;
  final double down;
  final double probability;
}

_TreeFactors _treeFactors(OptionInputs inputs, int requested) {
  var steps = requested;
  while (steps <= 2000) {
    final crr = _crrFactors(inputs, steps);
    if (crr != null) return crr;
    steps *= 2;
  }
  // Cox-Ross-Rubinstein needs more steps than this pricer will run when
  // volatility is tiny next to the carry. Jarrow-Rudd stays defined there.
  return _jarrowRuddFactors(inputs, requested);
}

_TreeFactors? _crrFactors(OptionInputs inputs, int steps) {
  final dt = inputs.years / steps;
  final up = math.exp(inputs.volatility * math.sqrt(dt));
  final down = 1 / up;
  final growth = math.exp((inputs.rate - inputs.dividendYield) * dt);
  final probability = (growth - down) / (up - down);
  if (probability <= 0 || probability >= 1) return null;
  return _TreeFactors(
    steps: steps,
    up: up,
    down: down,
    probability: probability,
  );
}

_TreeFactors _jarrowRuddFactors(OptionInputs inputs, int steps) {
  final dt = inputs.years / steps;
  final drift = (inputs.rate - inputs.dividendYield - 0.5 * inputs.volatility * inputs.volatility) * dt;
  final shock = inputs.volatility * math.sqrt(dt);
  return _TreeFactors(
    steps: steps,
    up: math.exp(drift + shock),
    down: math.exp(drift - shock),
    probability: 0.5,
  );
}

OptionInputs _copy(
  OptionInputs inputs, {
  double? spot,
  double? years,
  double? volatility,
  double? rate,
}) {
  return OptionInputs(
    right: inputs.right,
    spot: spot ?? inputs.spot,
    strike: inputs.strike,
    years: years ?? inputs.years,
    volatility: volatility ?? inputs.volatility,
    rate: rate ?? inputs.rate,
    dividendYield: inputs.dividendYield,
  );
}
