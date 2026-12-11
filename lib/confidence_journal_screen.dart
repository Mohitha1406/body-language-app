import 'package:flutter/material.dart';
import 'theme_provider.dart';
import 'history_screen.dart';

class ConfidenceJournalScreen extends StatefulWidget {
  const ConfidenceJournalScreen({super.key});

  @override
  State<ConfidenceJournalScreen> createState() =>
      _ConfidenceJournalScreenState();
}

class _ConfidenceJournalScreenState extends State<ConfidenceJournalScreen> {
  List<Map<String, dynamic>> _journalEntries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadJournalEntries();
  }

  Future<void> _loadJournalEntries() async {
    final sessions = await HistoryScreen.getAllSessions();
    final standalone = await HistoryScreen.getStandaloneNotes();

    final entries = <Map<String, dynamic>>[];

    for (int i = 0; i < sessions.length; i++) {
      final s = sessions[i];
      final note = s['note']?.toString().trim();
      if (note != null && note.isNotEmpty) {
        entries.add({
          ...s,
          '_source': 'session',
          '_index': i,
        });
      }
    }

    for (int i = 0; i < standalone.length; i++) {
      final n = standalone[i];
      final note = n['note']?.toString().trim();
      if (note != null && note.isNotEmpty) {
        entries.add({
          ...n,
          '_source': 'standalone',
          '_index': i,
        });
      }
    }

    entries.sort((a, b) {
      final ta = (a['timestamp'] as num?)?.toInt() ?? 0;
      final tb = (b['timestamp'] as num?)?.toInt() ?? 0;
      return tb.compareTo(ta);
    });

    if (mounted) {
      setState(() {
        _journalEntries = entries;
        _loading = false;
      });
    }
  }

  String _monthName(int m) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[m - 1];
  }

  Future<void> _showAddOrEditDialog({Map<String, dynamic>? existing}) async {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final controller =
        TextEditingController(text: existing?['note']?.toString() ?? '');
    final isEdit = existing != null;

    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isEdit ? 'Edit Journal Note' : 'Add Journal Note',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          maxLines: 5,
          autofocus: true,
          decoration: InputDecoration(
            hintText:
                'Write your reflection, posture goal, or practice notes...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                Navigator.pop(ctx, text);
              }
            },
            child: Text(isEdit ? 'Save Changes' : 'Add Note'),
          ),
        ],
      ),
    );

    if (saved == null || saved.isEmpty) return;

    if (!isEdit) {
      final now = DateTime.now();
      final notes = await HistoryScreen.getStandaloneNotes();
      notes.insert(0, {
        'id': 'note_${now.millisecondsSinceEpoch}',
        'timestamp': now.millisecondsSinceEpoch,
        'date': '${now.day} ${_monthName(now.month)} ${now.year}',
        'time':
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
        'note': saved,
      });
      await HistoryScreen.saveStandaloneNotes(notes);
    } else if (existing['_source'] == 'session') {
      final idx = existing['_index'] as int;
      final sessions = await HistoryScreen.getAllSessions();
      if (idx >= 0 && idx < sessions.length) {
        sessions[idx]['note'] = saved;
        await HistoryScreen.saveAllSessions(sessions);
      }
    } else {
      final idx = existing['_index'] as int;
      final notes = await HistoryScreen.getStandaloneNotes();
      if (idx >= 0 && idx < notes.length) {
        notes[idx]['note'] = saved;
        await HistoryScreen.saveStandaloneNotes(notes);
      }
    }

    await _loadJournalEntries();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEdit ? 'Journal note updated!' : 'Journal note added!'),
        ),
      );
    }
  }

  Future<void> _deleteEntry(Map<String, dynamic> entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Note',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Remove this journal note?'),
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

    if (confirm != true) return;

    if (entry['_source'] == 'session') {
      final idx = entry['_index'] as int;
      final sessions = await HistoryScreen.getAllSessions();
      if (idx >= 0 && idx < sessions.length) {
        sessions[idx].remove('note');
        await HistoryScreen.saveAllSessions(sessions);
      }
    } else {
      final idx = entry['_index'] as int;
      final notes = await HistoryScreen.getStandaloneNotes();
      if (idx >= 0 && idx < notes.length) {
        notes.removeAt(idx);
        await HistoryScreen.saveStandaloneNotes(notes);
      }
    }

    await _loadJournalEntries();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Journal note deleted')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A2E);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Confidence Journal',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_rounded),
            tooltip: 'Add Note',
            onPressed: () => _showAddOrEditDialog(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditDialog(),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Note'),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : _journalEntries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.edit_note_rounded,
                              size: 64, color: primaryColor),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Add notes to your sessions or write reflections to build your confidence journal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF6B7280),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () => _showAddOrEditDialog(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Add First Note'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 88),
                  itemCount: _journalEntries.length,
                  itemBuilder: (context, index) {
                    final entry = _journalEntries[index];
                    final date =
                        entry['date']?.toString() ?? 'Session Note';
                    final time = entry['time']?.toString() ?? '';
                    final note = entry['note']?.toString() ?? '';
                    final isSession = entry['_source'] == 'session';
                    final score = entry['score'] as int? ?? 0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 6,
                              decoration: BoxDecoration(
                                color: primaryColor,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(16),
                                  bottomLeft: Radius.circular(16),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(Icons.calendar_today_rounded,
                                                size: 14, color: primaryColor),
                                            const SizedBox(width: 6),
                                            Text(
                                              '$date${time.isNotEmpty ? " • $time" : ""}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: primaryColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: primaryColor
                                                    .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                isSession
                                                    ? 'Score: $score%'
                                                    : 'Journal',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: primaryColor,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.edit_outlined,
                                                  size: 18),
                                              color: primaryColor,
                                              tooltip: 'Edit Note',
                                              constraints:
                                                  const BoxConstraints(),
                                              padding: const EdgeInsets.only(
                                                  left: 8),
                                              onPressed: () =>
                                                  _showAddOrEditDialog(
                                                      existing: entry),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 18),
                                              color: Colors.grey,
                                              tooltip: 'Delete Note',
                                              constraints:
                                                  const BoxConstraints(),
                                              padding: const EdgeInsets.only(
                                                  left: 6),
                                              onPressed: () =>
                                                  _deleteEntry(entry),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      note,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.4,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
