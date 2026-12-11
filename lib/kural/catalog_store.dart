import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import 'quote.dart';

/// The complete free catalog is seeded from assets. Network data and a guest's
/// favorites remain available offline between launches.
class CatalogStore {
  CatalogStore({Database? database}) : _db = database;

  /// Bump whenever the text in assets/data/quotes.json is corrected, so that
  /// installed apps reload it.
  static const bundledRevision = '2';

  Database? _db;
  Database get db => _db!;

  Future<void> open() async {
    // Not skipped when already open: a failed load is retried.
    _db ??= await _openFile();
    await loadBundled();
  }

  Future<Database> _openFile() async => databaseFactory.openDatabase(
    '${await getDatabasesPath()}/nex30_quotes.db',
    options: OpenDatabaseOptions(
      version: 1,
      // The background refresh opens this file while the app may still be
      // writing to it. By default a debug build then rolls that write back.
      rollbackActiveTransactionOnOpen: false,
      onCreate: (db, _) async {
        await db.execute('''
            create table quotes (
              id text primary key,
              payload text not null,
              kural_number integer,
              category text not null,
              is_pro integer not null default 0
            )
          ''');
        await db.execute('''
            create table favorites (
              owner text not null,
              quote_id text not null,
              primary key (owner, quote_id)
            )
          ''');
        await db.execute('''
            create table settings (key text primary key, value text not null)
          ''');
        await db.execute('''
            create table favorite_outbox (
              owner text not null,
              quote_id text not null,
              desired integer not null,
              primary key (owner, quote_id)
            )
          ''');
      },
    ),
  );

  /// Writes the bundled quotes on first launch and again after a revision bump.
  /// Rows are replaced by id, so favourites and downloaded Pro quotes stay.
  Future<void> loadBundled() async {
    if (await setting('bundled_revision') == bundledRevision) return;
    final raw = await rootBundle.loadString('assets/data/quotes.json');
    await saveQuotes(
      (jsonDecode(raw) as List).cast<Map<String, dynamic>>().map(
        Quote.fromJson,
      ),
    );
    // Keep an existing sync version: resetting it would fetch the server copy
    // again, which may not carry the correction yet.
    if (await setting('quotes_version') == null) {
      await setSetting('quotes_version', '1');
    }
    await setSetting('bundled_revision', bundledRevision);
  }

  Future<List<Quote>> allQuotes() async {
    final rows = await db.query('quotes', orderBy: 'kural_number, id');
    return rows
        .map((row) => Quote.fromJson(jsonDecode(row['payload']! as String)))
        .toList();
  }

  Future<void> saveQuotes(Iterable<Quote> quotes) async {
    final batch = db.batch();
    for (final quote in quotes) {
      batch.insert('quotes', {
        'id': quote.id,
        'payload': jsonEncode(quote.toJson()),
        'kural_number': quote.number,
        'category': quote.category,
        'is_pro': quote.pro ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> removeProQuotes() =>
      db.delete('quotes', where: 'is_pro = 1').then((_) {});

  Future<Set<String>> favorites(String owner) async => (await db.query(
    'favorites',
    columns: ['quote_id'],
    where: 'owner = ?',
    whereArgs: [owner],
  )).map((row) => row['quote_id']! as String).toSet();

  Future<void> setFavorite(String owner, String quoteId, bool value) async {
    if (value) {
      await db.insert('favorites', {
        'owner': owner,
        'quote_id': quoteId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete(
        'favorites',
        where: 'owner = ? and quote_id = ?',
        whereArgs: [owner, quoteId],
      );
    }
    if (owner != 'guest') {
      await db.insert('favorite_outbox', {
        'owner': owner,
        'quote_id': quoteId,
        'desired': value ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> saveRemoteFavorite(
    String owner,
    String quoteId,
    bool value,
  ) async {
    if (value) {
      await db.insert('favorites', {
        'owner': owner,
        'quote_id': quoteId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db.delete(
        'favorites',
        where: 'owner = ? and quote_id = ?',
        whereArgs: [owner, quoteId],
      );
    }
  }

  Future<List<Map<String, Object?>>> pendingFavorites(String owner) =>
      db.query('favorite_outbox', where: 'owner = ?', whereArgs: [owner]);

  Future<void> clearPendingFavorite(String owner, String quoteId) => db
      .delete(
        'favorite_outbox',
        where: 'owner = ? and quote_id = ?',
        whereArgs: [owner, quoteId],
      )
      .then((_) {});

  Future<void> clearFavorites(String owner) => db
      .delete('favorites', where: 'owner = ?', whereArgs: [owner])
      .then((_) {});

  Future<String?> setting(String key) async {
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  Future<void> setSetting(String key, String value) async {
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
