import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'guessing_screen.dart';

class DrawingScreen extends StatefulWidget {
  final int sessionId;

  const DrawingScreen({super.key, required this.sessionId});

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<DrawingScreen> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  List<dynamic> _challenges = [];
  int _currentIndex = 0;

  bool _loading = true;
  bool _sending = false;
  bool _finished = false;

  bool _checkingNextPhase = false;
  bool _guessPhaseReady = false;

  final TextEditingController _promptController = TextEditingController();

  final String baseUrl = "https://pictioniary.wevox.cloud/api";

  @override
  void initState() {
    super.initState();
    _fetchMyChallenges();
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _fetchMyChallenges() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    if (token == null) {
      setState(() => _loading = false);
      return;
    }

    final response = await http.get(
      Uri.parse(
        "$baseUrl/game_sessions/${widget.sessionId}/myChallenges",
      ),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      setState(() {
        _challenges = data is List ? data : [];
        _loading = false;
        _finished = _challenges.isEmpty;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  List<String> _parseForbiddenWords(dynamic raw) {
    if (raw == null) return [];

    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }

    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        return [];
      }
    }

    return [];
  }

  bool _containsForbiddenWords(String prompt, Map challenge) {
    final forbidden = <String>[];

    for (final key in [
      "first_word",
      "second_word",
      "third_word",
      "fourth_word",
      "fifth_word"
    ]) {
      if (challenge[key] != null) {
        forbidden.add(challenge[key].toString().toLowerCase());
      }
    }

    forbidden.addAll(
      _parseForbiddenWords(challenge["forbidden_words"])
          .map((e) => e.toLowerCase()),
    );

    final lowerPrompt = prompt.toLowerCase();
    return forbidden.any((w) => lowerPrompt.contains(w));
  }

  void _showSnack(String message, Color color) {
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _sendPrompt() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) return;

    final challenge = _challenges[_currentIndex];

    if (_containsForbiddenWords(prompt, challenge)) {
      _showSnack(
        "Le prompt contient des mots interdits ❌",
        Colors.red,
      );
      return;
    }

    setState(() => _sending = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    final response = await http.post(
      Uri.parse(
        "$baseUrl/game_sessions/${widget.sessionId}/challenges/${challenge["id"]}/draw",
      ),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({"prompt": prompt}),
    );

    setState(() => _sending = false);

    if (response.statusCode == 200 || response.statusCode == 201) {
      _promptController.clear();

      if (_currentIndex + 1 < _challenges.length) {
        setState(() => _currentIndex++);
      } else {
        setState(() => _finished = true);
        _checkGuessPhaseReady();
      }
    } else {
      _showSnack(
        "Erreur envoi (${response.statusCode})",
        Colors.red,
      );
    }
  }

  Future<void> _checkGuessPhaseReady() async {
    if (_checkingNextPhase) return;

    setState(() => _checkingNextPhase = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    final response = await http.get(
      Uri.parse(
        "$baseUrl/game_sessions/${widget.sessionId}/myChallengesToGuess",
      ),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data is List && data.isNotEmpty) {
        setState(() => _guessPhaseReady = true);
      }
    }

    setState(() => _checkingNextPhase = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final challenge =
        _challenges.isNotEmpty ? _challenges[_currentIndex] : null;

    final forbiddenWords = challenge != null
        ? _parseForbiddenWords(challenge["forbidden_words"])
        : [];

    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        backgroundColor: Colors.blue.shade100,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromARGB(30, 0, 0, 0),
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: _finished
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Tous les prompts ont été envoyés 🎨",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_guessPhaseReady)
                        _ModernButton(
                          text: "Passer à la phase devinette",
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    GuessingScreen(sessionId: widget.sessionId),
                              ),
                            );
                          },
                        )
                      else
                        TextButton(
                          onPressed: _checkGuessPhaseReady,
                          child: const Text("Actualiser"),
                        ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Dessin ${_currentIndex + 1} / ${_challenges.length}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "${challenge["first_word"]} "
                        "${challenge["second_word"]} "
                        "${challenge["third_word"]} "
                        "${challenge["fourth_word"]} "
                        "${challenge["fifth_word"]}",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (forbiddenWords.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: forbiddenWords
                              .map(
                                (w) => Chip(
                                  label: Text(w),
                                  backgroundColor: Colors.red.shade50,
                                  labelStyle:
                                      const TextStyle(color: Colors.red),
                                ),
                              )
                              .toList(),
                        ),

                      const SizedBox(height: 24),

                      TextFormField(
                        controller: _promptController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: "Prompt Stable Diffusion",
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      _ModernButton(
                        text: _sending ? "Envoi..." : "Générer l’image",
                        onPressed: _sending ? () {} : _sendPrompt,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ModernButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;

  const _ModernButton({required this.text, required this.onPressed});

  @override
  State<_ModernButton> createState() => _ModernButtonState();
}

class _ModernButtonState extends State<_ModernButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color:
              _isHovered ? Colors.blue.shade700 : Colors.blue.shade600,
          borderRadius: BorderRadius.circular(14),
          boxShadow: _isHovered
              ? const [
                  BoxShadow(
                    color: Color.fromARGB(77, 33, 150, 243),
                    blurRadius: 10,
                    offset: Offset(0, 5),
                  )
                ]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: widget.onPressed,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 48),
              child: Center(
                child: Text(
                  widget.text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}