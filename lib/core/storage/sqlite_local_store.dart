import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/chat_message.dart';
import '../../models/outbox_item.dart';
import '../../models/read_state.dart';
import '../cache/cache_policy.dart';
import 'local_store.dart';

/// SQLite-кэш в каталоге документов приложения: `messenger_cache.db`.
class SqliteLocalStore implements LocalStore {
  SqliteLocalStore(this._db, {this.policy = const CachePolicy()});

  final Database _db;
  final CachePolicy policy;

  static const fileName = 'messenger_cache.db';
  static const schemaVersion = 1;

  static Future<SqliteLocalStore> open({
    DatabaseFactory? factory,
    String? path,
    CachePolicy policy = const CachePolicy(),
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath =
        path ??
        p.join((await getApplicationDocumentsDirectory()).path, fileName);
    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: (db, version) async {
          await _create(db);
        },
      ),
    );
    return SqliteLocalStore(db, policy: policy);
  }

  static Future<void> _create(Database db) async {
    await db.execute('''
      CREATE TABLE channels (
        account TEXT NOT NULL,
        name TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (account, name)
      )
    ''');
    await db.execute('''
      CREATE TABLE messages (
        account TEXT NOT NULL,
        channel TEXT NOT NULL,
        server_id TEXT NOT NULL,
        author TEXT NOT NULL,
        recipient TEXT NOT NULL,
        kind TEXT NOT NULL,
        body TEXT NOT NULL,
        image_link TEXT,
        time_ms INTEGER,
        PRIMARY KEY (account, channel, server_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE read_state (
        account TEXT NOT NULL,
        channel TEXT NOT NULL,
        unread INTEGER NOT NULL,
        last_read_id TEXT,
        baseline_id TEXT,
        PRIMARY KEY (account, channel)
      )
    ''');
    await db.execute('''
      CREATE TABLE channel_settings (
        account TEXT NOT NULL,
        channel TEXT NOT NULL,
        muted INTEGER NOT NULL,
        PRIMARY KEY (account, channel)
      )
    ''');
    await db.execute('''
      CREATE TABLE notified_ids (
        account TEXT NOT NULL,
        channel TEXT NOT NULL,
        server_id TEXT NOT NULL,
        PRIMARY KEY (account, channel, server_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE outbox (
        account TEXT NOT NULL,
        local_id TEXT NOT NULL,
        channel TEXT NOT NULL,
        author TEXT NOT NULL,
        body TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        status TEXT NOT NULL,
        server_id TEXT,
        sequence INTEGER NOT NULL,
        PRIMARY KEY (account, local_id)
      )
    ''');
  }

  @override
  Future<void> saveChannels(String account, List<String> names) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      await txn.delete('channels', where: 'account = ?', whereArgs: [account]);
      for (final name in names) {
        final trimmed = name.trim();
        if (trimmed.isEmpty) continue;
        await txn.insert('channels', {
          'account': account,
          'name': trimmed,
          'updated_at': now,
        });
      }
    });
  }

  @override
  Future<List<String>> readChannels(String account) async {
    final rows = await _db.query(
      'channels',
      columns: ['name'],
      where: 'account = ?',
      whereArgs: [account],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map((row) => row['name']! as String).toList();
  }

  @override
  Future<void> saveMessages(
    String account,
    String channel,
    List<ChatMessage> messages, {
    int? keepNewest,
  }) async {
    final limit = keepNewest ?? policy.maxMessagesPerChannel;
    await _db.transaction((txn) async {
      for (final message in messages) {
        final id = message.serverId;
        if (id == null) continue;
        await txn.insert('messages', {
          'account': account,
          'channel': channel,
          'server_id': id,
          'author': message.from,
          'recipient': message.to,
          'kind': message.body.kind.name,
          'body': message.body.text,
          'image_link': message.body.imageLink,
          'time_ms': message.sentAt?.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final rows = await txn.query(
        'messages',
        columns: ['server_id'],
        where: 'account = ? AND channel = ?',
        whereArgs: [account, channel],
      );
      final ids = rows.map((row) => row['server_id']! as String).toList()
        ..sort((a, b) {
          final left = int.tryParse(a) ?? 0;
          final right = int.tryParse(b) ?? 0;
          return right.compareTo(left);
        });
      final drop = ids.length <= limit ? const <String>[] : ids.sublist(limit);
      for (final id in drop) {
        await txn.delete(
          'messages',
          where: 'account = ? AND channel = ? AND server_id = ?',
          whereArgs: [account, channel, id],
        );
      }
    });
  }

  @override
  Future<List<ChatMessage>> readMessages(String account, String channel) async {
    final rows = await _db.query(
      'messages',
      where: 'account = ? AND channel = ?',
      whereArgs: [account, channel],
    );
    final messages = rows.map(_messageFromRow).toList()
      ..sort(ChatMessage.compare);
    return messages;
  }

  @override
  Future<Set<String>> channelsWithMessages(String account) async {
    final rows = await _db.query(
      'messages',
      distinct: true,
      columns: ['channel'],
      where: 'account = ?',
      whereArgs: [account],
    );
    return rows.map((row) => row['channel']! as String).toSet();
  }

  @override
  Future<ReadState> readState(String account, String channel) async {
    final rows = await _db.query(
      'read_state',
      where: 'account = ? AND channel = ?',
      whereArgs: [account, channel],
      limit: 1,
    );
    if (rows.isEmpty) return ReadState(channel: channel, unread: 0);
    return _stateFromRow(rows.single);
  }

  @override
  Future<Map<String, ReadState>> readStates(String account) async {
    final rows = await _db.query(
      'read_state',
      where: 'account = ?',
      whereArgs: [account],
    );
    return {
      for (final row in rows) row['channel']! as String: _stateFromRow(row),
    };
  }

  @override
  Future<void> saveState(String account, ReadState state) async {
    await _db.insert('read_state', {
      'account': account,
      'channel': state.channel,
      'unread': state.unread,
      'last_read_id': state.lastReadId,
      'baseline_id': state.baselineId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<bool> isMuted(String account, String channel) async {
    final rows = await _db.query(
      'channel_settings',
      columns: ['muted'],
      where: 'account = ? AND channel = ?',
      whereArgs: [account, channel],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    return (rows.single['muted'] as int) != 0;
  }

  @override
  Future<void> setMuted(String account, String channel, bool muted) async {
    await _db.insert('channel_settings', {
      'account': account,
      'channel': channel,
      'muted': muted ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<Map<String, bool>> readMutes(String account) async {
    final rows = await _db.query(
      'channel_settings',
      where: 'account = ?',
      whereArgs: [account],
    );
    return {
      for (final row in rows)
        row['channel']! as String: (row['muted'] as int) != 0,
    };
  }

  @override
  Future<void> rememberNotified(
    String account,
    String channel,
    List<String> serverIds,
  ) async {
    if (serverIds.isEmpty) return;
    await _db.transaction((txn) async {
      for (final id in serverIds) {
        await txn.insert('notified_ids', {
          'account': account,
          'channel': channel,
          'server_id': id,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  @override
  Future<Set<String>> notifiedIds(String account, String channel) async {
    final rows = await _db.query(
      'notified_ids',
      columns: ['server_id'],
      where: 'account = ? AND channel = ?',
      whereArgs: [account, channel],
    );
    return rows.map((row) => row['server_id']! as String).toSet();
  }

  @override
  Future<void> upsertOutbox(OutboxItem item) async {
    await _db.insert('outbox', {
      'account': item.account,
      'local_id': item.localId,
      'channel': item.channel,
      'author': item.author,
      'body': item.text,
      'created_at': item.createdAt.millisecondsSinceEpoch,
      'status': item.status.name,
      'server_id': item.serverId,
      'sequence': item.sequence,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<OutboxItem>> readOutbox(String account) async {
    final rows = await _db.query(
      'outbox',
      where: 'account = ?',
      whereArgs: [account],
      orderBy: 'created_at ASC, sequence ASC',
    );
    return rows.map(_outboxFromRow).toList();
  }

  @override
  Future<void> deleteOutbox(String account, String localId) async {
    await _db.delete(
      'outbox',
      where: 'account = ? AND local_id = ?',
      whereArgs: [account, localId],
    );
  }

  @override
  Future<void> deleteAccount(String account) async {
    await _db.transaction((txn) async {
      for (final table in ['channels', 'messages', 'outbox']) {
        await txn.delete(table, where: 'account = ?', whereArgs: [account]);
      }
    });
  }

  ChatMessage _messageFromRow(Map<String, Object?> row) {
    final id = row['server_id']! as String;
    final kind = row['kind'] as String;
    final link = row['image_link'] as String?;
    final body = switch (kind) {
      'image' => MessageBody.image(link ?? ''),
      'text' => MessageBody.text(row['body'] as String? ?? ''),
      _ => const MessageBody.unsupported(),
    };
    final millis = row['time_ms'] as int?;
    return ChatMessage(
      localId: 'server-$id',
      sequence: int.tryParse(id) ?? 0,
      serverId: id,
      from: row['author'] as String? ?? '',
      to: row['recipient'] as String? ?? '',
      body: body,
      sentAt: millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true).toLocal(),
      status: SendStatus.sent,
    );
  }

  ReadState _stateFromRow(Map<String, Object?> row) {
    return ReadState(
      channel: row['channel']! as String,
      unread: row['unread'] as int? ?? 0,
      lastReadId: row['last_read_id'] as String?,
      baselineId: row['baseline_id'] as String?,
    );
  }

  OutboxItem _outboxFromRow(Map<String, Object?> row) {
    return OutboxItem(
      localId: row['local_id']! as String,
      account: row['account']! as String,
      channel: row['channel']! as String,
      author: row['author']! as String,
      text: row['body']! as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
      status: OutboxStatus.values.byName(row['status']! as String),
      serverId: row['server_id'] as String?,
      sequence: row['sequence'] as int? ?? 0,
    );
  }
}
