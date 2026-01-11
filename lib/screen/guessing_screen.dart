import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'finished_screen.dart';

class GuessingScreen extends StatefulWidget {
  final int sessionId;

  const GuessingScreen({super.key, required this.sessionId});

  @override
  State<GuessingScreen> createState() => _GuessingScreenState();
}

class _GuessingScreenState extends State<GuessingScreen> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  List<dynamic> _challenges = [];
  int _currentIndex = 0;

  bool _loading = true;
  bool _sending = false;
  bool _finished = false;

  final TextEditingController _answerController = TextEditingController();

  final String baseUrl = "https://pictioniary.wevox.cloud/api";

  @override
  void initState() {
    super.initState();
    _fetchChallengesToGuess();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _fetchChallengesToGuess() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    if (token == null) {
      setState(() => _loading = false);
      return;
    }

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

      setState(() {
        _challenges = data is List ? data : [];
        _loading = false;
        _finished = _challenges.isEmpty;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  void _showSnack(String message, Color color) {
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _sendAnswer() async {
    final answer = _answerController.text.trim();
    if (answer.isEmpty) return;

    final challenge = _challenges[_currentIndex];

    setState(() => _sending = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    final response = await http.post(
      Uri.parse(
        "$baseUrl/game_sessions/${widget.sessionId}/challenges/${challenge["id"]}/answer",
      ),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "answer": answer,
        "is_resolved": true,
      }),
    );

    setState(() => _sending = false);

    if (response.statusCode == 200 || response.statusCode == 201) {
      _answerController.clear();

      if (_currentIndex + 1 < _challenges.length) {
        setState(() => _currentIndex++);
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => FinishedScreen(
              sessionId: widget.sessionId,
            ),
          ),
        );
      }
    } else {
      _showSnack(
        "Erreur envoi (${response.statusCode})",
        Colors.red,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Phase de devinette"),
          backgroundColor: Colors.orange,
        ),
        body: _finished
            ? const Center(
                child: Text(
                  "Tous les challenges ont été devinés 🎉\n\n"
                  "En attente des autres joueurs…",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Challenge ${_currentIndex + 1} / ${_challenges.length}",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Expanded(
                      child: Center(
                        child: _challenges[_currentIndex]["image_url"] != null
                            ? Image.network(
                                _challenges[_currentIndex]["image_url"],
                                fit: BoxFit.contain,
                                errorBuilder:
                                    (context, error, stackTrace) {
                                  return const Text(
                                    "Erreur de chargement de l’image",
                                  );
                                },
                              )
                            : const Text(
                                "Image non disponible",
                                style: TextStyle(fontSize: 16),
                              ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _answerController,
                      decoration: const InputDecoration(
                        labelText: "Ta réponse",
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 16),

                    ElevatedButton(
                      onPressed: _sending ? null : _sendAnswer,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        _sending ? "Envoi..." : "Valider la réponse",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}