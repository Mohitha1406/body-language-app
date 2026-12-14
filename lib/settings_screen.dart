import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'theme_provider.dart';
import 'login_screen.dart';

ImageProvider? getAvatarImageProvider(String? path) {
  if (path == null || path.isEmpty) return null;
  try {
    if (kIsWeb) {
      if (path.startsWith('blob:') || path.startsWith('http')) {
        return NetworkImage(path);
      }
      return null;
    } else {
      final file = File(path);
      if (file.existsSync()) {
        return FileImage(file);
      }
    }
  } catch (_) {}
  return null;
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _oldPasswordController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscureOldPassword = true;
  bool _obscurePassword = true;
  bool _isUpdatingPassword = false;
  String _coachingFocus = 'Balanced';

  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);
  static const String _liveWebAppUrl = 'https://presenceai-app.web.app';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final hour = prefs.getInt('reminder_hour') ?? 9;
    final minute = prefs.getInt('reminder_minute') ?? 0;
    final focus = prefs.getString('coaching_focus') ?? 'Balanced';

    if (mounted) {
      setState(() {
        _reminderTime = TimeOfDay(hour: hour, minute: minute);
        _coachingFocus = focus;
      });
    }
  }

  Future<void> _launchLiveWebApp() async {
    final uri = Uri.parse(_liveWebAppUrl);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (e) {
      await Clipboard.setData(const ClipboardData(text: _liveWebAppUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied link: $_liveWebAppUrl to clipboard!'),
          ),
        );
      }
    }
  }

  Future<void> _updatePassword() async {
    final oldPassword = _oldPasswordController.text.trim();
    final newPassword = _passwordController.text.trim();
    if (oldPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your current password first')),
      );
      return;
    }
    if (newPassword.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('New password must be at least 6 characters')),
      );
      return;
    }
    if (newPassword == oldPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('New password must be different from current password')),
      );
      return;
    }

    setState(() => _isUpdatingPassword = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final email = Supabase.instance.client.auth.currentUser?.email ??
          prefs.getString('user_email') ??
          '';
      if (email.isEmpty) {
        throw const AuthException('Could not find signed-in account email');
      }

      // Verify current (old) password before updating
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: oldPassword,
      );

      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      if (mounted) {
        _oldPasswordController.clear();
        _passwordController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated successfully!')),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        final msg = e.message.toLowerCase().contains('invalid login')
            ? 'Current password is incorrect'
            : 'Error: ${e.message}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update password: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingPassword = false);
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('reminder_hour', picked.hour);
      await prefs.setInt('reminder_minute', picked.minute);
      if (mounted) {
        setState(() {
          _reminderTime = picked;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Daily reminder time set to ${picked.format(context)}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportMyData() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name') ?? 'User';
    final email = prefs.getString('user_email') ??
        Supabase.instance.client.auth.currentUser?.email ??
        'N/A';
    final phone = prefs.getString('user_phone') ?? 'N/A';

    final List<String> rawSessions = prefs.getStringList('sessions') ?? [];

    final buffer = StringBuffer();
    buffer.writeln('=== PRESENCEAI USER PROFILE ===');
    buffer.writeln('Name,Email,Phone');
    buffer.writeln('"$name","$email","$phone"');
    buffer.writeln();
    buffer.writeln('=== SESSION HISTORY ===');
    buffer.writeln(
        'Date,Time,Duration,Overall Score %,Posture Score %,Head Stability Score %,Gesture Score %,Notes');

    for (final sStr in rawSessions) {
      try {
        final Map<String, dynamic> s = jsonDecode(sStr);
        final date = s['date'] ?? '';
        final time = s['time'] ?? '';
        final duration = s['duration'] ?? '';
        final score = s['score'] ?? 0;
        final posture = s['posture_score'] ?? score;
        final head = s['head_stability_score'] ?? score;
        final gesture = s['gesture_score'] ?? score;
        final note = (s['note'] ?? '').toString().replaceAll('"', '""');

        buffer.writeln(
            '"$date","$time","$duration",$score,$posture,$head,$gesture,"$note"');
      } catch (_) {}
    }

    Share.share(
      buffer.toString(),
      subject: 'PresenceAI_User_Data_Export.csv',
    );
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Account Data',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
        content: const Text(
            'Are you sure you want to delete your profile data and sign out? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Data'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          try {
            await Supabase.instance.client
                .from('profiles')
                .delete()
                .eq('id', user.id);
          } catch (_) {}
        }
        await Supabase.instance.client.auth.signOut();
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Your data has been removed and you are now logged out.'),
            ),
          );
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting account: $e')),
          );
        }
      }
    }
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

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;
    final cardColor = themeProvider.cardBackgroundColor;
    final textColor = themeProvider.textColor;

    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.bold)),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Dark Mode Toggle
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.dark_mode_rounded,
                          color: primaryColor, size: 22),
                      const SizedBox(width: 12),
                      Text('Dark Mode',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: textColor)),
                    ],
                  ),
                  Switch(
                    value: themeProvider.isDarkMode,
                    activeColor: primaryColor,
                    onChanged: (val) => themeProvider.setDarkMode(val),
                  ),
                ],
              ),
            ),

            // 2. Theme Palette & Coaching Selector
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: themeProvider.softCardDecoration(radius: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Appearance & Coaching',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textColor)),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: themeProvider.accentName,
                    dropdownColor: cardColor,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Theme Palette',
                      labelStyle: TextStyle(color: themeProvider.subTextColor),
                      prefixIcon:
                          Icon(Icons.palette_outlined, color: primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: themeProvider.cardBorderColor),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'indigo',
                        child: Row(
                          children: [
                            CircleAvatar(
                                radius: 7,
                                backgroundColor: Color(0xFF4F46E5)),
                            SizedBox(width: 10),
                            Text('Midnight Indigo & Cyan'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'charcoal',
                        child: Row(
                          children: [
                            CircleAvatar(
                                radius: 7,
                                backgroundColor: Color(0xFFD97706)),
                            SizedBox(width: 10),
                            Text('Executive Charcoal & Gold'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'teal',
                        child: Row(
                          children: [
                            CircleAvatar(
                                radius: 7,
                                backgroundColor: Color(0xFF0F766E)),
                            SizedBox(width: 10),
                            Text('Deep Teal'),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        themeProvider.setAccentColor(val);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: _coachingFocus,
                    dropdownColor: cardColor,
                    style: TextStyle(color: textColor, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Coaching Style',
                      labelStyle: TextStyle(color: themeProvider.subTextColor),
                      prefixIcon:
                          Icon(Icons.psychology_outlined, color: primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: themeProvider.cardBorderColor),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'Balanced',
                          child: Text('Balanced (All Metrics)')),
                      DropdownMenuItem(
                          value: 'Posture First',
                          child: Text('Posture First (Alignment Focus)')),
                      DropdownMenuItem(
                          value: 'Executive Presence',
                          child: Text('Executive Presence (Strict Feedback)')),
                    ],
                    onChanged: (val) async {
                      if (val != null) {
                        setState(() => _coachingFocus = val);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('coaching_focus', val);
                      }
                    },
                  ),
                ],
              ),
            ),

            // 3. Live Web Application Link (Mobile only)
            if (!kIsWeb)
              Container(
                padding: const EdgeInsets.all(18),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: themeProvider.softCardDecoration(radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.language_rounded,
                            color: primaryColor, size: 22),
                        const SizedBox(width: 12),
                        Text(
                          'Live Web Application',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Access your PresenceAI Body Language analysis web app online:',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2A2A3C)
                            : const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: primaryColor.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded,
                              color: primaryColor, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SelectableText(
                              _liveWebAppUrl,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            tooltip: 'Copy Link',
                            color: primaryColor,
                            onPressed: () async {
                              await Clipboard.setData(
                                const ClipboardData(text: _liveWebAppUrl),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Live web app link copied to clipboard!'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _launchLiveWebApp,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text(
                          'Open Live Web App',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 4. Change Password (selectable expandable option)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: themeProvider.softCardDecoration(radius: 16),
              child: Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  childrenPadding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                  leading: Icon(Icons.lock_reset_rounded,
                      color: primaryColor, size: 22),
                  title: Text('Change Password',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: textColor)),
                  subtitle: Text('Select to enter current & new password',
                      style: TextStyle(
                          fontSize: 12, color: themeProvider.subTextColor)),
                  iconColor: primaryColor,
                  collapsedIconColor: themeProvider.subTextColor,
                  children: [
                    TextField(
                      controller: _oldPasswordController,
                      obscureText: _obscureOldPassword,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        labelText: 'Current (Old) Password',
                        hintText: 'Enter current password',
                        prefixIcon: const Icon(Icons.lock_clock_outlined),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureOldPassword
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () {
                            setState(() {
                              _obscureOldPassword = !_obscureOldPassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      style: TextStyle(color: textColor),
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        hintText: 'Enter new password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed:
                            _isUpdatingPassword ? null : _updatePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isUpdatingPassword
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('Update Password',
                                style:
                                    TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Notification Preferences
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: cardColor,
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
                    children: [
                      Icon(Icons.notifications_active_rounded,
                          color: primaryColor, size: 22),
                      const SizedBox(width: 12),
                      Text('Notification Preferences',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textColor)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Daily Reminder Time',
                              style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                  color: textColor)),
                          const SizedBox(height: 2),
                          Text(
                            _reminderTime.format(context),
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                      OutlinedButton.icon(
                        onPressed: _pickReminderTime,
                        icon: const Icon(Icons.access_time_rounded, size: 16),
                        label: const Text('Change Time'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,
                          side: BorderSide(color: primaryColor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 6. Export My Data Section
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: cardColor,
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
                    children: [
                      Icon(Icons.download_rounded,
                          color: primaryColor, size: 22),
                      const SizedBox(width: 12),
                      Text('Export My Data',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textColor)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                      'Export your profile information and full session history as a CSV file.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _exportMyData,
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Export & Share Data',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 7. Delete Account / Data
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: cardColor,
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
                    children: [
                      const Icon(Icons.delete_forever_rounded,
                          color: Colors.red, size: 22),
                      const SizedBox(width: 12),
                      const Text('Delete Account & Data',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.red)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('Remove your profile data and clear your local session history.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _deleteAccount,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Delete Account Data',
                          style: TextStyle(fontWeight: FontWeight.bold)),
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
