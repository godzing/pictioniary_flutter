import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class FinishedScreen extends StatefulWidget {
  final int sessionId;

  const FinishedScreen({super.key, required this.sessionId});

  @override
  State<FinishedScreen> createState() => _FinishedScreenState();
}

class _FinishedScreenState extends State<FinishedScreen> {
  bool _loading = true;
  List<dynamic> _challenges = [];

  final String baseUrl = "https://pictioniary.wevox.cloud/api";

  @override
  void initState() {
    super.initState();
    _fetchFinishedChallenges();
  }

  Future<void> _fetchFinishedChallenges() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    if (token == null) {
      setState(() => _loading = false);
      return;
    }

    final response = await http.get(
      Uri.parse(
        "$baseUrl/game_sessions/${widget.sessionId}/challenges",
      ),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      setState(() {
        _challenges = jsonDecode(response.body);
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  String _buildSentence(Map c) {
    return "${c["first_word"]} "
        "${c["second_word"]} "
        "${c["third_word"]} "
        "${c["fourth_word"]} "
        "${c["fifth_word"]}";
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Partie terminée 🎉"),
        backgroundColor: Colors.deepPurple,
      ),
      body: _challenges.isEmpty
          ? const Center(
              child: Text(
                "Aucun résultat disponible",
                style: TextStyle(fontSize: 18),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _challenges.length,
              itemBuilder: (context, index) {
                final c = _challenges[index];
                final resolved = c["is_resolved"] == true;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _buildSentence(c),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (c["image_url"] != null)
                          Image.network(
                            c["image_url"],
                            height: 200,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (context, error, stackTrace) {
                              return const Text(
                                "Erreur de chargement de l’image",
                              );
                            },
                          ),
                        const SizedBox(height: 10),
                        Text(
                          "Réponse : ${c["answer"] ?? "—"}",
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              resolved
                                  ? Icons.check_circle
                                  : Icons.cancel,
                              color: resolved
                                  ? Colors.green
                                  : Colors.red,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              resolved
                                  ? "Bonne réponse"
                                  : "Mauvaise réponse",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: resolved
                                    ? Colors.green
                                    : Colors.red,
                              ),
                            ),
                          ],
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