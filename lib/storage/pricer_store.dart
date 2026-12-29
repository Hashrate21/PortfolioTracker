import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../pricing/pricer.dart';

abstract class PricerStore {
  Future<PricerForm> load();
  Future<void> save(PricerForm form);
}

class MemoryPricerStore implements PricerStore {
  MemoryPricerStore([PricerForm? form]) : _form = form ?? const PricerForm();

  PricerForm _form;

  @override
  Future<PricerForm> load() async => _form;

  @override
  Future<void> save(PricerForm form) async {
    _form = form;
  }
}

class FilePricerStore implements PricerStore {
  FilePricerStore(this.file);

  final File file;
  Future<void> _writes = Future.value();

  static Future<FilePricerStore> open() async {
    final override = Platform.environment['INVESTMENT_TRACKER_DATA'];
    if (override != null && override.trim().isNotEmpty) {
      final ledger = File(override);
      await ledger.parent.create(recursive: true);
      return FilePricerStore(File('${ledger.parent.path}/pricer.json'));
    }
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return FilePricerStore(File('${dir.path}/pricer.json'));
  }

  @override
  Future<PricerForm> load() async {
    if (!await file.exists()) return const PricerForm();
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return const PricerForm();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const PricerForm();
      return PricerForm.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException {
      return const PricerForm();
    }
  }

  @override
  Future<void> save(PricerForm form) {
    final written = _writes.then((_) => _write(form));
    _writes = written.catchError((_) {});
    return written;
  }

  Future<void> _write(PricerForm form) async {
    await file.parent.create(recursive: true);
    final encoded = const JsonEncoder.withIndent('  ').convert(form.toJson());
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(file.path);
  }
}
