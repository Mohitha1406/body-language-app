import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme_provider.dart';
import 'history_screen.dart';

class ResultsScreen extends StatefulWidget {
  final double confidenceScore;
  final double postureScore;
  final double headStabilityScore;
  final double gestureScore;
  final List<String> feedback;
  final String? videoPath;
  final String scenario;

  const ResultsScreen({
    super.key,
    required this.confidenceScore,
    this.postureScore = 0.0,
    this.headStabilityScore = 0.0,
    this.gestureScore = 0.0,
    required this.feedback,
    this.videoPath,
    this.scenario = 'Practice',
  });

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  int _userRating = 0;
  String _username = 'user';
  String _userName = 'PresenceAI User';
  int? _baselineOverall;
  final _noteController = TextEditingController();
  final GlobalKey _scorecardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadRating();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadRating() async {
    final prefs = await SharedPreferences.getInstance();
    final uname = (prefs.getString('user_username') ?? '').trim();
    final fullName = (prefs.getString('user_name') ?? 'PresenceAI User').trim();
    final baseline = prefs.getInt('baseline_overall');
    final List<String> raw = prefs.getStringList('sessions') ?? [];
    int rating = 0;
    String note = '';
    if (raw.isNotEmpty) {
      final Map<String, dynamic> firstSession =
          jsonDecode(raw.first) as Map<String, dynamic>;
      rating = firstSession['rating'] as int? ?? 0;
      note = firstSession['note'] as String? ?? '';
    }
    if (mounted) {
      setState(() {
        _userRating = rating;
        _noteController.text = note;
        _baselineOverall = baseline;
        _userName = fullName.isNotEmpty ? fullName : 'PresenceAI User';
        _username = uname.isNotEmpty
            ? uname
            : fullName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
      });
    }
  }

  Future<void> _saveBaseline() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('baseline_overall', widget.confidenceScore.toInt());
    await prefs.setInt('baseline_posture', widget.postureScore.toInt());
    await prefs.setInt('baseline_head', widget.headStabilityScore.toInt());
    await prefs.setInt('baseline_gesture', widget.gestureScore.toInt());
    if (mounted) {
      setState(() => _baselineOverall = widget.confidenceScore.toInt());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Personal baseline calibrated from this session!')),
      );
    }
  }

  ({String strength, String habit, String drill}) _buildCoachPlan() {
    final p = widget.postureScore;
    final h = widget.headStabilityScore;
    final g = widget.gestureScore;

    String strength;
    if (p >= h && p >= g) {
      strength =
          'Strong upright posture (${p.toInt()}%) gives you a confident presence.';
    } else if (h >= p && h >= g) {
      strength =
          'Steady head & eye alignment (${h.toInt()}%) projects calm focus.';
    } else {
      strength =
          'Expressive hand gestures (${g.toInt()}%) keep your delivery engaging.';
    }

    String habit;
    String drill;
    if (p <= h && p <= g) {
      habit = 'Shoulder level dipped slightly (${p.toInt()}% posture).';
      drill = widget.scenario == 'Interview'
          ? 'Next 15s Drill: Sit tall with both shoulders relaxed and level before answering.'
          : 'Next 15s Drill: Plant both feet shoulder-width apart and open your chest.';
    } else if (h <= p && h <= g) {
      habit = 'Frequent head movement lowered stability (${h.toInt()}%).';
      drill =
          'Next 15s Drill: Fix your gaze on the camera lens for full sentences before glancing away.';
    } else {
      habit = 'Minimal hand visibility (${g.toInt()}% gestures).';
      drill = widget.scenario == 'Interview'
          ? 'Next 15s Drill: Use controlled, chest-level hand gestures to emphasize key points.'
          : 'Next 15s Drill: Frame both hands above waist height during your opening hook.';
    }

    return (strength: strength, habit: habit, drill: drill);
  }

  String _formattedToday() {
    final now = DateTime.now();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${now.day.toString().padLeft(2, '0')} ${months[now.month - 1]} ${now.year}';
  }

  Future<void> _shareScorecardPng() async {
    try {
      final boundary = _scorecardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final Uint8List pngBytes = byteData.buffer.asUint8List();

      await Share.shareXFiles(
        [
          XFile.fromData(
            pngBytes,
            mimeType: 'image/png',
            name: 'presenceai_scorecard.png',
          ),
        ],
        text:
            'My PresenceAI Confidence Scorecard: ${widget.confidenceScore.toInt()}% (${_getScoreLabel()})',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export PNG: $e')),
        );
      }
    }
  }

  Future<void> _shareScorecardPdf() async {
    try {
      final pdf = pw.Document();
      final dateStr = _formattedToday();
      final handle = '@${_username.isNotEmpty ? _username : 'presenceai'}';
      final overall = widget.confidenceScore.toInt();
      final posture = widget.postureScore.toInt();
      final head = widget.headStabilityScore.toInt();
      final gesture = widget.gestureScore.toInt();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context ctx) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(28),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.all(20),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#0F172A'),
                      borderRadius: pw.BorderRadius.circular(14),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'PresenceAI Scorecard',
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 22,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              '$_userName  •  $handle',
                              style: pw.TextStyle(
                                color: PdfColor.fromHex('#06B6D4'),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        pw.Text(
                          dateStr,
                          style: const pw.TextStyle(
                            color: PdfColors.grey300,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 24),
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.all(22),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColor.fromHex('#E2E8F0'),
                        width: 1,
                      ),
                      borderRadius: pw.BorderRadius.circular(12),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          '$overall%',
                          style: pw.TextStyle(
                            fontSize: 44,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#4F46E5'),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          '${_getScoreLabel()} Confidence Level',
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('#0F172A'),
                          ),
                        ),
                        pw.SizedBox(height: 20),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                          children: [
                            _pdfMetricBox('Posture', '$posture%'),
                            _pdfMetricBox('Head Stability', '$head%'),
                            _pdfMetricBox('Gestures', '$gesture%'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (widget.feedback.isNotEmpty) ...[
                    pw.SizedBox(height: 22),
                    pw.Text(
                      'Key Coaching Insights',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#0F172A'),
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    ...widget.feedback.take(4).map(
                          (f) => pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 6),
                            child: pw.Bullet(
                              text: f,
                              style: const pw.TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                  ],
                ],
              ),
            );
          },
        ),
      );

      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'presenceai_scorecard.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not export PDF: $e')),
        );
      }
    }
  }

  pw.Widget _pdfMetricBox(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8FAFC'),
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#0F172A'),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ],
      ),
    );
  }

  void _showShareScorecardSheet() {
    final themeProvider = AppThemeProvider.of(context);
    final handle = '@${_username.isNotEmpty ? _username : 'presenceai'}';
    final dateStr = _formattedToday();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: themeProvider.cardBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Shareable Confidence Scorecard',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: themeProvider.textColor,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: themeProvider.textColor),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 10),
            RepaintBoundary(
              key: _scorecardKey,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      themeProvider.headerColor,
                      themeProvider.primaryColor,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: themeProvider.accentColor.withOpacity(0.5),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.asset(
                                'assets/icon/confidai_logo.png',
                                width: 30,
                                height: 30,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'PresenceAI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          dateStr,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      handle,
                      style: TextStyle(
                        color: themeProvider.accentColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${widget.confidenceScore.toInt()}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _getScoreLabel(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _cardMetric(
                              'Posture', '${widget.postureScore.toInt()}%'),
                          _cardMetric('Head',
                              '${widget.headStabilityScore.toInt()}%'),
                          _cardMetric(
                              'Gestures', '${widget.gestureScore.toInt()}%'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _shareScorecardPng,
                    icon: const Icon(Icons.image_rounded, size: 18),
                    label: const Text('Share PNG',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeProvider.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _shareScorecardPdf,
                    icon: Icon(Icons.picture_as_pdf_rounded,
                        size: 18, color: themeProvider.primaryColor),
                    label: Text('Export PDF',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: themeProvider.primaryColor)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(color: themeProvider.primaryColor),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                final String label = _getScoreLabel();
                final String shareText =
                    'I scored ${widget.confidenceScore.toInt()}% on PresenceAI ($handle) - $label Level! Posture ${widget.postureScore.toInt()}% · Head ${widget.headStabilityScore.toInt()}% · Gestures ${widget.gestureScore.toInt()}%';
                Share.share(shareText);
              },
              icon: Icon(Icons.text_snippet_outlined,
                  size: 16, color: themeProvider.subTextColor),
              label: Text('Share Text Summary',
                  style: TextStyle(
                      color: themeProvider.subTextColor, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coachRow(
      String title, String body, Color accent, ThemeProvider themeProvider) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: themeProvider.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: themeProvider.cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: TextStyle(
              color: themeProvider.textColor,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardMetric(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Future<void> _updateNote(String note) async {
    final sessions = await HistoryScreen.getAllSessions();
    if (sessions.isNotEmpty) {
      sessions[0]['note'] = note;
      await HistoryScreen.saveAllSessions(sessions);
    }
  }

  Future<void> _updateRating(int stars) async {
    setState(() {
      _userRating = stars;
    });

    final sessions = await HistoryScreen.getAllSessions();
    if (sessions.isNotEmpty) {
      sessions[0]['rating'] = stars;
      await HistoryScreen.saveAllSessions(sessions);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved $stars-star session rating!')),
        );
      }
    }
  }

  Color _getScoreColor() {
    if (widget.confidenceScore <= 0) return const Color(0xFFEF4444);
    if (widget.confidenceScore >= 75) return const Color(0xFF10B981);
    if (widget.confidenceScore >= 50) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  String _getScoreLabel() {
    if (widget.confidenceScore <= 0) return 'No Person';
    if (widget.confidenceScore >= 75) return 'Great!';
    if (widget.confidenceScore >= 50) return 'Average';
    return 'Needs Work';
  }

  Widget _scoreBar(BuildContext context, String label, double value) {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 13, color: Colors.grey)),
              Text('${(value * 100).toInt()}%',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold)),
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

  Widget _feedbackItem(String tip, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.lightbulb_outline,
                size: 12, color: Color(0xFFF59E0B)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tip,
                style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : const Color(0xFF1A1A2E),
                    height: 1.5)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isNoPerson = widget.confidenceScore <= 0;
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    final isDark = AppThemeProvider.of(context).isDarkMode;

    final themeProvider = AppThemeProvider.of(context);
    return Scaffold(
      backgroundColor: themeProvider.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Analysis Results'),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (isNoPerson) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFEF4444), size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No Person Detected in Camera!\nPlease make sure you stand in front of the camera and try again.',
                        style: TextStyle(
                          color: Color(0xFF991B1B),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: themeProvider.softCardDecoration(radius: 20),
              child: Column(
                children: [
                  const Text('Confidence Score',
                      style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 20),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 160,
                        height: 160,
                        child: CircularProgressIndicator(
                          value: (widget.confidenceScore / 100).clamp(0.0, 1.0),
                          strokeWidth: 14,
                          backgroundColor: Colors.grey[200],
                          valueColor: AlwaysStoppedAnimation<Color>(
                              _getScoreColor()),
                        ),
                      ),
                      Column(
                        children: [
                          Text('${widget.confidenceScore.toInt()}%',
                              style: TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.bold,
                                  color: _getScoreColor())),
                          Text(_getScoreLabel(),
                              style: TextStyle(
                                  fontSize: 16,
                                  color: _getScoreColor(),
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ],
                  ),
                  if (widget.videoPath != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.videocam,
                              color: Color(0xFF10B981), size: 16),
                          SizedBox(width: 6),
                          Text('Video recorded successfully',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF10B981),
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Score Breakdown',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                  const SizedBox(height: 16),
                  _scoreBar(context, 'Posture Alignment',
                      (widget.postureScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Head Stability',
                      (widget.headStabilityScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Hand Gestures',
                      (widget.gestureScore / 100).clamp(0.0, 1.0)),
                  _scoreBar(context, 'Overall Presence',
                      (widget.confidenceScore / 100).clamp(0.0, 1.0)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Rate Your Session Card
            Container(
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
              child: Column(
                children: [
                  Text('How helpful was this analysis?',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E))),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starIndex = index + 1;
                      final isFilled = starIndex <= _userRating;
                      return IconButton(
                        icon: Icon(
                          isFilled
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: isFilled
                              ? const Color(0xFFF59E0B)
                              : Colors.grey[400],
                          size: 32,
                        ),
                        onPressed: () => _updateRating(starIndex),
                      );
                    }),
                  ),
                  if (_userRating > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Session rating: $_userRating / 5 stars',
                      style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: _noteController,
                    style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Add a note about this session...',
                      hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : Colors.grey[400],
                          fontSize: 13),
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.grey[100],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    onChanged: (text) => _updateNote(text),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // AI Body Language Coach Summary & Baseline Card
            Builder(builder: (context) {
              final plan = _buildCoachPlan();
              final diff = _baselineOverall != null
                  ? widget.confidenceScore.toInt() - _baselineOverall!
                  : null;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: themeProvider.softCardDecoration(radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded,
                                color: themeProvider.primaryColor, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'AI Coach Plan (${widget.scenario})',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: themeProvider.textColor,
                              ),
                            ),
                          ],
                        ),
                        if (diff != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (diff >= 0
                                      ? themeProvider.scoreSuccessColor
                                      : themeProvider.scoreDangerColor)
                                  .withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${diff >= 0 ? '+$diff' : '$diff'}% vs Baseline',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: diff >= 0
                                    ? themeProvider.scoreSuccessColor
                                    : themeProvider.scoreDangerColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _coachRow('Top Strength', plan.strength,
                        themeProvider.scoreSuccessColor, themeProvider),
                    const SizedBox(height: 8),
                    _coachRow('#1 Habit to Fix', plan.habit,
                        themeProvider.scoreWarningColor, themeProvider),
                    const SizedBox(height: 8),
                    _coachRow('Next 15s Drill', plan.drill,
                        themeProvider.primaryColor, themeProvider),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _saveBaseline,
                        icon: Icon(Icons.flag_outlined,
                            size: 16, color: themeProvider.primaryColor),
                        label: Text(
                          _baselineOverall == null
                              ? 'Set as My Baseline'
                              : 'Update Baseline (${widget.confidenceScore.toInt()}%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: themeProvider.primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: themeProvider.softCardDecoration(radius: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Improvement Suggestions',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: themeProvider.textColor)),
                  const SizedBox(height: 16),
                  ...widget.feedback.map((tip) => _feedbackItem(tip, isDark)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _showShareScorecardSheet,
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share Scorecard (PNG / PDF)',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: BorderSide(color: primaryColor),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Back to Home',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: BorderSide(color: primaryColor.withOpacity(0.5)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Try Again',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}