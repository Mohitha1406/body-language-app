import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'results_screen.dart';
import 'history_screen.dart';
import 'theme_provider.dart';

// TODO: set this to your deployed backend URL, e.g. https://your-backend.onrender.com — a LAN IP will never work for a deployed web app.
const String kBackendBaseUrl = 'https://body-language-app.onrender.com';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  int _selectedCameraIndex = 0;
  bool _isRecording = false;
  bool _isInitialized = false;
  bool _isLoading = true;
  bool _isAnalyzing = false;
  int _countdown = 0;
  int _recordingSeconds = 0;
  int _selectedDuration = 15;
  String? _errorMessage;

  bool _isInterviewMode = false;
  String _selectedScenario = 'Interview';
  List<String> _customCasualPrompts = [];
  List<String> _customInterviewPrompts = [];

  final List<String> _casualPrompts = const [
    "Pretend you're introducing yourself to a new team",
    "Explain your favorite hobby in 30 seconds",
    "Practice answering: tell me about yourself",
    "Describe a challenge you overcame recently",
    "Give a 30-second elevator pitch for a business idea",
    "Explain a complex concept to a beginner",
    "Practice presenting a project status update",
    "Deliver an inspiring opening line for a speech",
    "Practice handling a tough question",
  ];

  final List<String> _interviewPrompts = const [
    "Tell me about yourself",
    "What is your greatest strength?",
    "Why should we hire you?",
    "Describe a challenge you overcame",
    "Where do you see yourself in 5 years?",
    "What is your biggest professional weakness?",
    "Why do you want to work for our company?",
    "Describe a conflict you resolved with a colleague",
    "How do you prioritize tasks under tight deadlines?",
  ];
  late String _currentPrompt;

  @override
  void initState() {
    super.initState();
    _currentPrompt = _casualPrompts[Random().nextInt(_casualPrompts.length)];
    _loadCustomPrompts();
    _warmUpBackend();
    _initCamera();
  }

  List<String> get _activePrompts => _isInterviewMode
      ? [..._interviewPrompts, ..._customInterviewPrompts]
      : [..._casualPrompts, ..._customCasualPrompts];

  Future<void> _loadCustomPrompts() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _customCasualPrompts =
          prefs.getStringList('custom_casual_prompts') ?? [];
      _customInterviewPrompts =
          prefs.getStringList('custom_interview_prompts') ?? [];
    });
  }

  Future<void> _saveCustomPrompts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('custom_casual_prompts', _customCasualPrompts);
    await prefs.setStringList(
        'custom_interview_prompts', _customInterviewPrompts);
  }

  void _warmUpBackend() {
    http
        .get(Uri.parse('$kBackendBaseUrl/'))
        .timeout(const Duration(seconds: 60))
        .then((_) {})
        .catchError((_) {});
  }

  void _shufflePrompt() {
    final activeList = _activePrompts;
    final random = Random();
    String nextPrompt;
    do {
      nextPrompt = activeList[random.nextInt(activeList.length)];
    } while (nextPrompt == _currentPrompt && activeList.length > 1);

    setState(() {
      _currentPrompt = nextPrompt;
    });
  }

  void _toggleMode(bool isInterview) {
    if (_isInterviewMode == isInterview) return;
    setState(() {
      _isInterviewMode = isInterview;
      final activeList = _activePrompts;
      _currentPrompt = activeList[Random().nextInt(activeList.length)];
    });
  }

  Future<void> _showCustomPromptsDialog() async {
    final themeProvider = AppThemeProvider.of(context);
    final controller = TextEditingController();
    int? editingIndex;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final targetList = _isInterviewMode
              ? _customInterviewPrompts
              : _customCasualPrompts;
          final modeLabel =
              _isInterviewMode ? 'Interview Mode' : 'Guided Practice';

          Future<void> addOrUpdatePrompt() async {
            final text = controller.text.trim();
            if (text.isEmpty) return;
            setState(() {
              if (editingIndex != null) {
                targetList[editingIndex!] = text;
                editingIndex = null;
              } else {
                targetList.add(text);
              }
              _currentPrompt = text;
            });
            controller.clear();
            setDialogState(() {});
            await _saveCustomPrompts();
          }

          return AlertDialog(
            backgroundColor: themeProvider.cardBackgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: themeProvider.cardBorderColor),
            ),
            title: Text(
              'Custom $modeLabel Prompts',
              style: TextStyle(
                color: themeProvider.textColor,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          style: TextStyle(
                              color: themeProvider.textColor, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Add a custom question or prompt...',
                            hintStyle: TextStyle(
                                color: themeProvider.subTextColor,
                                fontSize: 12),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: themeProvider.cardBorderColor),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: themeProvider.cardBorderColor),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: themeProvider.primaryColor,
                                  width: 1.5),
                            ),
                          ),
                          onSubmitted: (_) => addOrUpdatePrompt(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: addOrUpdatePrompt,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: themeProvider.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(editingIndex != null ? 'Save' : 'Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (targetList.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No custom prompts yet. Add your own questions above to include them in shuffle.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: themeProvider.subTextColor, fontSize: 12),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: targetList.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, index) {
                          final item = targetList[index];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: themeProvider.scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: themeProvider.cardBorderColor),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() => _currentPrompt = item);
                                      Navigator.pop(ctx);
                                    },
                                    child: Text(
                                      item,
                                      style: TextStyle(
                                        color: themeProvider.textColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.edit_outlined,
                                      size: 16,
                                      color: themeProvider.primaryColor),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: 'Edit',
                                  onPressed: () {
                                    controller.text = item;
                                    setDialogState(() => editingIndex = index);
                                  },
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: Icon(Icons.delete_outline,
                                      size: 16,
                                      color: themeProvider.scoreDangerColor),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  tooltip: 'Delete',
                                  onPressed: () async {
                                    setState(() {
                                      targetList.removeAt(index);
                                      if (editingIndex == index) {
                                        editingIndex = null;
                                        controller.clear();
                                      }
                                      if (_currentPrompt == item) {
                                        final active = _activePrompts;
                                        _currentPrompt = active.first;
                                      }
                                    });
                                    setDialogState(() {});
                                    await _saveCustomPrompts();
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Done',
                    style: TextStyle(color: themeProvider.primaryColor)),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() {
          _errorMessage = 'No camera found on this device';
          _isLoading = false;
        });
        return;
      }
      final frontIndex = _cameras!.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      _selectedCameraIndex = frontIndex != -1 ? frontIndex : 0;

      _controller = CameraController(
        _cameras![_selectedCameraIndex],
        ResolutionPreset.low,
        enableAudio: true,
      );
      await _controller!.initialize();
      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Camera error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras == null ||
        _cameras!.length < 2 ||
        _isRecording ||
        _countdown > 0 ||
        _isAnalyzing) {
      return;
    }

    setState(() {
      _isLoading = true;
      _isInitialized = false;
      _errorMessage = null;
    });

    try {
      await _controller?.dispose();
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras!.length;
      _controller = CameraController(
        _cameras![_selectedCameraIndex],
        ResolutionPreset.low,
        enableAudio: true,
      );
      await _controller!.initialize();
      if (mounted) {
        setState(() {
          _isInitialized = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Camera switch error: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _analyzeWithAI(XFile videoFile) async {
    final uri = Uri.parse('$kBackendBaseUrl/analyze');
    List<int>? cachedBytes;

    String filename = 'video.mp4';
    final lowerName = videoFile.name.toLowerCase();
    final lowerMime = (videoFile.mimeType ?? '').toLowerCase();
    if (lowerMime.contains('webm') || lowerName.endsWith('.webm')) {
      filename = 'video.webm';
    } else if (lowerName.endsWith('.mov') || lowerMime.contains('quicktime')) {
      filename = 'video.mov';
    } else if (lowerName.contains('.')) {
      filename = videoFile.name;
    }

    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        final request = http.MultipartRequest('POST', uri);
        if (!kIsWeb && videoFile.path.isNotEmpty) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'video',
              videoFile.path,
              filename: filename,
            ),
          );
        } else {
          cachedBytes ??= await videoFile.readAsBytes();
          request.files.add(
            http.MultipartFile.fromBytes(
              'video',
              cachedBytes,
              filename: filename,
            ),
          );
        }

        final response =
            await request.send().timeout(const Duration(seconds: 40));
        final body = await response.stream
            .bytesToString()
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          return jsonDecode(body);
        } else if ((response.statusCode == 502 ||
                response.statusCode == 503 ||
                response.statusCode == 504) &&
            attempt == 0) {
          await Future.delayed(const Duration(seconds: 2));
          continue;
        } else {
          throw Exception('Server returned status code ${response.statusCode}: $body');
        }
      } catch (e) {
        if (attempt == 0 &&
            (e is http.ClientException || e is TimeoutException)) {
          await Future.delayed(const Duration(seconds: 2));
          continue;
        }
        rethrow;
      }
    }
    throw Exception('Analysis failed after retry');
  }

  List<String> _getFeedback(double score) {
    if (score >= 80) {
      return [
        'Excellent posture maintained throughout',
        'Good control of hand gestures',
        'Head position was stable and confident',
        'Strong overall body language presence',
      ];
    } else if (score >= 65) {
      return [
        'Maintain straight posture during speaking',
        'Reduce unnecessary hand movement',
        'Keep head stable and avoid frequent nodding',
        'Stand with feet shoulder-width apart',
      ];
    } else {
      return [
        'Work on keeping your spine straight',
        'Avoid excessive hand and arm movements',
        'Keep your head still and face forward',
        'Practice standing in a stable position',
        'Record more sessions to track improvement',
      ];
    }
  }

  Future<void> _startRecording() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    for (int i = 3; i >= 1; i--) {
      setState(() {
        _countdown = i;
      });
      await Future.delayed(const Duration(seconds: 1));
    }
    setState(() {
      _countdown = 0;
    });

    try {
      await _controller!.startVideoRecording();
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });

      for (int i = 1; i <= _selectedDuration; i++) {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) {
          setState(() {
            _recordingSeconds = i;
          });
        }
      }

      final XFile videoFile = await _controller!.stopVideoRecording();
      setState(() {
        _isRecording = false;
        _isAnalyzing = true;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Analyzing with AI... please wait a few seconds'),
            duration: Duration(seconds: 30),
          ),
        );
      }

      Map<String, dynamic> result;
      try {
        result = await _analyzeWithAI(videoFile);
      } catch (e) {
        setState(() {
          _isAnalyzing = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Analysis failed: $e'),
              duration: const Duration(seconds: 8),
            ),
          );
        }
        return;
      }

      final double realScore =
          (result['confidence_score'] as num?)?.toDouble() ?? 0.0;
      final double postureScore =
          (result['posture_score'] as num?)?.toDouble() ?? 0.0;
      final double headScore =
          (result['head_stability_score'] as num?)?.toDouble() ?? 0.0;
      final double gestureScore =
          (result['gesture_score'] as num?)?.toDouble() ?? 0.0;

      final List<String> aiTips = result['tips'] != null
          ? List<String>.from(result['tips'])
          : _getFeedback(realScore);

      await HistoryScreen.addSession(
        realScore,
        postureScore: postureScore,
        headStabilityScore: headScore,
        gestureScore: gestureScore,
        duration: '$_selectedDuration sec',
        videoPath: videoFile.path,
      );
      setState(() {
        _isAnalyzing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultsScreen(
              confidenceScore: realScore,
              postureScore: postureScore,
              headStabilityScore: headScore,
              gestureScore: gestureScore,
              feedback: aiTips,
              videoPath: videoFile.path,
              scenario: _selectedScenario,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isRecording = false;
        _isAnalyzing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _showCustomDurationDialog() async {
    final primaryColor = AppThemeProvider.of(context).primaryColor;
    double tempVal = _selectedDuration.toDouble().clamp(5.0, 60.0);
    final TextEditingController controller =
        TextEditingController(text: '${tempVal.toInt()}');

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Text('Custom Duration'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Select recording duration (5 to 60 seconds):',
                      style: TextStyle(fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 16),
                  Text(
                    '${tempVal.toInt()} sec',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: primaryColor),
                  ),
                  Slider(
                    value: tempVal,
                    min: 5.0,
                    max: 60.0,
                    divisions: 55,
                    activeColor: primaryColor,
                    label: '${tempVal.toInt()}s',
                    onChanged: (val) {
                      setDialogState(() {
                        tempVal = val;
                        controller.text = '${val.toInt()}';
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Exact Seconds (5 - 60)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val);
                      if (parsed != null && parsed >= 5 && parsed <= 60) {
                        setDialogState(() {
                          tempVal = parsed.toDouble();
                        });
                      }
                    },
                  ),
                ],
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
                    final parsed =
                        int.tryParse(controller.text) ?? tempVal.toInt();
                    final finalVal = parsed.clamp(5, 60);
                    setState(() {
                      _selectedDuration = finalVal;
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('Set Duration'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = AppThemeProvider.of(context);
    final primaryColor = themeProvider.primaryColor;
    final isDark = themeProvider.isDarkMode;
    final surfaceColor = themeProvider.scaffoldBackgroundColor;
    final bottomChromeColor = themeProvider.cardBackgroundColor;
    final textColor = themeProvider.textColor;
    final subTextColor = themeProvider.subTextColor;

    return Scaffold(
      backgroundColor: surfaceColor,
      appBar: AppBar(
        title: const Text('Record Analysis',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: themeProvider.headerColor,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_cameras != null && _cameras!.length > 1)
            IconButton(
              icon: const Icon(Icons.cameraswitch_rounded),
              tooltip: 'Switch camera',
              onPressed: (_isRecording || _countdown > 0 || _isAnalyzing)
                  ? null
                  : _switchCamera,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_isLoading)
                  Center(
                      child: CircularProgressIndicator(color: primaryColor))
                else if (_errorMessage != null)
                  Center(
                      child: Text(_errorMessage!,
                          style: TextStyle(color: textColor)))
                else if (_isInitialized && _controller != null)
                  ClipRect(
                    child: SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 100,
                          height: 100 * _controller!.value.aspectRatio,
                          child: CameraPreview(_controller!),
                        ),
                      ),
                    ),
                  ),

                if (!_isRecording &&
                    _countdown == 0 &&
                    !_isAnalyzing &&
                    !_isLoading &&
                    _errorMessage == null)
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: themeProvider.cardBackgroundColor
                                .withOpacity(isDark ? 0.92 : 0.96),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: themeProvider.cardBorderColor),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _toggleMode(false),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: !_isInterviewMode
                                          ? (isDark
                                              ? const Color(0xFFD97706)
                                              : const Color(0xFFFFF7ED))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                      border: !_isInterviewMode
                                          ? Border.all(
                                              color: isDark
                                                  ? Colors.transparent
                                                  : const Color(0xFFF59E0B),
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.lightbulb_outline_rounded,
                                          size: 15,
                                          color: !_isInterviewMode
                                              ? (isDark
                                                  ? Colors.white
                                                  : const Color(0xFFD97706))
                                              : (isDark
                                                  ? Colors.white70
                                                  : const Color(0xFF6B7280)),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Guided Practice',
                                          style: TextStyle(
                                            color: !_isInterviewMode
                                                ? (isDark
                                                    ? Colors.white
                                                    : const Color(0xFF92400E))
                                                : (isDark
                                                    ? Colors.white70
                                                    : const Color(0xFF4B5563)),
                                            fontSize: 11,
                                            fontWeight: !_isInterviewMode
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _toggleMode(true),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _isInterviewMode
                                          ? (isDark
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFFEFF6FF))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                      border: _isInterviewMode
                                          ? Border.all(
                                              color: isDark
                                                  ? Colors.transparent
                                                  : const Color(0xFF3B82F6),
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.business_center_rounded,
                                          size: 15,
                                          color: _isInterviewMode
                                              ? (isDark
                                                  ? Colors.white
                                                  : const Color(0xFF2563EB))
                                              : (isDark
                                                  ? Colors.white70
                                                  : const Color(0xFF6B7280)),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Interview Mode',
                                          style: TextStyle(
                                            color: _isInterviewMode
                                                ? (isDark
                                                    ? Colors.white
                                                    : const Color(0xFF1E40AF))
                                                : (isDark
                                                    ? Colors.white70
                                                    : const Color(0xFF4B5563)),
                                            fontSize: 11,
                                            fontWeight: _isInterviewMode
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: _isInterviewMode
                                ? (isDark
                                    ? const Color(0xFF0F172A).withOpacity(0.9)
                                    : const Color(0xFFF0F9FF))
                                : (isDark
                                    ? const Color(0xFF1E1E1E).withOpacity(0.9)
                                    : Colors.white),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _isInterviewMode
                                  ? const Color(0xFF3B82F6)
                                  : const Color(0xFFF59E0B),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.3 : 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isInterviewMode
                                    ? Icons.business_center_rounded
                                    : Icons.lightbulb_outline_rounded,
                                color: _isInterviewMode
                                    ? (isDark
                                        ? const Color(0xFF60A5FA)
                                        : const Color(0xFF2563EB))
                                    : (isDark
                                        ? const Color(0xFFFBBF24)
                                        : const Color(0xFFD97706)),
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isInterviewMode
                                          ? 'INTERVIEW QUESTION'
                                          : 'PRACTICE PROMPT',
                                      style: TextStyle(
                                        color: _isInterviewMode
                                            ? (isDark
                                                ? const Color(0xFF93C5FD)
                                                : const Color(0xFF1D4ED8))
                                            : (isDark
                                                ? const Color(0xFFFBBF24)
                                                : const Color(0xFFB45309)),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _currentPrompt,
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF111827),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.edit_note_rounded,
                                  color: themeProvider.primaryColor,
                                  size: 20,
                                ),
                                onPressed: _showCustomPromptsDialog,
                                tooltip: 'Manage custom prompts',
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.shuffle_rounded,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF4B5563),
                                  size: 20,
                                ),
                                onPressed: _shufflePrompt,
                                tooltip: 'Shuffle prompt',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isAnalyzing)
                    Container(
                      color: Colors.black87,
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.greenAccent),
                            SizedBox(height: 24),
                            Text(
                              'AI is analyzing your\nbody language...',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Processing MediaPipe pose data...',
                              style:
                                  TextStyle(color: Colors.white54, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),

                if (_countdown > 0)
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Center(
                      child: Text('$_countdown',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 60,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),

                if (_isRecording)
                  Positioned(
                    top: 20,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(20)),
                      child: const Row(children: [
                        Icon(Icons.fiber_manual_record,
                            color: Colors.white, size: 12),
                        SizedBox(width: 4),
                        Text('REC',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ]),
                    ),
                  ),

                if (_isRecording)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value: _recordingSeconds / _selectedDuration,
                      backgroundColor: Colors.white24,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(Colors.red),
                      minHeight: 4,
                    ),
                  ),
              ],
            ),
          ),

          Container(
            color: bottomChromeColor,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_isRecording && _countdown == 0 && !_isAnalyzing) ...[
                  if (_isInitialized && _errorMessage == null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: themeProvider.scoreSuccessColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: themeProvider.scoreSuccessColor
                                .withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 14, color: themeProvider.scoreSuccessColor),
                          const SizedBox(width: 6),
                          Text(
                            'Camera ready · $_selectedScenario Mode',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: themeProvider.scoreSuccessColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: ['Interview', 'Presentation', 'Elevator Pitch']
                          .map((sc) {
                        final selected = _selectedScenario == sc;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(
                              sc,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: selected ? Colors.white : textColor,
                              ),
                            ),
                            selected: selected,
                            selectedColor: themeProvider.accentColor,
                            backgroundColor: surfaceColor,
                            showCheckmark: false,
                            side: BorderSide(
                              color: selected
                                  ? themeProvider.accentColor
                                  : themeProvider.cardBorderColor,
                            ),
                            onSelected: (v) {
                              if (v) {
                                setState(() => _selectedScenario = sc);
                                _toggleMode(sc == 'Interview');
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Select Duration',
                      style: TextStyle(
                          color: subTextColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ...[10, 15, 20, 30, 60].map((dur) {
                          final isSelected = _selectedDuration == dur;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Text(
                                '${dur}s',
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark
                                          ? Colors.white70
                                          : const Color(0xFF374151)),
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: primaryColor,
                              backgroundColor: isDark
                                  ? const Color(0xFF2D2D2D)
                                  : const Color(0xFFE5E7EB),
                              showCheckmark: false,
                              side: BorderSide(
                                color: isSelected
                                    ? primaryColor
                                    : (isDark
                                        ? Colors.white12
                                        : const Color(0xFFD1D5DB)),
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() => _selectedDuration = dur);
                                }
                              },
                            ),
                          );
                        }),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(
                              ![10, 15, 20, 30, 60].contains(_selectedDuration)
                                  ? 'Custom (${_selectedDuration}s)'
                                  : 'Custom',
                              style: TextStyle(
                                color: ![10, 15, 20, 30, 60]
                                        .contains(_selectedDuration)
                                    ? Colors.white
                                    : (isDark
                                        ? Colors.white70
                                        : const Color(0xFF374151)),
                                fontWeight: ![10, 15, 20, 30, 60]
                                        .contains(_selectedDuration)
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            selected: ![10, 15, 20, 30, 60]
                                .contains(_selectedDuration),
                            selectedColor: primaryColor,
                            backgroundColor: isDark
                                ? const Color(0xFF2D2D2D)
                                : const Color(0xFFE5E7EB),
                            showCheckmark: false,
                            side: BorderSide(
                              color: ![10, 15, 20, 30, 60]
                                      .contains(_selectedDuration)
                                  ? primaryColor
                                  : (isDark
                                      ? Colors.white12
                                      : const Color(0xFFD1D5DB)),
                            ),
                            onSelected: (selected) {
                              _showCustomDurationDialog();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: _isInitialized ? _startRecording : null,
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color:
                                    _isInitialized ? Colors.red : Colors.grey,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: isDark ? Colors.white : primaryColor,
                                    width: 3),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.red.withOpacity(0.4),
                                      blurRadius: 16,
                                      spreadRadius: 3)
                                ],
                              ),
                              child: const Icon(Icons.fiber_manual_record,
                                  color: Colors.white, size: 30),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text('Record ($_selectedDuration s)',
                              style: TextStyle(
                                  color: subTextColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ],
                  ),
                ],
                if (_isRecording) ...[
                  Text(
                      'Recording body language...\n${_selectedDuration - _recordingSeconds} seconds remaining',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                ],
                if (_countdown > 0) ...[
                  Text('Starting in $_countdown...',
                      style: TextStyle(
                          color: textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
