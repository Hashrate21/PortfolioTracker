import 'dart:math' as math;

double normPdf(double x) => math.exp(-0.5 * x * x) / math.sqrt(2 * math.pi);

/// Standard normal CDF. Abramowitz and Stegun 7.1.26, max error about 1.5e-7.
double normCdf(double x) {
  final sign = x < 0 ? -1.0 : 1.0;
  final z = x.abs() / math.sqrt2;
  const a1 = 0.254829592;
  const a2 = -0.284496736;
  const a3 = 1.421413741;
  const a4 = -1.453152027;
  const a5 = 1.061405429;
  const p = 0.3275911;
  final t = 1 / (1 + p * z);
  final y = 1 -
      (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * math.exp(-z * z);
  return 0.5 * (1 + sign * y);
}
