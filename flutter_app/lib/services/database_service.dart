import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../logger.dart';

/// Clé de la table conversations.
const String kConversationsTable = 'conversations';

/// Clé de la table messages.
const String kMessagesTable = 'messages';

/// Clé de la table tool_runs.
const String kToolRunsTable = 'tool_runs';

/// Clé de la table attachments.
const String kAttachmentsTable = 'attachments';

/// Clé de la table approvals.
const String kApprovalsTable = 'approvals';

/// Service de persistance locale (SQLite) pour le runtime agent :
/// conversations, messages, tool_runs, attachments et approvals.
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  static Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    final db = await _init();
    _db = db;
    return db;
  }

  Future<Database> _init() async {
    if (Platform.isAndroid || Platform.isIOS) {
      throw UnsupportedError('DatabaseService utilise SQLite natif (desktop).');
    }
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}${Platform.pathSeparator}aura.db';
    final db = await databaseFactoryFfi
        .openDatabase(path, options: OpenDatabaseOptions());
    await db.execute('PRAGMA journal_mode = WAL');
    await db.execute('PRAGMA foreign_keys = ON');
    await _runMigrations(db);
    return db;
  }

  Future<void> _runMigrations(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS conversations (
        id TEXT PRIMARY KEY NOT NULL,
        title TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (chat_id) REFERENCES conversations(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tool_runs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id TEXT NOT NULL,
        tool_name TEXT NOT NULL,
        input TEXT NOT NULL,
        output TEXT NOT NULL,
        ok INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (chat_id) REFERENCES conversations(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS attachments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id TEXT NOT NULL,
        path TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (chat_id) REFERENCES conversations(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS approvals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id TEXT NOT NULL,
        tool_name TEXT NOT NULL,
        args TEXT NOT NULL,
        decision TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (chat_id) REFERENCES conversations(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS kv_store (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    final cols = await db.rawQuery('PRAGMA table_info(conversations)');
    if (cols.isEmpty) {
      await db.execute('''
        CREATE TABLE conversations (
          id TEXT PRIMARY KEY NOT NULL,
          title TEXT NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
    }
    final msgCols = await db.rawQuery('PRAGMA table_info(messages)');
    if (msgCols.isEmpty) {
      await db.execute('''
        CREATE TABLE messages (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          chat_id TEXT NOT NULL,
          role TEXT NOT NULL,
          content TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
    }
  }

  Future<String> createConversation(String id, String title) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert(kConversationsTable, {
      'id': id,
      'title': title,
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  Future<void> _ensureConversation(Database db, String chatId) async {
    final now = DateTime.now().toIso8601String();
    await db.insert(kConversationsTable, {
      'id': chatId,
      'title': 'Chat',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> upsertMessage({
    required String chatId,
    required String role,
    required String content,
  }) async {
    final db = await database;
    await _ensureConversation(db, chatId);
    await db.insert(kMessagesTable, {
      'chat_id': chatId,
      'role': role,
      'content': content,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>?> getConversations() async {
    final db = await database;
    return db.rawQuery('''
      SELECT * FROM conversations ORDER BY updated_at DESC
    ''');
  }

  /// Indique si la base contient au moins une conversation.
  Future<bool> hasConversations() async {
    final db = await database;
    final rows = await db.rawQuery('SELECT 1 FROM conversations LIMIT 1');
    return rows.isNotEmpty;
  }

  /// Récupère les messages d'une conversation dans l'ordre chronologique.
  Future<List<Map<String, dynamic>>> getMessages(String chatId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT * FROM messages WHERE chat_id = ? ORDER BY id ASC',
      [chatId],
    );
  }

  /// Récupère les exécutions d'outils d'une conversation.
  Future<List<Map<String, dynamic>>> getToolRuns(String chatId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT * FROM tool_runs WHERE chat_id = ? ORDER BY id ASC',
      [chatId],
    );
  }

  /// Récupère les pièces jointes d'une conversation.
  Future<List<Map<String, dynamic>>> getAttachments(String chatId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT * FROM attachments WHERE chat_id = ? ORDER BY id ASC',
      [chatId],
    );
  }

  Future<void> upsertToolRun({
    required String chatId,
    required String toolName,
    required String input,
    required String output,
    required bool ok,
  }) async {
    final db = await database;
    await _ensureConversation(db, chatId);
    await db.insert(kToolRunsTable, {
      'chat_id': chatId,
      'tool_name': toolName,
      'input': input,
      'output': output,
      'ok': ok ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> recordApproval({
    required String chatId,
    required String toolName,
    required String args,
    required String decision,
  }) async {
    final db = await database;
    await _ensureConversation(db, chatId);
    await db.insert(kApprovalsTable, {
      'chat_id': chatId,
      'tool_name': toolName,
      'args': args,
      'decision': decision,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> recordAttachment({
    required String chatId,
    required String path,
  }) async {
    final db = await database;
    await _ensureConversation(db, chatId);
    await db.insert(kAttachmentsTable, {
      'chat_id': chatId,
      'path': path,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Migre les données legacy SharedPreferences vers SQLite (une fois).
  /// Enregistre un instantané JSON des conversations (source de vérité desktop).
  Future<void> saveChatsSnapshot(String json) async {
    if (Platform.isAndroid || Platform.isIOS) return;
    final db = await database;
    await db.insert(
      'kv_store',
      {'key': 'chats_snapshot', 'value': json},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Charge l'instantané JSON des conversations, ou `null` s'il est absent.
  Future<String?> loadChatsSnapshot() async {
    if (Platform.isAndroid || Platform.isIOS) return null;
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT value FROM kv_store WHERE key = ?',
      ['chats_snapshot'],
    );
    if (rows.isEmpty) return null;
    return rows.first['value']?.toString();
  }

  Future<void> migrateFromSharedPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('db_migrated') == true) return;
    // Si un snapshot existe déjà (source de vérité), inutile de migrer.
    if (await loadChatsSnapshot() != null) {
      await prefs.setBool('db_migrated', true);
      return;
    }
    final raw = prefs.getString('chats');
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final chats = (data['chats'] as List).cast<Map<String, dynamic>>();
      final db = await database;
      final batch = db.batch();
      final now = DateTime.now().toIso8601String();
      for (var i = 0; i < chats.length; i++) {
        final c = chats[i];
        // Id unique et stable (le titre peut être dupliqué).
        final id = 'migrated_${i}_${now.hashCode}';
        final title = c['title']?.toString() ?? 'New Chat';
        batch.insert(kConversationsTable, {
          'id': id,
          'title': title,
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        final msgs = (c['messages'] as List? ?? []).cast<Map<String, dynamic>>();
        for (final m in msgs) {
          batch.insert(kMessagesTable, {
            'chat_id': id,
            'role': m['isUser'] == true ? 'user' : 'assistant',
            'content': m['text']?.toString() ?? '',
            'created_at': now,
          });
        }
        final docks = c['toolDocks'] as List?;
        if (docks != null) {
          for (final d in docks) {
            batch.insert(kToolRunsTable, {
              'chat_id': id,
              'tool_name': d['name']?.toString() ?? '',
              'input': d['input']?.toString() ?? '',
              'output': d['output']?.toString() ?? '',
              'ok': (d['ok'] as bool? ?? true) ? 1 : 0,
              'created_at': now,
            });
          }
        }
      }
      await batch.commit();
      await prefs.setBool('db_migrated', true);
      AppLogger.info('Migration SharedPreferences -> SQLite terminée');
    } catch (e) {
      AppLogger.error('Migration SharedPreferences -> SQLite échouée: $e');
    }
  }
}
