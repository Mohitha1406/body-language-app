import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'theme_provider.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSessionData();
  }

  Future<void> _loadSessionData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('sessions') ?? [];
    if (mounted) {
      setState(() {
        _sessions = raw
            .map((s) => jsonDecode(s) as Map<String, dynamic>)
            .toList();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;

    final totalSessions = _sessions.length;
    final bestScore = _sessions.isEmpty
        ? 0
        : _sessions
            .map((s) => (s['score'] as num).toInt())
            .reduce((a, b) => a > b ? a : b);
    final bestPosture = _sessions.isEmpty
        ? 0
        : _sessions
            .map((s) => ((s['posture_score'] ?? s['score'] ?? 0) as num).toInt())
            .reduce((a, b) => a > b ? a : b);

    final badges = [
      {
        'title': 'Star 1 · 3-Day Streak',
        'desc': 'Practice across 3 sessions/days',
        'icon': Icons.star_rounded,
        'unlocked': totalSessions >= 3,
        'color': themeProvider.scoreWarningColor,
      },
      {
        'title': 'Star 2 · Score 80%+',
        'desc': 'Reach 80%+ confidence score',
        'icon': Icons.star_rounded,
        'unlocked': bestScore >= 80,
        'color': themeProvider.scoreWarningColor,
      },
      {
        'title': 'Star 3 · Posture 85%+',
        'desc': 'Achieve 85%+ posture alignment',
        'icon': Icons.star_rounded,
        'unlocked': bestPosture >= 85,
        'color': themeProvider.scoreWarningColor,
      },
      {
        'title': 'Star 4 · 10 Sessions',
        'desc': 'Complete 10 total analyses',
        'icon': Icons.star_rounded,
        'unlocked': totalSessions >= 10,
        'color': themeProvider.scoreWarningColor,
      },
      {
        'title': 'First Session',
        'desc': 'Complete your 1st analysis session',
        'icon': Icons.stars_rounded,
        'unlocked': totalSessions >= 1,
        'color': primaryColor,
      },
      {
        'title': 'Master 90+',
        'desc': 'Reach an expert score of 90%',
        'icon': Icons.workspace_premium_rounded,
        'unlocked': bestScore >= 90,
        'color': themeProvider.scoreSuccessColor,
      },
    ];

    final unlockedCount = badges.where((b) => b['unlocked'] as bool).length;

    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Achievements',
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
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          primaryColor,
                          AppThemeProvider.of(context).accentColor,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.military_tech_rounded,
                              color: Colors.white, size: 32),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$unlockedCount of ${badges.length} Unlocked',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18),
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: badges.isEmpty
                                      ? 0
                                      : unlockedCount / badges.length,
                                  backgroundColor:
                                      Colors.white.withOpacity(0.3),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                          Colors.greenAccent),
                                  minHeight: 6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Your Badges',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.95,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: badges.length,
                    itemBuilder: (context, index) {
                      final badge = badges[index];
                      final isUnlocked = badge['unlocked'] as bool;
                      final color = badge['color'] as Color;

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: themeProvider.cardBackgroundColor,
                          borderRadius: BorderRadius.circular(16),
                          border: isUnlocked
                              ? Border.all(
                                  color: color.withOpacity(0.45), width: 1.5)
                              : Border.all(color: themeProvider.cardBorderColor),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: isUnlocked
                                        ? color.withOpacity(0.12)
                                        : Colors.grey[200],
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    badge['icon'] as IconData,
                                    color: isUnlocked
                                        ? color
                                        : Colors.grey[400],
                                    size: 28,
                                  ),
                                ),
                                if (!isUnlocked)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.grey,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.lock_rounded,
                                        size: 10,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              badge['title'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isUnlocked
                                    ? const Color(0xFF1A1A2E)
                                    : Colors.grey[500],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              badge['desc'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: isUnlocked
                                    ? Colors.grey[600]
                                    : Colors.grey[400],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
