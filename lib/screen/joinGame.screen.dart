import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'game_screen.dart';

class JoinGameScreen extends StatefulWidget {
  const JoinGameScreen({super.key});

  @override
  State<JoinGameScreen> createState() => _JoinGameScreenState();
}

class _JoinGameScreenState extends State<JoinGameScreen> {
  String _username = "";
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadUsername();
  }

  Future<void> _loadUsername() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString('username') ?? "invité";
    if (!mounted) return;
    setState(() {
      _username = username;
    });
  }

  String get _welcomeDescription {
    final phrases = [
      "Prêt à dessiner et deviner ? 🎨",
      "Un nouveau défi t’attend aujourd’hui ! 💪",
      "Ta créativité va encore briller ! 🌟",
      "Rejoins une partie ou lance-en une nouvelle ! 🚀",
    ];
    phrases.shuffle();
    return phrases.first;
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createGame() async {
    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt');

      if (token == null) {
        _showError("Token non trouvé, veuillez vous reconnecter.");
        return;
      }

      final response = await http.post(
        Uri.parse('https://pictioniary.wevox.cloud/api/game_sessions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final sessionId = (data['id'] is int) ? data['id'] as int : int.parse(data['id'].toString());

        await _joinSessionAsRed(sessionId);

        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GameScreen(sessionId: sessionId),
          ),
        );
      } else {
        _showError("Erreur lors de la création de la partie (${response.statusCode})");
      }
    } catch (e) {
      _showError("Erreur réseau : $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _joinGameDialog() async {
    final idController = TextEditingController();
    String? selectedColor;

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Rejoindre une partie"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "ID de la partie",
                ),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: "Choisis ta couleur"),
                items: const [
                  DropdownMenuItem(value: "red", child: Text("Équipe rouge ❤️")),
                  DropdownMenuItem(value: "blue", child: Text("Équipe bleue 💙")),
                ],
                onChanged: (value) => selectedColor = value,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Annuler"),
            ),
            ElevatedButton(
              onPressed: () async {
                final idText = idController.text.trim();
                if (idText.isEmpty || selectedColor == null) {
                  _showError("Veuillez entrer un ID et choisir une couleur.");
                  return;
                }
                Navigator.pop(context);
                await _joinGame(idText, selectedColor!);
              },
              child: const Text("Rejoindre"),
            ),
          ],
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _fetchGameSession(int id, String token) async {
    final response = await http.get(
      Uri.parse('https://pictioniary.wevox.cloud/api/game_sessions/$id'),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  Future<void> _joinGame(String gameIdText, String color) async {
    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt');

      if (token == null) {
        _showError("Token non trouvé, veuillez vous reconnecter.");
        return;
      }

      final int gameId = int.parse(gameIdText);
      final session = await _fetchGameSession(gameId, token);

      if (session == null) {
        _showError("Impossible de récupérer les infos de la partie.");
        return;
      }

      final redPlayers = session["red_players"] as List<dynamic>? ?? [];
      final bluePlayers = session["blue_players"] as List<dynamic>? ?? [];

      final totalPlayers = redPlayers.length + bluePlayers.length;

      if (totalPlayers >= 4) {
        _showError("La partie est pleine (4 joueurs maximum).");
        return;
      }

      if (color == "red" && redPlayers.length >= 2) {
        _showError("L'équipe rouge est déjà pleine !");
        return;
      }

      if (color == "blue" && bluePlayers.length >= 2) {
        _showError("L'équipe bleue est déjà pleine !");
        return;
      }

      final response = await http.post(
        Uri.parse('https://pictioniary.wevox.cloud/api/game_sessions/$gameIdText/join'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'color': color}),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final sessionId = (data['id'] is int)
            ? data['id'] as int
            : int.parse(data['id'].toString());

        if (!mounted) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GameScreen(sessionId: sessionId),
          ),
        );
      } else {
        String message = "Impossible de rejoindre la partie (${response.statusCode})";
        try {
          final body = jsonDecode(response.body);
          if (body is Map && body.containsKey('message')) {
            message = body['message'].toString();
          }
        } catch (_) {}
        _showError(message);
      }
    } catch (e) {
      _showError("Erreur réseau : $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _joinSessionAsRed(int sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    if (token == null) {
      _showError("Token manquant, impossible de rejoindre automatiquement.");
      return;
    }

    final response = await http.post(
      Uri.parse('https://pictioniary.wevox.cloud/api/game_sessions/$sessionId/join'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        "color": "red",
      }),
    );

    // ignore: avoid_print
    print("Auto-assignation rouge → ${response.statusCode} / ${response.body}");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF74EBD5), Color(0xFFACB6E5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: MediaQuery.of(context).size.width * 0.7,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.only(bottom: 40),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.shade400,
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.account_circle,
                          size: 60, color: Colors.blueGrey),
                      const SizedBox(height: 8),
                      Text(
                        "Bonjour, $_username 👋",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _welcomeDescription,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),

                _isLoading
                    ? const CircularProgressIndicator()
                    : _GameOptionButton(
                        color: Colors.green,
                        icon: Icons.add_circle_outline,
                        title: "Nouvelle partie",
                        subtitle: "Crée une partie et invite tes amis à jouer",
                        onPressed: _createGame,
                      ),
                const SizedBox(height: 20),

                _GameOptionButton(
                  color: Colors.blue,
                  icon: Icons.group,
                  title: "Rejoindre une partie",
                  subtitle: "Entre un code et rejoins une session existante",
                  onPressed: _joinGameDialog,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOptionButton extends StatefulWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;

  const _GameOptionButton({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  @override
  State<_GameOptionButton> createState() => _GameOptionButtonState();
}

class _GameOptionButtonState extends State<_GameOptionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isHovered
              ? [
                  BoxShadow(
                    color: widget.color,
                    blurRadius: 10,
                    offset: const Offset(0, 6),
                  )
                ]
              : [],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Icon(widget.icon, size: 50, color: Colors.white),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.subtitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}
