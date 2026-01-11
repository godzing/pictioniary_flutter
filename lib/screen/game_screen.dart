import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'write_challenges_screen.dart';
import 'drawing_screen.dart';

class GameScreen extends StatefulWidget {
  final int sessionId;

  const GameScreen({super.key, required this.sessionId});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  Map<String, dynamic>? gameData;
  Map<int, String> playerNames = {};
  Timer? _timer;
  bool _isLoading = true;
  String? _errorMessage;

  bool _hasWrittenMyChallenges = false;

  @override
  void initState() {
    super.initState();
    _fetchGameData();
    _timer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _fetchGameData(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchGameData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt');
      if (token == null) return;

      final response = await http.get(
        Uri.parse(
          'https://pictioniary.wevox.cloud/api/game_sessions/${widget.sessionId}',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        setState(() {
          gameData = data;
          _isLoading = false;
        });

        final allPlayers = [
          ...List<int>.from(data["red_team"] ?? []),
          ...List<int>.from(data["blue_team"] ?? []),
        ];

        for (final id in allPlayers) {
          _getPlayerName(id);
        }
      } else {
        setState(() {
          _errorMessage =
              "Erreur (${response.statusCode}) : ${response.reasonPhrase}";
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = "Erreur réseau : $e";
        _isLoading = false;
      });
    }
  }

  Future<void> _startSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('jwt');
      if (token == null) return;

      final response = await http.post(
        Uri.parse(
          'https://pictioniary.wevox.cloud/api/game_sessions/${widget.sessionId}/start',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 204) {
        _fetchGameData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Erreur démarrage (${response.statusCode})"),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur réseau : $e")),
      );
    }
  }

  Future<String> _getPlayerName(int playerId) async {
    if (playerNames.containsKey(playerId)) {
      return playerNames[playerId]!;
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt');

    final response = await http.get(
      Uri.parse('https://pictioniary.wevox.cloud/api/players/$playerId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final name = data["name"] ?? "Joueur #$playerId";
      playerNames[playerId] = name;
      return name;
    }

    return "Joueur #$playerId";
  }

  Widget _buildTeam(String title, List<dynamic> players, Color color) {
    final bgColor =
        color == Colors.red ? Colors.red.shade50 : Colors.blue.shade50;

    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 10),
            if (players.isEmpty)
              const Text("Aucun joueur"),
            ...players.map(
              (p) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FutureBuilder(
                    future: _getPlayerName(p),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Text("Chargement...");
                      }
                      return Text(snapshot.data!);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Erreur")),
        body: Center(child: Text(_errorMessage!)),
      );
    }

    final redTeam = List<dynamic>.from(gameData?['red_team'] ?? []);
    final blueTeam = List<dynamic>.from(gameData?['blue_team'] ?? []);
    final status = gameData?['status'] ?? 'unknown';

    return Scaffold(
      appBar: AppBar(
        title: Text("Partie #${widget.sessionId}"),
        backgroundColor: Colors.green.shade600,
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF74EBD5), Color(0xFFACB6E5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Text(
              "Statut : $status",
              style: const TextStyle(fontSize: 18),
            ),
            Row(
              children: [
                _buildTeam("Équipe Rouge ❤️", redTeam, Colors.red),
                _buildTeam("Équipe Bleue 💙", blueTeam, Colors.blue),
              ],
            ),
            const SizedBox(height: 20),

            // LOBBY
            if (status == "lobby")
              ElevatedButton(
                onPressed: _startSession,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                ),
                child: const Text(
                  "Démarrer la partie",
                  style: TextStyle(color: Colors.white),
                ),
              ),

            if (status == "challenge" && !_hasWrittenMyChallenges)
              ElevatedButton(
                onPressed: () async {
                  final finished = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => WriteChallengesScreen(
                        sessionId: widget.sessionId,
                      ),
                    ),
                  );

                  if (finished == true && mounted) {
                    setState(() {
                      _hasWrittenMyChallenges = true;
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  "Rédiger mes challenges",
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            if (status == "drawing")
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DrawingScreen(
                        sessionId: widget.sessionId,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  "Phase de dessin 🎨",
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}