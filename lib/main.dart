import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'theme_provider.dart';
import 'notifications_service.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';
import 'edit_profile_screen.dart';
import 'history_screen.dart';
import 'camera_screen.dart';
import 'login_screen.dart';
import 'about_screen.dart';
import 'tips_library_screen.dart';
import 'achievements_screen.dart';
import 'package:video_player/video_player.dart';
import 'otp_verification_screen.dart';
import 'reset_password_screen.dart';
import 'confidence_journal_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }
  await Supabase.initialize(
    url: 'https://ytnidlfsaqfcftwpajmd.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inl0bmlkbGZzYXFmY2Z0d3Bham1kIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODUxMjA0NjIsImV4cCI6MjEwMDY5NjQ2Mn0.LMiANZn4d8w7B8RS02JUJSklHMDTgV15zXXDrTPuvBc',
  );
  final prefs = await SharedPreferences.getInstance();
  final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
  final hasSeenOnboarding = prefs.getBool('has_seen_onboarding') ?? false;
  if (isLoggedIn) {
    await HistoryScreen.restoreSessionsForCurrentUser();
  }

  final themeProvider = await ThemeProvider.create();
  await NotificationService.init();
  await NotificationService.scheduleWeeklySummary();

  runApp(
    AppThemeProvider(
      themeProvider: themeProvider,
      child: MyApp(
        isLoggedIn: isLoggedIn,
        hasSeenOnboarding: hasSeenOnboarding,
      ),
    ),
  );
}

class MyApp extends StatefulWidget {
  final bool isLoggedIn;
  final bool hasSeenOnboarding;
  const MyApp({
    super.key,
    required this.isLoggedIn,
    required this.hasSeenOnboarding,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const ResetPasswordScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    return ListenableBuilder(
      listenable: themeProvider,
      builder: (context, _) {
        Widget initialHome;
        if (!widget.hasSeenOnboarding) {
          initialHome = OnboardingScreen(isLoggedIn: widget.isLoggedIn);
        } else {
          initialHome = widget.isLoggedIn ? const MainScreen() : const LoginScreen();
        }

        return MaterialApp(
          navigatorKey: navigatorKey,
          title: 'PresenceAI',
          debugShowCheckedModeBanner: false,
          theme: themeProvider.themeData,
          home: initialHome,
        );
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  String? _avatarPath;
  String _userName = 'User';
  String _userSubtitle = 'PresenceAI Coach';

  @override
  void initState() {
    super.initState();
    _loadDrawerProfile();
  }

  Future<void> _loadDrawerProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? 'User';
    final username = prefs.getString('user_username') ?? '';
    final occType = prefs.getString('user_occupation_type') ?? '';
    final avatar = prefs.getString('user_avatar_path');
    String subtitle = 'PresenceAI Coach';
    if (username.isNotEmpty && occType.isNotEmpty) {
      subtitle = '@$username · $occType';
    } else if (username.isNotEmpty) {
      subtitle = '@$username';
    } else if (occType.isNotEmpty) {
      subtitle = occType;
    }
    if (mounted) {
      setState(() {
        _userName = name;
        _userSubtitle = subtitle;
        _avatarPath = avatar;
      });
    }
  }

  Future<void> _logout() async {
    await HistoryScreen.prepareForLogout();
    await Supabase.instance.client.auth.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Widget _drawerItem(IconData icon, String title, VoidCallback onTap, Color primaryColor) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }

  Future<void> _openFromDrawer(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (mounted) {
      _loadDrawerProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PresenceAI'),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: themeProvider.headerColor),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      backgroundImage: getAvatarImageProvider(_avatarPath),
                      child: getAvatarImageProvider(_avatarPath) == null
                          ? Text(
                              _userName.isNotEmpty
                                  ? _userName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_userName,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold)),
                          Text(_userSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _drawerItem(Icons.home_rounded, 'Home', () {
                      Navigator.pop(context);
                    }, primaryColor),
                    _drawerItem(
                      Icons.person_rounded,
                      'Profile',
                      () => _openFromDrawer(const ProfileScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.history_rounded,
                      'History',
                      () => _openFromDrawer(const HistoryScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.edit_note_rounded,
                      'Confidence Journal',
                      () => _openFromDrawer(const ConfidenceJournalScreen()),
                      primaryColor,
                    ),
                    const Divider(),
                    _drawerItem(
                      Icons.notifications_rounded,
                      'Notifications',
                      () => _openFromDrawer(const NotificationsScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.bar_chart_rounded,
                      'Progress Report',
                      () => _openFromDrawer(const ProgressReportScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.settings_rounded,
                      'Settings',
                      () => _openFromDrawer(const SettingsScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.help_outline_rounded,
                      'Help & Support',
                      () => _openFromDrawer(const HelpSupportScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.info_outline_rounded,
                      'About App',
                      () => _openFromDrawer(const AboutScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.lightbulb_outline_rounded,
                      'Tips Library',
                      () => _openFromDrawer(const TipsLibraryScreen()),
                      primaryColor,
                    ),
                    _drawerItem(
                      Icons.emoji_events_outlined,
                      'Achievements',
                      () => _openFromDrawer(const AchievementsScreen()),
                      primaryColor,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              _drawerItem(Icons.logout_rounded, 'Logout', () {
                Navigator.pop(context);
                _logout();
              }, primaryColor),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
      body: const HomeScreen(),
    );
  }
}

// ── NOTIFICATIONS & SETTINGS SCREEN ────────────────────────────────
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, String>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRealNotifications();
  }

  Future<void> _loadRealNotifications() async {
    await HistoryScreen.restoreSessionsForCurrentUser();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('sessions') ?? [];
    final sessions =
        raw.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();

    final list = <Map<String, String>>[];
    if (sessions.isEmpty) {
      list.add({
        'icon': '👋',
        'title': 'Welcome to PresenceAI',
        'body':
            'Record your first 15-second session to unlock your personal body language baseline and star milestones.',
        'time': 'Today',
      });
    } else {
      final latest = sessions.first;
      final latestScore = (latest['score'] as num?)?.toInt() ?? 0;
      final latestDate = (latest['date'] ?? 'Recent').toString();
      list.add({
        'icon': '📊',
        'title': 'Latest Analysis: $latestScore%',
        'body':
            'Posture ${(latest['posture_score'] as num?)?.toInt() ?? latestScore}% · Head ${(latest['head_stability_score'] as num?)?.toInt() ?? latestScore}% · Gestures ${(latest['gesture_score'] as num?)?.toInt() ?? latestScore}%',
        'time': latestDate,
      });

      if (sessions.length >= 2) {
        final prevScore = (sessions[1]['score'] as num?)?.toInt() ?? 0;
        final diff = latestScore - prevScore;
        if (diff > 0) {
          list.add({
            'icon': '📈',
            'title': 'Score Improved (+$diff%)',
            'body':
                'Your confidence score jumped from $prevScore% to $latestScore% compared to your previous take.',
            'time': latestDate,
          });
        }
      }

      if (sessions.length >= 3) {
        list.add({
          'icon': '⭐',
          'title': 'Milestone Progress',
          'body':
              'You have completed ${sessions.length} practice sessions. Check your Star Milestones on the Home screen!',
          'time': 'Active',
        });
      }
    }

    if (mounted) {
      setState(() {
        _notifications = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final notifications = _notifications;

    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Notifications',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Activity & Alerts',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: themeProvider.textColor)),
                  const SizedBox(height: 12),
                  ...notifications.map((n) => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration:
                            themeProvider.softCardDecoration(radius: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                            child: Text(n['icon']!,
                                style: const TextStyle(fontSize: 22))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(n['title']!,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: themeProvider.textColor)),
                                Text(n['time']!,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: themeProvider.subTextColor)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(n['body']!,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: themeProvider.subTextColor,
                                    height: 1.4)),
                          ],
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _colorSwatch(
      BuildContext context, String code, String label, Color color) {
    final themeProvider = AppThemeProvider.of(context);
    final isSelected = themeProvider.accentName == code;

    return GestureDetector(
      onTap: () => themeProvider.setAccentColor(code),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: isSelected
                  ? Border.all(color: Colors.white, width: 3)
                  : null,
              boxShadow: [
                BoxShadow(
                    color: color.withOpacity(0.4),
                    blurRadius: isSelected ? 10 : 4)
              ],
            ),
            child: isSelected
                ? const Icon(Icons.check, color: Colors.white, size: 22)
                : null,
          ),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? color : Colors.grey)),
        ],
      ),
    );
  }
}

// ── PROGRESS REPORT SCREEN ───────────────────────────────────────
class ProgressReportScreen extends StatefulWidget {
  const ProgressReportScreen({super.key});

  @override
  State<ProgressReportScreen> createState() =>
      _ProgressReportScreenState();
}

class _ProgressReportScreenState
    extends State<ProgressReportScreen> {
  List<Map<String, dynamic>> _sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('sessions') ?? [];
    setState(() {
      _sessions = raw
          .map((s) => jsonDecode(s) as Map<String, dynamic>)
          .toList();
    });
  }

  void _compareLast2Sessions() {
    _showSessionCompareSheet(
      initialIndex1: 0,
      initialIndex2: 1,
      allowPicker: false,
    );
  }

  void _compareAnyTwoSessions() {
    _showSessionCompareSheet(
      initialIndex1: 1,
      initialIndex2: 0,
      allowPicker: true,
    );
  }

  void _showSessionCompareSheet({
    required int initialIndex1,
    required int initialIndex2,
    required bool allowPicker,
  }) {
    if (_sessions.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Need at least 2 practice sessions to compare')),
      );
      return;
    }

    int idxNew = initialIndex1.clamp(0, _sessions.length - 1);
    int idxOld = initialIndex2.clamp(0, _sessions.length - 1);
    if (allowPicker) {
      idxOld = initialIndex1.clamp(0, _sessions.length - 1);
      idxNew = initialIndex2.clamp(0, _sessions.length - 1);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final themeProvider = AppThemeProvider.of(context);
            final isDark = themeProvider.isDarkMode;
            final primaryColor = themeProvider.primaryColor;

            final s1 = _sessions[idxNew];
            final s2 = _sessions[idxOld];

            final score1 = (s1['score'] as num?)?.toInt() ?? 0;
            final score2 = (s2['score'] as num?)?.toInt() ?? 0;

            final posture1 = (s1['posture_score'] as num?)?.toInt() ?? score1;
            final posture2 = (s2['posture_score'] as num?)?.toInt() ?? score2;

            final head1 =
                (s1['head_stability_score'] as num?)?.toInt() ?? score1;
            final head2 =
                (s2['head_stability_score'] as num?)?.toInt() ?? score2;

            final gesture1 = (s1['gesture_score'] as num?)?.toInt() ?? score1;
            final gesture2 = (s2['gesture_score'] as num?)?.toInt() ?? score2;

            final String? v1 = s1['video_path'];
            final String? v2 = s2['video_path'];
            final bool canCompareVideos = !kIsWeb &&
                v1 != null &&
                v1.isNotEmpty &&
                v2 != null &&
                v2.isNotEmpty &&
                File(v1).existsSync() &&
                File(v2).existsSync();

            Widget metricRow(String name, int valNew, int valOld) {
              final diff = valNew - valOld;
              final diffText = diff > 0 ? '+$diff%' : '$diff%';
              final diffColor = diff > 0
                  ? themeProvider.scoreSuccessColor
                  : diff < 0
                      ? themeProvider.scoreDangerColor
                      : themeProvider.subTextColor;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(name,
                          style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: themeProvider.textColor)),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text('$valOld%',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: themeProvider.subTextColor, fontSize: 13)),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text('$valNew%',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: themeProvider.textColor)),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(diffText,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: diffColor,
                              fontSize: 13)),
                    ),
                  ],
                ),
              );
            }

            String sessionLabel(int i) {
              final s = _sessions[i];
              final date = s['date'] ?? '';
              final time = s['time'] ?? '';
              final sc = (s['score'] as num?)?.toInt() ?? 0;
              return '#${i + 1} · $date $time ($sc%)';
            }

            return Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: themeProvider.cardBackgroundColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(
                  top: BorderSide(color: themeProvider.cardBorderColor),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                          allowPicker
                              ? 'Compare Any 2 Sessions'
                              : 'Compare Last 2 Sessions',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: themeProvider.textColor)),
                      IconButton(
                        icon: Icon(Icons.close, color: themeProvider.textColor),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  if (allowPicker) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: idxOld,
                            isExpanded: true,
                            dropdownColor: themeProvider.cardBackgroundColor,
                            style: TextStyle(
                                color: themeProvider.textColor, fontSize: 12),
                            decoration: InputDecoration(
                              labelText: 'Session A',
                              labelStyle: TextStyle(
                                  color: themeProvider.subTextColor,
                                  fontSize: 11),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                    color: themeProvider.cardBorderColor),
                              ),
                            ),
                            items: List.generate(
                              _sessions.length,
                              (i) => DropdownMenuItem(
                                value: i,
                                child: Text(sessionLabel(i),
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => idxOld = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: idxNew,
                            isExpanded: true,
                            dropdownColor: themeProvider.cardBackgroundColor,
                            style: TextStyle(
                                color: themeProvider.textColor, fontSize: 12),
                            decoration: InputDecoration(
                              labelText: 'Session B',
                              labelStyle: TextStyle(
                                  color: themeProvider.subTextColor,
                                  fontSize: 11),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                    color: themeProvider.cardBorderColor),
                              ),
                            ),
                            items: List.generate(
                              _sessions.length,
                              (i) => DropdownMenuItem(
                                value: i,
                                child: Text(sessionLabel(i),
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => idxNew = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(flex: 3, child: SizedBox()),
                      Expanded(
                        flex: 2,
                        child: Text(
                            allowPicker
                                ? 'Session A\n(${s2['date'] ?? ''})'
                                : 'Session 2\n(${s2['date'] ?? ''})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 10,
                                color: themeProvider.subTextColor)),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                            allowPicker
                                ? 'Session B\n(${s1['date'] ?? ''})'
                                : 'Session 1 (Latest)\n(${s1['date'] ?? ''})',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: primaryColor)),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text('% Change',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontSize: 10,
                                color: themeProvider.subTextColor)),
                      ),
                    ],
                  ),
                  Divider(height: 24, color: themeProvider.cardBorderColor),
                  metricRow('Overall Score', score1, score2),
                  metricRow('Posture', posture1, posture2),
                  metricRow('Head Stability', head1, head2),
                  metricRow('Gestures', gesture1, gesture2),
                  if (canCompareVideos) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DualVideoCompareScreen(
                                videoPath1: v1,
                                videoPath2: v2,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.compare_rounded),
                        label: const Text('Watch Both Side-by-Side',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _exportCsv() {
    if (_sessions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No session history to export')),
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln(
        'Date,Time,Duration,Overall Score %,Posture Score %,Head Stability Score %,Gesture Score %');

    for (final s in _sessions) {
      final date = s['date'] ?? '';
      final time = s['time'] ?? '';
      final duration = s['duration'] ?? '';
      final score = s['score'] ?? 0;
      final posture = s['posture_score'] ?? score;
      final head = s['head_stability_score'] ?? score;
      final gesture = s['gesture_score'] ?? score;

      buffer.writeln(
          '"$date","$time","$duration",$score,$posture,$head,$gesture');
    }

    Share.share(
      buffer.toString(),
      subject: 'ConfidAI_Session_History.csv',
    );
  }

  Future<void> _exportPdf() async {
    if (_sessions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No session history to export')),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final userName = prefs.getString('user_name') ?? 'User';

    final totalSessions = _sessions.length;
    final bestScore = _sessions
        .map((s) => s['score'] as int)
        .reduce((a, b) => a > b ? a : b);
    final avgScore = (_sessions.map((s) => s['score'] as int).reduce((a, b) => a + b) /
            totalSessions)
        .round();

    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('ConfidAI - Progress Summary',
                  style: pw.TextStyle(
                      fontSize: 22, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('User: $userName',
                  style: const pw.TextStyle(fontSize: 14)),
              pw.SizedBox(height: 16),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Total Sessions: $totalSessions'),
                  pw.Text('Best Score: $bestScore%'),
                  pw.Text('Average Score: $avgScore%'),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Text('Session Log',
                  style: pw.TextStyle(
                      fontSize: 16, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.TableHelper.fromTextArray(
                headers: ['Date', 'Time', 'Score'],
                data: _sessions.map((s) {
                  return [
                    s['date']?.toString() ?? '',
                    s['time']?.toString() ?? '',
                    '${s['score']}%',
                  ];
                }).toList(),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await pdf.save();
    await Printing.sharePdf(
        bytes: bytes, filename: 'ConfidAI_Progress_Report.pdf');
  }

  Widget _buildStreakCalendar(BuildContext context) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;
    final now = DateTime.now();

    // Generate last 28 days (4 rows of 7 days)
    final days = List.generate(28, (i) => now.subtract(Duration(days: 27 - i)));

    // Extract completed session dates set
    final Set<String> sessionDates = _sessions.map((s) {
      return s['date'] as String? ?? '';
    }).toSet();

    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Streak Calendar (Last 28 Days)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                ),
              ),
              Icon(Icons.calendar_month_rounded, color: primaryColor, size: 20),
            ],
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemCount: days.length,
            itemBuilder: (context, index) {
              final day = days[index];
              const months = [
                'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
              ];
              final dateKey =
                  '${day.day} ${months[day.month - 1]} ${day.year}';
              final hasSession = sessionDates.contains(dateKey);

              return Container(
                decoration: BoxDecoration(
                  color: hasSession
                      ? primaryColor
                      : (isDark ? Colors.white10 : Colors.grey[100]),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: hasSession
                        ? primaryColor
                        : (isDark ? Colors.white24 : Colors.grey[300]!),
                  ),
                ),
                child: Center(
                  child: Text(
                    '${day.day}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          hasSession ? FontWeight.bold : FontWeight.normal,
                      color: hasSession
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.grey[600]),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;

    final avgScore = _sessions.isEmpty
        ? 0
        : (_sessions.map((s) => s['score'] as int).reduce((a, b) => a + b) /
                _sessions.length)
            .round();
    final bestScore = _sessions.isEmpty
        ? 0
        : _sessions
            .map((s) => s['score'] as int)
            .reduce((a, b) => a > b ? a : b);
    final totalSessions = _sessions.length;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Progress Report',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: _summaryCard(
                        'Total Sessions',
                        '$totalSessions',
                        Icons.video_library_rounded,
                        primaryColor,
                        isDark)),
                const SizedBox(width: 12),
                Expanded(
                    child: _summaryCard(
                        'Best Score',
                        '$bestScore%',
                        Icons.emoji_events_rounded,
                        const Color(0xFFF59E0B),
                        isDark)),
                const SizedBox(width: 12),
                Expanded(
                    child: _summaryCard(
                        'Average',
                        '$avgScore%',
                        Icons.trending_up_rounded,
                        const Color(0xFF10B981),
                        isDark)),
              ],
            ),
            const SizedBox(height: 24),

            // Skill Radar & Sub-Score Breakdown
            if (_sessions.isNotEmpty) ...[
              _buildSkillRadarCard(context, themeProvider),
              const SizedBox(height: 24),
            ],

            // Performance Level
            Container(
              padding: const EdgeInsets.all(20),
              decoration: themeProvider.softCardDecoration(radius: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Performance Level',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                  const SizedBox(height: 16),
                  _levelBar('Beginner', 0, 40, avgScore,
                      const Color(0xFFEF4444)),
                  const SizedBox(height: 8),
                  _levelBar('Developing', 40, 65, avgScore,
                      const Color(0xFFF59E0B)),
                  const SizedBox(height: 8),
                  _levelBar('Proficient', 65, 80, avgScore, primaryColor),
                  const SizedBox(height: 8),
                  _levelBar('Expert', 80, 100, avgScore,
                      const Color(0xFF10B981)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Streak Calendar View
            _buildStreakCalendar(context),

            // Compare Last 2 Sessions + Compare Any 2 Sessions
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _compareLast2Sessions,
                    icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                    label: const Text('Compare Last 2',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _compareAnyTwoSessions,
                    icon: Icon(Icons.tune_rounded,
                        size: 18, color: primaryColor),
                    label: Text('Compare Any 2',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: primaryColor)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: primaryColor),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // CSV & PDF Export Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exportCsv,
                    icon: Icon(Icons.file_download_outlined, color: primaryColor),
                    label: Text('Export CSV',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: primaryColor)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: primaryColor),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _exportPdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: const Text('Export PDF',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Text('Session History',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
            const SizedBox(height: 12),
            if (_sessions.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Center(
                  child: Column(
                    children: [
                      Icon(Icons.bar_chart_rounded,
                          size: 48, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('No sessions yet',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 14)),
                      Text(
                          'Record your first analysis to see progress',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12)),
                    ],
                  ),
                ),
              )
            else
              ...List.generate(_sessions.length, (i) {
                final s = _sessions[i];
                final score = s['score'] as int;
                Color scoreColor = score >= 75
                    ? const Color(0xFF10B981)
                    : score >= 50
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFEF4444);
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SessionDetailScreen(session: s),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 6)
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: scoreColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text('$score%',
                                style: TextStyle(
                                    color: scoreColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text('Session ${_sessions.length - i}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF1A1A2E))),
                              Text(s['date'] ?? '',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500])),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: Colors.grey[400],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildSkillRadarCard(
      BuildContext context, ThemeProvider themeProvider) {
    final count = _sessions.length;
    final avgPosture = count == 0
        ? 0.0
        : _sessions.fold<double>(
                0,
                (acc, s) =>
                    acc +
                    ((s['posture_score'] ?? s['score'] ?? 0) as num)
                        .toDouble()) /
            count;
    final avgHead = count == 0
        ? 0.0
        : _sessions.fold<double>(
                0,
                (acc, s) =>
                    acc +
                    ((s['head_stability_score'] ?? s['score'] ?? 0) as num)
                        .toDouble()) /
            count;
    final avgGesture = count == 0
        ? 0.0
        : _sessions.fold<double>(
                0,
                (acc, s) =>
                    acc +
                    ((s['gesture_score'] ?? s['score'] ?? 0) as num)
                        .toDouble()) /
            count;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: themeProvider.softCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Skill Radar Breakdown',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: themeProvider.textColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: CustomPaint(
                  painter: _SkillRadarPainter(
                    posture: (avgPosture / 100).clamp(0.0, 1.0),
                    head: (avgHead / 100).clamp(0.0, 1.0),
                    gesture: (avgGesture / 100).clamp(0.0, 1.0),
                    primaryColor: themeProvider.primaryColor,
                    accentColor: themeProvider.accentColor,
                    gridColor: themeProvider.cardBorderColor,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _skillMiniRow('Posture', avgPosture.round(),
                        themeProvider.primaryColor, themeProvider),
                    const SizedBox(height: 10),
                    _skillMiniRow('Head Stability', avgHead.round(),
                        themeProvider.accentColor, themeProvider),
                    const SizedBox(height: 10),
                    _skillMiniRow('Gestures', avgGesture.round(),
                        themeProvider.scoreSuccessColor, themeProvider),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _skillMiniRow(
      String label, int value, Color color, ThemeProvider themeProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: themeProvider.textColor)),
            Text('$value%',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (value / 100).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: color.withOpacity(0.14),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(
      String label, String value, IconData icon, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8)
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color)),
          Text(label,
              style: TextStyle(
                  fontSize: 10, color: Colors.grey[600]),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _levelBar(String label, int min, int max,
      int currentScore, Color color) {
    final isCurrentLevel =
        currentScore >= min && currentScore < max;
    return Row(
      children: [
        SizedBox(
            width: 80,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: isCurrentLevel
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: isCurrentLevel
                        ? color
                        : Colors.grey[600]))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (max - min) / 100,
              backgroundColor: color.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(
                  isCurrentLevel ? color : color.withOpacity(0.3)),
              minHeight: 8,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$min-$max%',
            style:
                TextStyle(fontSize: 10, color: Colors.grey[500])),
      ],
    );
  }
}

// ── SESSION DETAIL SCREEN ─────────────────────────────────────────
class SessionDetailScreen extends StatelessWidget {
  final Map<String, dynamic> session;

  const SessionDetailScreen({super.key, required this.session});

  Future<void> _deleteSession(BuildContext context) async {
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
      sessions.removeWhere((decoded) =>
          (session['id'] != null && decoded['id'] == session['id']) ||
          (decoded['date'] == session['date'] &&
              decoded['time'] == session['time']));
      await HistoryScreen.saveAllSessions(sessions);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Session deleted')),
        );
        Navigator.pop(context, true);
      }
    }
  }

  Future<void> _editSessionNote(BuildContext context) async {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final controller =
        TextEditingController(text: session['note']?.toString() ?? '');
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          (session['note']?.toString().trim().isNotEmpty ?? false)
              ? 'Edit Session Note'
              : 'Add Session Note',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          maxLines: 4,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Write a note about this practice session...',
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
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (updated == null) return;
    final sessions = await HistoryScreen.getAllSessions();
    final idx = sessions.indexWhere((decoded) =>
        (session['id'] != null && decoded['id'] == session['id']) ||
        (decoded['date'] == session['date'] &&
            decoded['time'] == session['time']));
    if (idx != -1) {
      if (updated.isEmpty) {
        sessions[idx].remove('note');
        session.remove('note');
      } else {
        sessions[idx]['note'] = updated;
        session['note'] = updated;
      }
      await HistoryScreen.saveAllSessions(sessions);
      if (context.mounted) {
        (context as Element).markNeedsBuild();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Session note saved!')),
        );
      }
    }
  }

  Widget _scoreBar(BuildContext context, String label, double value) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500)),
              Text('${(value * 100).toInt()}%',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                  value <= 0 ? Colors.red : primaryColor),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;

    final double overallScore = (session['score'] as num?)?.toDouble() ?? 0.0;
    final double postureScore =
        (session['posture_score'] as num?)?.toDouble() ?? overallScore;
    final double headScore =
        (session['head_stability_score'] as num?)?.toDouble() ?? overallScore;
    final double gestureScore =
        (session['gesture_score'] as num?)?.toDouble() ?? overallScore;
    final String date = session['date'] as String? ?? 'Session Detail';
    final String time = session['time'] as String? ?? '';
    final String duration = session['duration'] as String? ?? '';

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Session Breakdown',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _deleteSession(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryColor, primaryColor.withOpacity(0.8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: primaryColor.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${overallScore.toInt()}%',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          date,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$time · $duration',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (!kIsWeb &&
                session['video_path'] != null &&
                session['video_path'].toString().isNotEmpty &&
                File(session['video_path'].toString()).existsSync()) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SingleVideoPlayerScreen(
                          videoPath: session['video_path'].toString(),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: const Text('Play Recording',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ] else if (kIsWeb) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: Colors.grey),
                    SizedBox(width: 8),
                    Text('Playback available on mobile app',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Score Breakdown',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _scoreBar(context, 'Posture Alignment',
                      (postureScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Head Stability',
                      (headScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Hand Gestures',
                      (gestureScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Overall Presence',
                      (overallScore / 100).clamp(0.0, 1.0)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.edit_note_rounded,
                              color: primaryColor, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            'Session Note',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF1A1A2E),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () => _editSessionNote(context),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: Text(
                          (session['note'] != null &&
                                  session['note'].toString().trim().isNotEmpty)
                              ? 'Edit'
                              : 'Add Note',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (session['note'] != null &&
                            session['note'].toString().trim().isNotEmpty)
                        ? session['note'].toString()
                        : 'No note added yet. Tap Add Note to save a reflection.',
                    style: TextStyle(
                      fontSize: 13,
                      color: (session['note'] != null &&
                              session['note'].toString().trim().isNotEmpty)
                          ? (isDark ? Colors.white70 : Colors.black87)
                          : Colors.grey,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SINGLE & DUAL VIDEO PLAYERS ───────────────────────────────────
class SingleVideoPlayerScreen extends StatefulWidget {
  final String videoPath;
  const SingleVideoPlayerScreen({super.key, required this.videoPath});

  @override
  State<SingleVideoPlayerScreen> createState() => _SingleVideoPlayerScreenState();
}

class _SingleVideoPlayerScreenState extends State<SingleVideoPlayerScreen> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.videoPath))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
          _controller.play();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Session Playback'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: _isInitialized
            ? AspectRatio(
                aspectRatio: _controller.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    VideoPlayer(_controller),
                    VideoProgressIndicator(_controller, allowScrubbing: true),
                    Center(
                      child: IconButton(
                        iconSize: 56,
                        icon: Icon(
                          _controller.value.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                          color: Colors.white70,
                        ),
                        onPressed: () {
                          setState(() {
                            _controller.value.isPlaying
                                ? _controller.pause()
                                : _controller.play();
                          });
                        },
                      ),
                    ),
                  ],
                ),
              )
            : const CircularProgressIndicator(color: Colors.white),
      ),
    );
  }
}

class DualVideoCompareScreen extends StatefulWidget {
  final String videoPath1;
  final String videoPath2;
  const DualVideoCompareScreen(
      {super.key, required this.videoPath1, required this.videoPath2});

  @override
  State<DualVideoCompareScreen> createState() => _DualVideoCompareScreenState();
}

class _DualVideoCompareScreenState extends State<DualVideoCompareScreen> {
  late VideoPlayerController _controller1;
  late VideoPlayerController _controller2;
  bool _init1 = false;
  bool _init2 = false;

  @override
  void initState() {
    super.initState();
    _controller1 = VideoPlayerController.file(File(widget.videoPath1))
      ..initialize().then((_) {
        if (mounted) setState(() => _init1 = true);
      });

    _controller2 = VideoPlayerController.file(File(widget.videoPath2))
      ..initialize().then((_) {
        if (mounted) setState(() => _init2 = true);
      });
  }

  @override
  void dispose() {
    _controller1.dispose();
    _controller2.dispose();
    super.dispose();
  }

  void _togglePlayBoth() {
    setState(() {
      if (_controller1.value.isPlaying || _controller2.value.isPlaying) {
        _controller1.pause();
        _controller2.pause();
      } else {
        _controller1.play();
        _controller2.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isReady = _init1 && _init2;
    final themeProvider = AppThemeProvider.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Side-by-Side Comparison'),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
      ),
      body: isReady
          ? Column(
              children: [
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: themeProvider.primaryColor, width: 2),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: AspectRatio(
                            aspectRatio: _controller1.value.aspectRatio,
                            child: VideoPlayer(_controller1),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            color: Colors.black.withOpacity(0.7),
                            child: const Text('Session 1 (Latest)',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey, width: 2),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: AspectRatio(
                            aspectRatio: _controller2.value.aspectRatio,
                            child: VideoPlayer(_controller2),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            color: Colors.black.withOpacity(0.7),
                            child: const Text('Session 2 (Previous)',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: ElevatedButton.icon(
                    onPressed: _togglePlayBoth,
                    icon: Icon(
                      _controller1.value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(_controller1.value.isPlaying
                        ? 'Pause Both'
                        : 'Play Both Simultaneously'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeProvider.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
    );
  }
}

// ── HELP & SUPPORT SCREEN ────────────────────────────────────────
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;

    final faqs = [
      {
        'q': 'How does the AI analyze my body language?',
        'a':
            'ConfidAI uses Google MediaPipe\'s Pose Landmarker to detect 33 body landmarks from your video. It analyzes shoulder alignment for posture, nose movement for head stability, and wrist visibility for gesture detection.'
      },
      {
        'q': 'Why is my score always the same?',
        'a':
            'Make sure you are standing in front of the camera and fully visible. The AI needs to detect your shoulders, head, and hands. Good lighting also helps improve detection accuracy.'
      },
      {
        'q': 'What is a good Confidence Score?',
        'a':
            'Scores above 75% are considered Proficient. Scores above 85% are Expert level. Most beginners start between 50-65% and improve with regular practice.'
      },
      {
        'q': 'How often should I practice?',
        'a':
            'We recommend practicing at least once daily. Consistent practice of 10-second sessions over 2 weeks shows significant improvement in most users.'
      },
      {
        'q': 'Does the app work without internet?',
        'a':
            'The AI analysis requires an internet connection to send your video to our backend server. Login and session history viewing can work offline.'
      },
      {
        'q': 'How is my data protected?',
        'a':
            'Your videos are processed and immediately deleted from our servers. We only store your score and session metadata. All data is encrypted using Supabase\'s enterprise-grade security.'
      },
    ];

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Help & Support',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [primaryColor, primaryColor.withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.support_agent_rounded,
                      color: Colors.white, size: 40),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text('How can we help?',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                        SizedBox(height: 4),
                        Text(
                            'Find answers to common questions below',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Frequently Asked Questions',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
            const SizedBox(height: 12),
            ...faqs.map((faq) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 6)
                    ],
                  ),
                  child: ExpansionTile(
                    title: Text(faq['q']!,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A2E))),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            16, 0, 16, 16),
                        child: Text(faq['a']!,
                            style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? Colors.white70
                                    : Colors.grey[600],
                                height: 1.5)),
                      )
                    ],
                  ),
                )),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8)
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Contact Us',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                  const SizedBox(height: 12),
                  _contactRow(context, Icons.email_rounded,
                      'mohithapapudesi14@gmail.com'),
                  const SizedBox(height: 8),
                  _contactRow(context, Icons.language_rounded,
                      'confidai-b469a.web.app'),
                  const SizedBox(height: 8),
                  _contactRow(context, Icons.code_rounded,
                      'github.com/Mohitha1406/body-language-app'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contactRow(BuildContext context, IconData icon, String text) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    return Row(
      children: [
        Icon(icon, color: primaryColor, size: 18),
        const SizedBox(width: 10),
        Text(text,
            style: const TextStyle(
                fontSize: 13, color: Colors.grey)),
      ],
    );
  }
}

// ── HOME SCREEN ──────────────────────────────────────────────────
class PracticeActivitySection extends StatefulWidget {
  final List<Map<String, dynamic>> sessions;
  final VoidCallback? onStartChallenge;

  const PracticeActivitySection({
    super.key,
    required this.sessions,
    this.onStartChallenge,
  });

  @override
  State<PracticeActivitySection> createState() =>
      _PracticeActivitySectionState();
}

class _PracticeActivitySectionState extends State<PracticeActivitySection> {
  bool _show30Days = false;

  DateTime? _parseSessionDate(Map<String, dynamic> s) {
    if (s['timestamp'] != null) {
      return DateTime.fromMillisecondsSinceEpoch(
          (s['timestamp'] as num).toInt());
    }
    if (s['iso_date'] != null) {
      return DateTime.tryParse(s['iso_date'].toString());
    }
    if (s['date'] != null) {
      final parts = s['date'].toString().split(' ');
      if (parts.length >= 3) {
        final day = int.tryParse(parts[0]);
        final monthStr = parts[1].toLowerCase();
        final year = int.tryParse(parts[2]);
        const months = {
          'jan': 1,
          'feb': 2,
          'mar': 3,
          'apr': 4,
          'may': 5,
          'jun': 6,
          'jul': 7,
          'aug': 8,
          'sep': 9,
          'oct': 10,
          'nov': 11,
          'dec': 12,
        };
        final month = months[monthStr];
        if (day != null && month != null && year != null) {
          return DateTime(year, month, day);
        }
      }
    }
    return null;
  }

  String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = _dayKey(today);

    final activeDays = <String>{};
    final todaySessions = <Map<String, dynamic>>[];

    for (final s in widget.sessions) {
      final dt = _parseSessionDate(s);
      if (dt != null) {
        final k = _dayKey(dt);
        activeDays.add(k);
        if (k == todayKey) {
          todaySessions.add(s);
        }
      }
    }

    int streak = 0;
    for (int i = 0; i < 365; i++) {
      final d = today.subtract(Duration(days: i));
      if (activeDays.contains(_dayKey(d))) {
        streak++;
      } else if (i > 0) {
        break;
      }
    }

    final dayOfYear = today.difference(DateTime(today.year, 1, 1)).inDays;
    final challenges = [
      (
        title: 'Keep shoulders level >85% today',
        subtitle: '15s Posture Focus · Stand or sit upright',
        done: todaySessions.any((s) =>
            ((s['posture_score'] ?? s['score'] ?? 0) as num) >= 85),
      ),
      (
        title: 'Maintain head stability >85% today',
        subtitle: '15s Eye Contact · Keep gaze steady at the lens',
        done: todaySessions.any((s) =>
            ((s['head_stability_score'] ?? s['score'] ?? 0) as num) >= 85),
      ),
      (
        title: 'Score 80%+ overall in a 15s session',
        subtitle: '15s Confidence Sprint · Balanced posture & gestures',
        done: todaySessions.any((s) => ((s['score'] ?? 0) as num) >= 80),
      ),
      (
        title: 'Use natural open gestures (>80%) today',
        subtitle: '15s Expressive Delivery · Avoid stiff arms',
        done: todaySessions.any((s) =>
            ((s['gesture_score'] ?? s['score'] ?? 0) as num) >= 80),
      ),
      (
        title: 'Complete 2 quick 15s sessions today',
        subtitle: '15s Consistency · Compare your 2 takes',
        done: todaySessions.length >= 2,
      ),
    ];
    final todayChallenge = challenges[dayOfYear % challenges.length];

    final daysCount = _show30Days ? 30 : 7;
    final calendarDays = List.generate(
      daysCount,
      (i) => today.subtract(Duration(days: daysCount - 1 - i)),
    );
    const weekdayInitials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Daily 15-Second Micro-Challenge
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: themeProvider.softCardDecoration(radius: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (todayChallenge.done
                          ? themeProvider.scoreSuccessColor
                          : themeProvider.primaryColor)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  todayChallenge.done
                      ? Icons.verified_rounded
                      : Icons.bolt_rounded,
                  color: todayChallenge.done
                      ? themeProvider.scoreSuccessColor
                      : themeProvider.primaryColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'DAILY 15S MICRO-CHALLENGE',
                          style: TextStyle(
                            color: themeProvider.primaryColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (todayChallenge.done)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: themeProvider.scoreSuccessColor
                                  .withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Done',
                              style: TextStyle(
                                color: themeProvider.scoreSuccessColor,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      todayChallenge.title,
                      style: TextStyle(
                        color: themeProvider.textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      todayChallenge.subtitle,
                      style: TextStyle(
                        color: themeProvider.subTextColor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onStartChallenge != null) ...[
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: widget.onStartChallenge,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: todayChallenge.done
                        ? themeProvider.scoreSuccessColor
                        : themeProvider.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    todayChallenge.done ? 'Replay' : 'Go 15s',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Practice Streak Calendar (7-day / 30-day)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: themeProvider.softCardDecoration(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.local_fire_department_rounded,
                          color: themeProvider.scoreWarningColor, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'Practice Streak · $streak day${streak == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: themeProvider.textColor,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: themeProvider.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border:
                          Border.all(color: themeProvider.cardBorderColor),
                    ),
                    child: Row(
                      children: [
                        _rangeChip('7D', !_show30Days, themeProvider, () {
                          setState(() => _show30Days = false);
                        }),
                        _rangeChip('30D', _show30Days, themeProvider, () {
                          setState(() => _show30Days = true);
                        }),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_show30Days)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: calendarDays.map((d) {
                    final key = _dayKey(d);
                    final active = activeDays.contains(key);
                    final isToday = key == todayKey;
                    return Expanded(
                      child: Column(
                        children: [
                          Text(
                            weekdayInitials[d.weekday - 1],
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isToday
                                  ? themeProvider.primaryColor
                                  : themeProvider.subTextColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active
                                  ? themeProvider.scoreSuccessColor
                                  : themeProvider.scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isToday
                                    ? themeProvider.primaryColor
                                    : (active
                                        ? themeProvider.scoreSuccessColor
                                        : themeProvider.cardBorderColor),
                                width: isToday ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: active
                                    ? Colors.white
                                    : themeProvider.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                )
              else
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: calendarDays.map((d) {
                    final key = _dayKey(d);
                    final active = activeDays.contains(key);
                    final isToday = key == todayKey;
                    return Tooltip(
                      message: '${d.day}/${d.month}: ${active ? 'Practiced' : 'No session'}',
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? themeProvider.scoreSuccessColor
                              : themeProvider.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isToday
                                ? themeProvider.primaryColor
                                : (active
                                    ? themeProvider.scoreSuccessColor
                                    : themeProvider.cardBorderColor),
                            width: isToday ? 1.5 : 1,
                          ),
                        ),
                        child: Text(
                          '${d.day}',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            color: active
                                ? Colors.white
                                : themeProvider.subTextColor,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Achievements · Star Milestones (synced with AchievementsScreen)
        Builder(builder: (context) {
          final bestScore = widget.sessions.isEmpty
              ? 0
              : widget.sessions
                  .map((s) => (s['score'] as num?)?.toInt() ?? 0)
                  .reduce((a, b) => a > b ? a : b);
          final bestPosture = widget.sessions.isEmpty
              ? 0
              : widget.sessions
                  .map((s) =>
                      ((s['posture_score'] ?? s['score'] ?? 0) as num).toInt())
                  .reduce((a, b) => a > b ? a : b);

          final stars = [
            (
              label: '3-Day Streak',
              desc: 'Practice 3 days',
              earned: streak >= 3 || widget.sessions.length >= 3,
            ),
            (
              label: 'Score 80%+',
              desc: 'Hit 80% score',
              earned: bestScore >= 80,
            ),
            (
              label: 'Posture 85%+',
              desc: '85% alignment',
              earned: bestPosture >= 85,
            ),
            (
              label: '10 Sessions',
              desc: '10 analyses',
              earned: widget.sessions.length >= 10,
            ),
          ];
          final earnedCount = stars.where((s) => s.earned).length;

          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: themeProvider.softCardDecoration(radius: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.star_rounded,
                            color: themeProvider.scoreWarningColor, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          'Star Milestones',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: themeProvider.textColor,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '$earnedCount / 4 Stars',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: themeProvider.primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: stars.map((st) {
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 8),
                        decoration: BoxDecoration(
                          color: st.earned
                              ? themeProvider.scoreWarningColor
                                  .withOpacity(0.12)
                              : themeProvider.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: st.earned
                                ? themeProvider.scoreWarningColor
                                    .withOpacity(0.5)
                                : themeProvider.cardBorderColor,
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              st.earned
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: st.earned
                                  ? themeProvider.scoreWarningColor
                                  : themeProvider.subTextColor,
                              size: 22,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              st.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: st.earned
                                    ? themeProvider.textColor
                                    : themeProvider.subTextColor,
                              ),
                            ),
                            Text(
                              st.desc,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                color: themeProvider.subTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _rangeChip(
      String label, bool selected, ThemeProvider themeProvider, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? themeProvider.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : themeProvider.subTextColor,
          ),
        ),
      ),
    );
  }
}

class _SkillRadarPainter extends CustomPainter {
  final double posture;
  final double head;
  final double gesture;
  final Color primaryColor;
  final Color accentColor;
  final Color gridColor;

  const _SkillRadarPainter({
    required this.posture,
    required this.head,
    required this.gesture,
    required this.primaryColor,
    required this.accentColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 6);
    final radius = math.min(size.width, size.height) * 0.40;
    const angles = [-math.pi / 2, math.pi / 6, 5 * math.pi / 6];

    final gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final factor in [0.33, 0.66, 1.0]) {
      final path = Path();
      for (int i = 0; i < 3; i++) {
        final r = radius * factor;
        final pt = Offset(
          center.dx + r * math.cos(angles[i]),
          center.dy + r * math.sin(angles[i]),
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    for (final a in angles) {
      canvas.drawLine(
        center,
        Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a)),
        gridPaint,
      );
    }

    final vals = [posture, head, gesture];
    final dataPath = Path();
    for (int i = 0; i < 3; i++) {
      final r = radius * vals[i].clamp(0.1, 1.0);
      final pt = Offset(
        center.dx + r * math.cos(angles[i]),
        center.dy + r * math.sin(angles[i]),
      );
      if (i == 0) {
        dataPath.moveTo(pt.dx, pt.dy);
      } else {
        dataPath.lineTo(pt.dx, pt.dy);
      }
    }
    dataPath.close();

    canvas.drawPath(
      dataPath,
      Paint()
        ..color = primaryColor.withOpacity(0.24)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      dataPath,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SkillRadarPainter oldDelegate) =>
      oldDelegate.posture != posture ||
      oldDelegate.head != head ||
      oldDelegate.gesture != gesture;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _userName = 'User';
  String _userInitials = 'U';
  String? _avatarPath;
  int _latestScore = -1;
  int _previousScore = -1;
  int _bestScore = -1;
  int _totalSessions = 0;
  bool _showReminderBanner = false;
  bool _bannerDismissed = false;
  List<Map<String, dynamic>> _parsedSessions = [];

  @override
  void initState() {
    super.initState();
    _syncAndLoad();
  }

  Future<void> _syncAndLoad() async {
    await HistoryScreen.restoreSessionsForCurrentUser();
    await _loadData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? 'User';
    final avatar = prefs.getString('user_avatar_path');
    final List<String> raw =
        prefs.getStringList('sessions') ?? [];

    int latestScore = -1;
    int previousScore = -1;
    int bestScore = -1;
    bool showReminder = false;
    final now = DateTime.now();

    if (raw.isNotEmpty) {
      final sessions = raw
          .map((s) => jsonDecode(s) as Map<String, dynamic>)
          .toList();
      latestScore = sessions.first['score'] as int;
      if (sessions.length > 1) {
        previousScore = sessions[1]['score'] as int;
      }
      bestScore = sessions
          .map((s) => s['score'] as int)
          .reduce((a, b) => a > b ? a : b);

      final firstSession = sessions.first;
      DateTime? latestDate;
      if (firstSession['timestamp'] != null) {
        latestDate = DateTime.fromMillisecondsSinceEpoch(
            firstSession['timestamp'] as int);
      } else if (firstSession['iso_date'] != null) {
        latestDate = DateTime.tryParse(firstSession['iso_date'].toString());
      } else if (firstSession['date'] != null) {
        final parts = firstSession['date'].toString().split(' ');
        if (parts.length >= 3) {
          final day = int.tryParse(parts[0]);
          final monthStr = parts[1].toLowerCase();
          final year = int.tryParse(parts[2]);
          const months = [
            'jan', 'feb', 'mar', 'apr', 'may', 'jun',
            'jul', 'aug', 'sep', 'oct', 'nov', 'dec'
          ];
          final mIdx = months.indexWhere((m) => monthStr.startsWith(m));
          if (day != null && year != null && mIdx != -1) {
            latestDate = DateTime(year, mIdx + 1, day);
          }
        }
      }

      if (latestDate != null && now.difference(latestDate).inDays >= 3) {
        showReminder = true;
      }
    } else {
      final user = Supabase.instance.client.auth.currentUser;
      DateTime? createdDate;
      if (user?.createdAt != null) {
        createdDate = DateTime.tryParse(user!.createdAt);
      }
      if (createdDate == null) {
        final savedCreated = prefs.getString('account_created_at');
        if (savedCreated != null) {
          createdDate = DateTime.tryParse(savedCreated);
        } else {
          prefs.setString('account_created_at', now.toIso8601String());
          createdDate = now;
        }
      }
      if (createdDate != null && now.difference(createdDate).inDays >= 2) {
        showReminder = true;
      }
    }

    if (mounted) {
      setState(() {
        _userName = name;
        _avatarPath = avatar;
        _userInitials = name
            .trim()
            .split(' ')
            .map((e) => e.isNotEmpty ? e[0].toUpperCase() : '')
            .take(2)
            .join();
        _latestScore = latestScore;
        _previousScore = previousScore;
        _bestScore = bestScore;
        _totalSessions = raw.length;
        _showReminderBanner = showReminder;
        _parsedSessions = raw
            .map((s) => jsonDecode(s) as Map<String, dynamic>)
            .toList();
      });
    }
  }

  String _getScoreMessage() {
    if (_latestScore == -1) return 'No sessions yet — start your first analysis!';
    if (_latestScore >= 80) return 'Excellent! Keep it up! 🔥';
    if (_latestScore >= 65) return 'Good job! Keep practicing!';
    return 'Keep going — you\'re improving!';
  }

  Color _getScoreColor() {
    if (_latestScore == -1) return Colors.white;
    if (_latestScore >= 75) return const Color(0xFF10B981);
    if (_latestScore >= 50) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  Widget _statChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13)),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _tipCard(BuildContext context, String emoji, String title, String desc) {
    final isDark = AppThemeProvider.of(context).isDarkMode;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                Text(desc,
                    style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white70 : Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hello, $_userName 👋',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A2E))),
                    const SizedBox(height: 4),
                    Text('Ready to improve your body language?',
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey[600])),
                  ],
                ),
                const SizedBox(height: 24),
                if (_showReminderBanner && !_bannerDismissed) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: AppThemeProvider.of(context).cardBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: primaryColor.withOpacity(0.45)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.fitness_center_rounded,
                              color: primaryColor, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "It's been a while — practice today?",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppThemeProvider.of(context).textColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ElevatedButton(
                                onPressed: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const CameraScreen()),
                                  );
                                  _loadData();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Start Practice',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              setState(() => _bannerDismissed = true),
                          color: AppThemeProvider.of(context).subTextColor,
                        ),
                      ],
                    ),
                  ),
                ],
                PracticeActivitySection(
                  sessions: _parsedSessions,
                  onStartChallenge: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CameraScreen()),
                    );
                    _loadData();
                  },
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, primaryColor.withOpacity(0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: primaryColor.withOpacity(0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Your Latest Score',
                          style: TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            _latestScore == -1 ? '-- %' : '$_latestScore%',
                            style: TextStyle(
                                color: _latestScore == -1
                                    ? Colors.white
                                    : _getScoreColor(),
                                fontSize: 48,
                                fontWeight: FontWeight.bold),
                          ),
                          if (_latestScore != -1) ...[
                            const SizedBox(width: 12),
                            if (_previousScore == -1 ||
                                _latestScore == _previousScore)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.remove,
                                    color: Colors.white70, size: 20),
                              )
                            else if (_latestScore > _previousScore)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF10B981).withOpacity(0.25),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_upward_rounded,
                                    color: Color(0xFF10B981), size: 24),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFFEF4444).withOpacity(0.25),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.arrow_downward_rounded,
                                    color: Color(0xFFEF4444), size: 24),
                              ),
                          ],
                        ],
                      ),
                      Text(_getScoreMessage(),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _statChip('Sessions', '$_totalSessions'),
                          const SizedBox(width: 12),
                          _statChip('Best Score',
                              _bestScore == -1 ? '--' : '$_bestScore%'),
                          const SizedBox(width: 12),
                          _statChip('Streak', '$_totalSessions days'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildCoachingPlanCard(context),
                GestureDetector(
                  onTap: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CameraScreen()));
                    _loadData();
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.videocam_rounded,
                              color: primaryColor, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Start New Analysis',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF1A1A2E))),
                              const SizedBox(height: 4),
                              const Text('Record video and get confidence score',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            color: Colors.grey, size: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Quick Tips',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                const SizedBox(height: 12),
                _tipCard(context, '🧍', 'Straight Posture',
                    'Keep your spine straight and shoulders relaxed'),
                _tipCard(context, '🤲', 'Controlled Gestures',
                    'Use purposeful hand movements to emphasize points'),
                _tipCard(context, '👁️', 'Eye Contact',
                    'Maintain steady eye contact with your audience'),
                _tipCard(context, '🎙️', 'Steady Head',
                    'Avoid excessive nodding or head movements'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoachingPlanCard(BuildContext context) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;

    if (_parsedSessions.length < 3) {
      return Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_awesome_rounded, color: primaryColor, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your Coaching Plan 🎯',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Complete a few more sessions to unlock your personalized coaching plan (${_parsedSessions.length}/3 completed)',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Calculate metric averages
    double totalPosture = 0;
    double totalHead = 0;
    double totalGesture = 0;

    for (final s in _parsedSessions) {
      final score = (s['score'] as num?)?.toDouble() ?? 0.0;
      totalPosture += (s['posture_score'] as num?)?.toDouble() ?? score;
      totalHead += (s['head_stability_score'] as num?)?.toDouble() ?? score;
      totalGesture += (s['gesture_score'] as num?)?.toDouble() ?? score;
    }

    final n = _parsedSessions.length;
    final avgPosture = totalPosture / n;
    final avgHead = totalHead / n;
    final avgGesture = totalGesture / n;

    String lowestCategoryKey = 'posture';
    double lowestScore = avgPosture;
    String focusName = 'Posture & Body Alignment';

    if (avgHead < lowestScore) {
      lowestScore = avgHead;
      lowestCategoryKey = 'head';
      focusName = 'Head Stability & Eye Focus';
    }
    if (avgGesture < lowestScore) {
      lowestScore = avgGesture;
      lowestCategoryKey = 'gesture';
      focusName = 'Hand Gestures & Movement';
    }

    final allCategories = TipsLibraryScreen.getCategories(primaryColor);
    final targetCat = allCategories.firstWhere(
      (c) => c['categoryKey'] == lowestCategoryKey,
      orElse: () => allCategories.first,
    );
    final tips = (targetCat['tips'] as List<dynamic>).take(3).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: primaryColor, size: 22),
              const SizedBox(width: 10),
              Text(
                'Your Personalized AI Coaching Plan',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Weekly Focus Area: $focusName (Avg: ${lowestScore.toInt()}%)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          ...tips.map((t) {
            final Map<String, String> tip = Map<String, String>.from(t as Map);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF10B981), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip['headline']!,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                        Text(
                          tip['detail']!,
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ── PROFILE SCREEN ───────────────────────────────────────────────
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _userName = 'User';
  String _username = '';
  String _userEmail = '';
  String? _userPhone;
  String _occupationType = 'Studying';
  String _occupationDetail = '';
  String _bio = '';
  String _practiceGoal = 'Interviews';
  int _targetScore = 80;
  String _userInitials = 'U';
  String? _avatarPath;
  int _totalSessions = 0;
  int _bestScore = -1;
  int _avgScore = -1;
  List<Map<String, dynamic>> _parsedSessions = [];

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    await HistoryScreen.restoreSessionsForCurrentUser();
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? 'User';
    final username = prefs.getString('user_username') ?? '';
    final email = prefs.getString('user_email') ?? '';
    final phone = prefs.getString('user_phone');
    final occupationType =
        prefs.getString('user_occupation_type') ?? 'Studying';
    final occupationDetail = prefs.getString('user_occupation_detail') ?? '';
    final bio = prefs.getString('user_bio') ?? '';
    final goal = prefs.getString('user_goal') ?? 'Interviews';
    final targetScore = prefs.getInt('user_target_score') ?? 80;
    final avatar = prefs.getString('user_avatar_path');
    final List<String> raw = prefs.getStringList('sessions') ?? [];

    int bestScore = -1;
    int avgScore = -1;
    List<Map<String, dynamic>> parsedSessions = [];
    if (raw.isNotEmpty) {
      parsedSessions =
          raw.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
      bestScore = parsedSessions
          .map((s) => (s['score'] as num?)?.toInt() ?? 0)
          .reduce((a, b) => a > b ? a : b);
      final sum = parsedSessions.fold<int>(
          0, (acc, s) => acc + ((s['score'] as num?)?.toInt() ?? 0));
      avgScore = (sum / parsedSessions.length).round();
    }

    if (mounted) {
      setState(() {
        _userName = name;
        _username = username;
        _userEmail = email;
        _userPhone = phone;
        _occupationType = occupationType;
        _occupationDetail = occupationDetail;
        _bio = bio;
        _practiceGoal = goal;
        _targetScore = targetScore;
        _avatarPath = avatar;
        _userInitials = name
            .trim()
            .split(' ')
            .map((e) => e.isNotEmpty ? e[0].toUpperCase() : '')
            .take(2)
            .join();
        _totalSessions = raw.length;
        _bestScore = bestScore;
        _avgScore = avgScore;
        _parsedSessions = parsedSessions;
      });
    }
  }

  Widget _profileStat(BuildContext context, String value, String label) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;

    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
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
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: primaryColor)),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          ],
        ),
      ),
    );
  }

  Widget _quickLinkTile(BuildContext context, IconData icon, String title,
      String subtitle, VoidCallback onTap) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: primaryColor.withOpacity(0.12),
          child: Icon(icon, color: primaryColor, size: 20),
        ),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
        subtitle: Text(subtitle,
            style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        trailing: Icon(Icons.chevron_right_rounded, color: Colors.grey[400]),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A2E);
    final goalProgress = _bestScore > 0
        ? (_bestScore / _targetScore).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: () async {
              final updated = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
              if (updated == true) {
                _loadUser();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 12),
              CircleAvatar(
                radius: 48,
                backgroundColor: primaryColor,
                backgroundImage: getAvatarImageProvider(_avatarPath),
                child: getAvatarImageProvider(_avatarPath) == null
                    ? Text(_userInitials,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.bold))
                    : null,
              ),
              const SizedBox(height: 14),
              Text(_userName,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: textColor)),
              if (_username.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text('@$_username',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: primaryColor)),
              ],
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _occupationDetail.isNotEmpty
                      ? '$_occupationType · $_occupationDetail'
                      : _occupationType,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: primaryColor),
                ),
              ),
              const SizedBox(height: 8),
              Text(_userEmail,
                  style: TextStyle(fontSize: 13, color: Colors.grey[600])),
              if (_userPhone != null && _userPhone!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(_userPhone!,
                    style: TextStyle(fontSize: 13, color: Colors.grey[600])),
              ],
              const SizedBox(height: 20),

              // Stats Row: Sessions, Best Score, Avg Score, Streak
              Row(
                children: [
                  _profileStat(context, '$_totalSessions', 'Sessions'),
                  _profileStat(context,
                      _bestScore == -1 ? '--' : '$_bestScore%', 'Best Score'),
                  _profileStat(context,
                      _avgScore == -1 ? '--' : '$_avgScore%', 'Avg Score'),
                  _profileStat(context, '$_totalSessions', 'Streak'),
                ],
              ),
              const SizedBox(height: 18),

              PracticeActivitySection(
                sessions: _parsedSessions,
                onStartChallenge: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CameraScreen()),
                  );
                  _loadUser();
                },
              ),
              const SizedBox(height: 18),

              // Bio Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Bio',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: textColor)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _bio.isNotEmpty
                          ? _bio
                          : 'Add your bio, username, and study/job role from Edit Profile.',
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: _bio.isNotEmpty
                              ? (isDark ? Colors.white70 : Colors.black87)
                              : Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Practice Goal & Target Score Progress Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Goal: $_practiceGoal',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: textColor)),
                        Text('Target: $_targetScore%',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: primaryColor)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: goalProgress,
                        minHeight: 8,
                        backgroundColor: primaryColor.withOpacity(0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}