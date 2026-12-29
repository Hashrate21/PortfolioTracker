import 'dart:convert';
import 'dart:io';

import 'package:investment_tracker/data/sample_ledger.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart run tool/write_sample_ledger.dart <path>');
    exit(64);
  }
  final file = File(args.first);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(sampleLedger().toJson()),
  );
}
