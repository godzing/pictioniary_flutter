import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WriteChallengesScreen extends StatefulWidget {
  final int sessionId;

  const WriteChallengesScreen({super.key, required this.sessionId});

  @override
  State<WriteChallengesScreen> createState() => _WriteChallengesScreenState();
}

class _WriteChallengesScreenState extends State<WriteChallengesScreen> {
  final _formKey = GlobalKey<FormState>();
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  final TextEditingController firstWordController = TextEditingController();
  final TextEditingController secondWordController = TextEditingController();
  final TextEditingController thirdWordController = TextEditingController();
  final TextEditingController fourthWordController = TextEditingController();
  final TextEditingController fifthWordController = TextEditingController();

  final TextEditingController forbidden1Controller = TextEditingController();
  final TextEditingController forbidden2Controller = TextEditingController();
  final TextEditingController forbidden3Controller = TextEditingController();

  int _sentChallenges = 0;
  final int _maxChallenges = 3;

  final String baseUrl = "https://pictioniary.wevox.cloud/api";

  @override
  void dispose() {
    firstWordController.dispose();
    secondWordController.dispose();
    thirdWordController.dispose();
    fourthWordController.dispose();
    fifthWordController.dispose();
    forbidden1Controller.dispose();
    forbidden2Controller.dispose();
    forbidden3Controller.dispose();
    super.dispose();
  }

  String? wordValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Champ obligatoire";
    }

    final regex = RegExp(r"^[a-zA-ZÀ-ÿ\- ]+$");

    if (!regex.hasMatch(value)) {
      return "Caractères non autorisés";
    }

    return null;
  }

  String? articleValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Champ obligatoire";
    }
    if (value != "un" && value != "une") {
      return "Valeurs autorisées : un / une";
    }
    return null;
  }

  String? prepositionValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return "Champ obligatoire";
    }
    if (value != "sur" && value != "dans") {
      return "Valeurs autorisées : sur / dans";
    }
    return null;
  }

  // ----------------------------
  // UI UTILS
  // ----------------------------
  void _showSnack(String message, Color color) {
    _messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  void _clearForm() {
    firstWordController.clear();
    secondWordController.clear();
    thirdWordController.clear();
    fourthWordController.clear();
    fifthWordController.clear();
    forbidden1Controller.clear();
    forbidden2Controller.clear();
    forbidden3Controller.clear();
  }

  Future<void> _sendChallenge() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    if (token == null) {
      _showSnack("Token manquant, reconnecte-toi", Colors.red);
      return;
    }

    final body = {
      "first_word": firstWordController.text.trim(),
      "second_word": secondWordController.text.trim(),
      "third_word": thirdWordController.text.trim(),
      "fourth_word": fourthWordController.text.trim(),
      "fifth_word": fifthWordController.text.trim(),
      "forbidden_words": [
        forbidden1Controller.text.trim(),
        forbidden2Controller.text.trim(),
        forbidden3Controller.text.trim(),
      ],
    };

    try {
      final response = await http.post(
        Uri.parse(
          "$baseUrl/game_sessions/${widget.sessionId}/challenges",
        ),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() => _sentChallenges++);
        _clearForm();
        _showSnack("Challenge envoyé ✅", Colors.green);

        // ✅ TOUS LES CHALLENGES DE L’UTILISATEUR SONT ENVOYÉS
        if (_sentChallenges >= _maxChallenges) {
          Future.delayed(const Duration(milliseconds: 300), () {
            Navigator.pop(context, true); // 👈 SIGNAL AU GameScreen
          });
        }
      } else {
        String errorMessage = "Erreur serveur";

        try {
          final data = jsonDecode(response.body);
          if (data is Map && data["message"] != null) {
            errorMessage = data["message"];
          }
        } catch (_) {}

        _showSnack(errorMessage, Colors.red);
      }
    } catch (e) {
      _showSnack("Erreur réseau : $e", Colors.red);
    }
  }

  void _validateChallenge() {
    if (_formKey.currentState!.validate()) {
      _sendChallenge();
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: validator ?? wordValidator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Challenge ${_sentChallenges + 1} / $_maxChallenges"),
          backgroundColor: Colors.deepPurple,
        ),
        body: Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey.shade100,
          child: Form(
            key: _formKey,
            child: ListView(
              children: [
                _field(
                  firstWordController,
                  "Article (un / une)",
                  hint: "ex : une",
                  validator: articleValidator,
                ),
                _field(
                  secondWordController,
                  "Objet à dessiner",
                  hint: "ex : poule",
                ),
                _field(
                  thirdWordController,
                  "Préposition (sur / dans)",
                  hint: "ex : sur",
                  validator: prepositionValidator,
                ),
                _field(
                  fourthWordController,
                  "Article (un / une)",
                  hint: "ex : un",
                  validator: articleValidator,
                ),
                _field(
                  fifthWordController,
                  "Support",
                  hint: "ex : mur",
                ),
                const SizedBox(height: 20),
                _field(forbidden1Controller, "Mot interdit 1"),
                _field(forbidden2Controller, "Mot interdit 2"),
                _field(forbidden3Controller, "Mot interdit 3"),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: _validateChallenge,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    "Valider ce challenge",
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}