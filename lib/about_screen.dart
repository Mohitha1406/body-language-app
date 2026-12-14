import 'package:flutter/material.dart';
import 'theme_provider.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;

    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('About App'),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // App Logo
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/icon/confidai_logo.png',
                width: 100,
                height: 100,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Text('PresenceAI',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: themeProvider.textColor)),
            const SizedBox(height: 4),
            Text('Version 1.0.0',
                style: TextStyle(fontSize: 13, color: themeProvider.subTextColor)),
            const SizedBox(height: 4),
            Text('Analyze. Improve. Confidence.',
                style: TextStyle(
                    fontSize: 13,
                    color: primaryColor,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 32),

            // Developer Info
            _infoCard(
              context: context,
              icon: Icons.person_rounded,
              title: 'Developer',
              content: 'PAPUDESI MOHITHA\nB.Tech AI & Data Science\nSIMATS School Of Engineering, Chennai',
            ),
            const SizedBox(height: 12),

            // About Project
            _infoCard(
              context: context,
              icon: Icons.info_outline_rounded,
              title: 'About Project',
              content:
                  'AI-Based Body Language Analysis System is a final year project that uses Computer Vision and Artificial Intelligence to analyze body language during presentations and generate a Confidence Score with personalized improvement suggestions.',
            ),
            const SizedBox(height: 12),

            // Tech Stack
            _infoCard(
              context: context,
              icon: Icons.code_rounded,
              title: 'Technology Stack',
              content: '• Flutter (Android App)\n• MediaPipe (AI Pose Estimation)\n• OpenCV (Video Processing)\n• Python FastAPI (Backend)\n• Firebase & Supabase',
            ),
            const SizedBox(height: 12),

            // Features
            _infoCard(
              context: context,
              icon: Icons.star_rounded,
              title: 'Key Features',
              content: '• Real camera recording\n• AI body language analysis\n• Confidence Score (0–100%)\n• Personalized feedback\n• Session history tracking\n• Progress monitoring',
            ),
            const SizedBox(height: 12),

            // Planned Future Enhancements
            _infoCard(
              context: context,
              icon: Icons.auto_awesome_rounded,
              title: 'Planned Future Enhancements',
              content: '• Voice tone and vocal confidence analysis (planned)\n• Real-time posture correction alerts\n• Multi-speaker group presentation analysis\n• Real-time skeleton overlay synced to session playback (planned)',
            ),
            const SizedBox(height: 12),

            // Contact
            _infoCard(
              context: context,
              icon: Icons.email_outlined,
              title: 'Contact',
              content: 'SIMATS School Of Engineering\nChennai, Tamil Nadu, India\nB.Tech AI & Data Science',
            ),
            const SizedBox(height: 24),

            // Tech pills
            Text('Built With',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: themeProvider.textColor)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _techPill('Flutter', const Color(0xFF54C5F8)),
                _techPill('MediaPipe', const Color(0xFFFF6F00)),
                _techPill('OpenCV', const Color(0xFF5C8DFF)),
                _techPill('Python', const Color(0xFF3776AB)),
                _techPill('FastAPI', const Color(0xFF009688)),
                _techPill('Firebase', const Color(0xFFFFCA28)),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              '© 2026 PAPUDESI MOHITHA\nAll rights reserved',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _infoCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String content,
  }) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: themeProvider.softCardDecoration(radius: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: primaryColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: themeProvider.textColor)),
                const SizedBox(height: 6),
                Text(content,
                    style: TextStyle(
                        fontSize: 12,
                        color: themeProvider.subTextColor,
                        height: 1.6)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _techPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color)),
    );
  }
}