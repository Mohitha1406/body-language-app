import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'dart:io';
import 'theme_provider.dart';
import 'main.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();

  static String? _currentUserKeySuffix() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) return user.id;
    } catch (_) {}
    return null;
  }

  static String _sessionKeyForUser(String userId) => 'sessions_$userId';
  static String _journalKeyForUser(String userId) => 'journal_notes_$userId';

  static Map<String, dynamic> _stripLocalOnlyFields(Map<String, dynamic> s) {
    final copy = Map<String, dynamic>.from(s);
    copy.remove('video_path');
    return copy;
  }

  static String _sessionDedupKey(Map<String, dynamic> s) {
    if (s['id'] != null && s['id'].toString().isNotEmpty) {
      return s['id'].toString();
    }
    return '${s['date'] ?? ''}_${s['time'] ?? ''}_${s['score'] ?? ''}_${s['duration'] ?? ''}';
  }

  static Future<void> saveAllSessions(List<Map<String, dynamic>> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = sessions.map((s) => jsonEncode(s)).toList();
    await prefs.setStringList('sessions', encoded);

    final userId = _currentUserKeySuffix();
    if (userId != null) {
      await prefs.setStringList(_sessionKeyForUser(userId), encoded);
      try {
        final cloudSessions =
            sessions.take(40).map(_stripLocalOnlyFields).toList();
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'sessions': cloudSessions}),
        );
      } catch (e) {
        debugPrint('Cloud session sync skipped: $e');
      }
    }
  }

  static Future<List<Map<String, dynamic>>> getAllSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('sessions') ?? [];
    final list = <Map<String, dynamic>>[];
    for (final s in raw) {
      try {
        list.add(jsonDecode(s) as Map<String, dynamic>);
      } catch (_) {}
    }
    return list;
  }

  static Future<void> saveStandaloneNotes(List<Map<String, dynamic>> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = notes.map((n) => jsonEncode(n)).toList();
    await prefs.setStringList('journal_notes', encoded);

    final userId = _currentUserKeySuffix();
    if (userId != null) {
      await prefs.setStringList(_journalKeyForUser(userId), encoded);
      try {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'journal_notes': notes.take(50).toList()}),
        );
      } catch (e) {
        debugPrint('Cloud journal sync skipped: $e');
      }
    }
  }

  static Future<List<Map<String, dynamic>>> getStandaloneNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('journal_notes') ?? [];
    final list = <Map<String, dynamic>>[];
    for (final s in raw) {
      try {
        list.add(jsonDecode(s) as Map<String, dynamic>);
      } catch (_) {}
    }
    return list;
  }

  static Future<void> restoreSessionsForCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    User? user;
    try {
      final res = await Supabase.instance.client.auth
          .getUser()
          .timeout(const Duration(seconds: 8));
      user = res.user;
    } catch (_) {
      try {
        user = Supabase.instance.client.auth.currentUser;
      } catch (_) {}
    }
    if (user == null) return;

    // 1. Merge local user-keyed sessions + any active legacy sessions + Supabase userMetadata sessions
    final merged = <String, Map<String, dynamic>>{};

    void addList(List<dynamic> items) {
      for (final item in items) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          merged[_sessionDedupKey(m)] = m;
        }
      }
    }

    final cloudRaw = user.userMetadata?['sessions'];
    if (cloudRaw is List) {
      addList(cloudRaw);
    }

    final userLocalRaw = prefs.getStringList(_sessionKeyForUser(user.id)) ?? [];
    for (final s in userLocalRaw) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        merged[_sessionDedupKey(m)] = m;
      } catch (_) {}
    }

    final activeRaw = prefs.getStringList('sessions') ?? [];
    for (final s in activeRaw) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        final key = _sessionDedupKey(m);
        if (!merged.containsKey(key)) {
          merged[key] = m;
        }
      } catch (_) {}
    }

    final restoredSessions = merged.values.toList()
      ..sort((a, b) {
        final ta = (a['timestamp'] as num?)?.toInt() ?? 0;
        final tb = (b['timestamp'] as num?)?.toInt() ?? 0;
        return tb.compareTo(ta);
      });

    final encodedSessions = restoredSessions.map((s) => jsonEncode(s)).toList();
    await prefs.setStringList('sessions', encodedSessions);
    await prefs.setStringList(_sessionKeyForUser(user.id), encodedSessions);

    // 2. Restore standalone journal notes
    final mergedNotes = <String, Map<String, dynamic>>{};
    final cloudNotesRaw = user.userMetadata?['journal_notes'];
    if (cloudNotesRaw is List) {
      for (final item in cloudNotesRaw) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final k = (m['id'] ?? '${m['date']}_${m['time']}_${m['note']}').toString();
          mergedNotes[k] = m;
        }
      }
    }
    for (final s in prefs.getStringList(_journalKeyForUser(user.id)) ?? <String>[]) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        final k = (m['id'] ?? '${m['date']}_${m['time']}_${m['note']}').toString();
        mergedNotes[k] = m;
      } catch (_) {}
    }
    for (final s in prefs.getStringList('journal_notes') ?? <String>[]) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        final k = (m['id'] ?? '${m['date']}_${m['time']}_${m['note']}').toString();
        mergedNotes.putIfAbsent(k, () => m);
      } catch (_) {}
    }

    final restoredNotes = mergedNotes.values.toList()
      ..sort((a, b) {
        final ta = (a['timestamp'] as num?)?.toInt() ?? 0;
        final tb = (b['timestamp'] as num?)?.toInt() ?? 0;
        return tb.compareTo(ta);
      });
    final encodedNotes = restoredNotes.map((n) => jsonEncode(n)).toList();
    await prefs.setStringList('journal_notes', encodedNotes);
    await prefs.setStringList(_journalKeyForUser(user.id), encodedNotes);

    // 3. Restore extended profile fields from cloud userMetadata if present
    final meta = user.userMetadata ?? {};
    for (final key in [
      'user_username',
      'user_occupation_type',
      'user_occupation_detail',
      'user_bio',
      'user_goal',
    ]) {
      final val = meta[key]?.toString();
      if (val != null && val.isNotEmpty) {
        await prefs.setString(key, val);
      }
    }
    final targetScore = meta['user_target_score'];
    if (targetScore is num) {
      await prefs.setInt('user_target_score', targetScore.toInt());
    }
  }

  static Future<void> saveLocalSessionsOnly(
      List<Map<String, dynamic>> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = sessions.map((s) => jsonEncode(s)).toList();
    await prefs.setStringList('sessions', encoded);
    final userId = _currentUserKeySuffix();
    if (userId != null) {
      await prefs.setStringList(_sessionKeyForUser(userId), encoded);
    }
  }

  static Future<void> syncSessionsToCloudInBackground() async {
    try {
      await restoreSessionsForCurrentUser();
      final merged = await getAllSessions();
      final userId = _currentUserKeySuffix();
      if (userId != null) {
        final cloudSessions =
            merged.take(40).map(_stripLocalOnlyFields).toList();
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'sessions': cloudSessions}),
        );
      }
    } catch (e) {
      debugPrint('Background cloud session sync skipped: $e');
    }
  }

  static Future<void> prepareForLogout() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _currentUserKeySuffix();
    if (userId != null) {
      final activeSessions = prefs.getStringList('sessions');
      if (activeSessions != null) {
        await prefs.setStringList(_sessionKeyForUser(userId), activeSessions);
      }
      final activeNotes = prefs.getStringList('journal_notes');
      if (activeNotes != null) {
        await prefs.setStringList(_journalKeyForUser(userId), activeNotes);
      }
    }
    await prefs.remove('is_logged_in');
    await prefs.remove('user_name');
    await prefs.remove('user_email');
    await prefs.remove('user_phone');
    await prefs.remove('user_avatar_path');
    await prefs.remove('user_username');
    await prefs.remove('user_occupation_type');
    await prefs.remove('user_occupation_detail');
    await prefs.remove('user_bio');
    await prefs.remove('user_goal');
    await prefs.remove('user_target_score');
    await prefs.remove('sessions');
    await prefs.remove('journal_notes');
  }

  static Future<void> addSession(
    double score, {
    double postureScore = 0.0,
    double headStabilityScore = 0.0,
    double gestureScore = 0.0,
    String duration = '15 sec',
    String? videoPath,
  }) async {
    String? savedVideoPath;
    if (!kIsWeb && videoPath != null && videoPath.isNotEmpty) {
      try {
        final appDir = await getApplicationDocumentsDirectory();
        final fileName = 'session_${DateTime.now().millisecondsSinceEpoch}.mp4';
        final targetFile = File('${appDir.path}/$fileName');
        final sourceFile = File(videoPath);
        if (await sourceFile.exists()) {
          await sourceFile.copy(targetFile.path);
          savedVideoPath = targetFile.path;
        }
      } catch (e) {
        debugPrint('Error saving session video: $e');
      }
    }

    final sessions = await getAllSessions();
    final now = DateTime.now();
    final sessionMap = <String, dynamic>{
      'id': '${now.millisecondsSinceEpoch}',
      'timestamp': now.millisecondsSinceEpoch,
      'date':
          '${now.day} ${_month(now.month)} ${now.year}',
      'time':
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      'score': score.toInt(),
      'posture_score': postureScore.toInt(),
      'head_stability_score': headStabilityScore.toInt(),
      'gesture_score': gestureScore.toInt(),
      'duration': duration,
      'rating': 0,
    };
    if (savedVideoPath != null) {
      sessionMap['video_path'] = savedVideoPath;
    }
    sessions.insert(0, sessionMap);
    await saveLocalSessionsOnly(sessions);
    // Sync to cloud in the background so ResultsScreen opens immediately
    syncSessionsToCloudInBackground();
  }

  static String _month(int m) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[m - 1];
  }
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    await HistoryScreen.restoreSessionsForCurrentUser();
    final prefs = await SharedPreferences.getInstance();
    final List<String> raw =
        prefs.getStringList('sessions') ?? [];
    if (mounted) {
      setState(() {
        _sessions = raw
            .map((s) => jsonDecode(s) as Map<String, dynamic>)
            .toList();
        _loading = false;
      });
    }
  }

  Future<void> _deleteSession(int index) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Session',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Delete this session? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final sessions = await HistoryScreen.getAllSessions();
      if (index >= 0 && index < sessions.length) {
        sessions.removeAt(index);
        await HistoryScreen.saveAllSessions(sessions);
        _loadSessions();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Session deleted')),
          );
        }
      }
    }
  }

  Color _scoreColor(int score) {
    if (score >= 75) return const Color(0xFF10B981);
    if (score >= 50) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Session History',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                  color: Color(0xFF1A73E8)))
          : _sessions.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history,
                          size: 60, color: Colors.grey),
                      SizedBox(height: 16),
                      Text('No sessions yet',
                          style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey)),
                      Text('Start your first analysis!',
                          style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: _sessions.length,
                  itemBuilder: (context, index) {
                    final session = _sessions[index];
                    final rating = session['rating'] as int? ?? 0;

                    return Dismissible(
                      key: Key('session_${index}_${session['date']}'),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            title: const Text('Delete Session',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            content: const Text(
                                'Delete this session? This cannot be undone.'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEF4444),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                      },
                      onDismissed: (direction) async {
                        final sessions = await HistoryScreen.getAllSessions();
                        if (index >= 0 && index < sessions.length) {
                          sessions.removeAt(index);
                          await HistoryScreen.saveAllSessions(sessions);
                          _loadSessions();
                        }
                      },
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.centerRight,
                        child: const Icon(Icons.delete_forever_rounded,
                            color: Colors.white, size: 28),
                      ),
                      child: GestureDetector(
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  SessionDetailScreen(session: session),
                            ),
                          );
                          _loadSessions();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: _scoreColor(session['score'])
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                      '${session['score']}%',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: _scoreColor(
                                              session['score']))),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(session['date'],
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: isDark
                                                ? Colors.white
                                                : const Color(0xFF1A1A2E))),
                                    const SizedBox(height: 4),
                                    Text(
                                        '${session['time']} · ${session['duration']}',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[500])),
                                    if (session['note'] != null &&
                                        session['note'].toString().isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        session['note'].toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: isDark
                                              ? Colors.white60
                                              : Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                    if (rating > 0) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: List.generate(
                                          rating,
                                          (i) => const Icon(
                                            Icons.star_rounded,
                                            size: 14,
                                            color: Color(0xFFF59E0B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 20, color: Colors.grey),
                                onPressed: () => _deleteSession(index),
                              ),
                              Icon(Icons.arrow_forward_ios_rounded,
                                  size: 14, color: Colors.grey[400]),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}