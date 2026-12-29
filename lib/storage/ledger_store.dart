import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/ledger.dart';

abstract class LedgerStore {
  Future<Ledger> load();
  Future<void> save(Ledger ledger);
}

class MemoryLedgerStore implements LedgerStore {
  MemoryLedgerStore([Ledger? ledger]) : _ledger = ledger ?? Ledger();

  Ledger _ledger;

  @override
  Future<Ledger> load() async =>
      Ledger(accounts: _ledger.accounts, events: _ledger.events);

  @override
  Future<void> save(Ledger ledger) async {
    _ledger = Ledger(accounts: ledger.accounts, events: ledger.events);
  }
}

class FileLedgerStore implements LedgerStore {
  FileLedgerStore(this.file);

  final File file;

  static Future<FileLedgerStore> open() async {
    final override = Platform.environment['INVESTMENT_TRACKER_DATA'];
    if (override != null && override.trim().isNotEmpty) {
      final file = File(override);
      await file.parent.create(recursive: true);
      return FileLedgerStore(file);
    }
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return FileLedgerStore(File('${dir.path}/ledger.json'));
  }

  @override
  Future<Ledger> load() async {
    if (!await file.exists()) {
      return Ledger();
    }
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return Ledger();
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Ledger file is not a JSON object.');
    }
    return Ledger.fromJson(Map<String, Object?>.from(decoded));
  }

  @override
  Future<void> save(Ledger ledger) async {
    await file.parent.create(recursive: true);
    final encoded = const JsonEncoder.withIndent('  ').convert(ledger.toJson());
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(encoded);
    await temp.rename(file.path);
  }
}
