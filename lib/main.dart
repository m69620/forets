import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';

// ==================== BACKEND ====================

class User {
  String id;
  String name;
  String email;
  String password;
  int totalPoints;
  int streakDays;
  int level;
  List<Map<String, dynamic>> moodHistory;
  List<Map<String, dynamic>> gratitudeEntries;
  List<Map<String, dynamic>> completedChallenges;
  List<Map<String, dynamic>> notifications;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    this.totalPoints = 0,
    this.streakDays = 0,
    this.level = 1,
    List<Map<String, dynamic>>? moodHistory,
    List<Map<String, dynamic>>? gratitudeEntries,
    List<Map<String, dynamic>>? completedChallenges,
    List<Map<String, dynamic>>? notifications,
  })  : moodHistory = moodHistory ?? [],
        gratitudeEntries = gratitudeEntries ?? [],
        completedChallenges = completedChallenges ?? [],
        notifications = notifications ?? [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'password': password,
    'totalPoints': totalPoints,
    'streakDays': streakDays,
    'level': level,
    'moodHistory': moodHistory,
    'gratitudeEntries': gratitudeEntries,
    'completedChallenges': completedChallenges,
    'notifications': notifications,
  };

  factory User.fromJson(Map<String, dynamic> json, String id) => User(
    id: id,
    name: json['name'],
    email: json['email'],
    password: json['password'],
    totalPoints: json['totalPoints'] ?? 0,
    streakDays: json['streakDays'] ?? 0,
    level: json['level'] ?? 1,
    moodHistory: List<Map<String, dynamic>>.from(json['moodHistory'] ?? []),
    gratitudeEntries: List<Map<String, dynamic>>.from(json['gratitudeEntries'] ?? []),
    completedChallenges: List<Map<String, dynamic>>.from(json['completedChallenges'] ?? []),
    notifications: List<Map<String, dynamic>>.from(json['notifications'] ?? []),
  );
}
final userName = UserManager.instance.currentUser?.name.split(' ').first ?? 'Visiteur';
final currentUser = UserManager.instance.currentUser;
final userEmail = currentUser?.email ?? 'email@exemple.com';


class UserManager {
  static final UserManager instance = UserManager._internal();
  UserManager._internal();

  Future<void> updateUser(User user) async {
    currentUser = user;
    await _prefs.setString('user_${user.id}', jsonEncode(user.toJson()));
  }

  late SharedPreferences _prefs;
  User? currentUser;
  bool isLoggedIn = false;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final userId = _prefs.getString('currentUserId');
    if (userId != null) {
      final userData = _prefs.getString('user_$userId');
      if (userData != null) {
        final Map<String, dynamic> json = Map<String, dynamic>.from(jsonDecode(userData));
        currentUser = User.fromJson(json, userId);
        isLoggedIn = true;
      }
    }
  }

  Future<bool> register(String name, String email, String password) async {
    final userId = DateTime.now().millisecondsSinceEpoch.toString();
    final user = User(
      id: userId,
      name: name,
      email: email,
      password: password,
    );

    await _prefs.setString('user_$userId', jsonEncode(user.toJson()));
    currentUser = user;
    isLoggedIn = true;
    await _prefs.setString('currentUserId', userId);
    await _createInitialNotifications();
    return true;
  }

  Future<bool> login(String email, String password) async {
    final keys = _prefs.getKeys();
    for (String key in keys) {
      if (key.startsWith('user_')) {
        final userData = _prefs.getString(key);
        if (userData != null) {
          final Map<String, dynamic> json = Map<String, dynamic>.from(jsonDecode(userData));

          if (json['email'] == email && json['password'] == password) {
            final userId = key.substring(5);
            currentUser = User.fromJson(json, userId);
            isLoggedIn = true;
            await _prefs.setString('currentUserId', userId);
            return true;
          }
        }
      }
    }
    return false;
  }

  Future<void> logout() async {
    await _prefs.remove('currentUserId');
    currentUser = null;
    isLoggedIn = false;
  }

  Future<void> _createInitialNotifications() async {
    if (currentUser == null) return;
    currentUser!.notifications.insert(0, {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'title': 'Bienvenue sur Sérénit\'heure !',
      'message': 'Commencez votre voyage vers le bien-être dès maintenant.',
      'time': DateTime.now().toIso8601String(),
      'read': false,
      'type': 'welcome',
    });
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }

  Future<void> addMoodEntry(String mood, String note, String emoji) async {
    if (currentUser == null) return;
    currentUser!.moodHistory.insert(0, {
      'mood': mood,
      'note': note,
      'emoji': emoji,
      'date': DateTime.now().toIso8601String(),
    });
    currentUser!.totalPoints += 10;
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }

  Future<void> addGratitudeEntry(String text) async {
    if (currentUser == null) return;
    currentUser!.gratitudeEntries.insert(0, {
      'text': text,
      'date': DateTime.now().toIso8601String(),
    });
    currentUser!.totalPoints += 5;
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }

  Future<void> completeChallenge(Map<String, dynamic> challenge) async {
    if (currentUser == null) return;
    currentUser!.completedChallenges.add({
      ...challenge,
      'completedDate': DateTime.now().toIso8601String(),
    });
    currentUser!.totalPoints += challenge['points'] as int;
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }

  Future<void> markNotificationAsRead(String id) async {
    if (currentUser == null) return;
    final index = currentUser!.notifications.indexWhere((n) => n['id'] == id);
    if (index != -1) {
      currentUser!.notifications[index]['read'] = true;
      await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
    }
  }

  Future<void> markAllNotificationsAsRead() async {
    if (currentUser == null) return;
    for (var notification in currentUser!.notifications) {
      notification['read'] = true;
    }
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }

  Future<void> clearAllNotifications() async {
    if (currentUser == null) return;
    currentUser!.notifications.clear();
    await _prefs.setString('user_${currentUser!.id}', jsonEncode(currentUser!.toJson()));
  }
}

class AppProvider extends ChangeNotifier {
  User? get currentUser => UserManager.instance.currentUser;
  bool get isLoggedIn => UserManager.instance.isLoggedIn;

  Future<bool> register(String name, String email, String password) async {
    final success = await UserManager.instance.register(name, email, password);
    if (success) notifyListeners();
    return success;
  }

  Future<bool> login(String email, String password) async {
    final success = await UserManager.instance.login(email, password);
    if (success) notifyListeners();
    return success;
  }

  Future<void> logout() async {
    await UserManager.instance.logout();
    notifyListeners();
  }

  void refresh() => notifyListeners();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UserManager.instance.init();
  runApp(const HealApp());
}

class HealApp extends StatelessWidget {
  const HealApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider(),
      child: MaterialApp(
        title: "Sérénit'heure",
        theme: ThemeData(
          primarySwatch: Colors.teal,
          scaffoldBackgroundColor: const Color(0xFF1A1A1A),
          brightness: Brightness.dark,
        ),
        home: Consumer<AppProvider>(
          builder: (context, provider, _) {
            if (provider.isLoggedIn) {
              return const HomeScreen();
            }
            return const SignUpScreen();
          },
        ),
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaleFactor: 1.0),
            child: GestureDetector(
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child!,
            ),
          );
        },
      ),
    );
  }
}

// Écran de connexion amélioré
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({Key? key}) : super(key: key);

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (value == null || value.isEmpty) {
      return 'Veuillez entrer votre nom complet';
    }
    if (value.length < 3) {
      return 'Le nom doit contenir au moins 3 caractères';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Veuillez entrer votre email ou numéro de téléphone';
    }
    if (value.contains('@')) {
      final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
      if (!emailRegex.hasMatch(value)) {
        return 'Email invalide';
      }
    } else {
      final phoneRegex = RegExp(r'^[0-9]{10}$');
      if (!phoneRegex.hasMatch(value.replaceAll(RegExp(r'[\s-]'), ''))) {
        return 'Numéro de téléphone invalide';
      }
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Veuillez entrer un mot de passe';
    }
    if (value.length < 8) {
      return 'Le mot de passe doit contenir au moins 8 caractères';
    }
    if (!value.contains(RegExp(r'[A-Z]'))) {
      return 'Le mot de passe doit contenir au moins une majuscule';
    }
    if (!value.contains(RegExp(r'[0-9]'))) {
      return 'Le mot de passe doit contenir au moins un chiffre';
    }
    return null;
  }

  Future<void> _handleSignUp() async {
    if (_formKey.currentState!.validate()) {
      if (!_acceptedTerms) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Veuillez accepter les conditions'), backgroundColor: Colors.red),
        );
        return;
      }

      setState(() => _isLoading = true);
      final success = await context.read<AppProvider>().register(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );
      setState(() => _isLoading = false);

      if (!success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erreur lors de l\'inscription'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                Colors.teal.withOpacity(0.3),
                const Color(0xFF1A1A1A),
              ],
              center: const Alignment(0.5, -0.3),
              radius: 1.5,
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      const Text(
                        "Sérénit'heure",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 50,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4DD0C8),
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 40),

                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.grey[800]!.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Créer un compte',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 24),

                            TextFormField(
                              controller: _nameController,
                              validator: _validateName,
                              decoration: InputDecoration(
                                labelText: 'Nom complet',
                                labelStyle: const TextStyle(color: Colors.grey),
                                prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF4DD0C8)),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Color(0xFF4DD0C8), width: 2),
                                ),
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 16),

                            TextFormField(
                              controller: _emailController,
                              validator: _validateEmail,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Email ou Numéro',
                                labelStyle: const TextStyle(color: Colors.grey),
                                prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF4DD0C8)),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Color(0xFF4DD0C8), width: 2),
                                ),
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 16),

                            TextFormField(
                              controller: _passwordController,
                              validator: _validatePassword,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                labelStyle: const TextStyle(color: Colors.grey),
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF4DD0C8)),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                    color: Colors.grey,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Color(0xFF4DD0C8), width: 2),
                                ),
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 24),

                            Row(
                              children: [
                                Checkbox(
                                  value: _acceptedTerms,
                                  onChanged: (value) {
                                    setState(() {
                                      _acceptedTerms = value ?? false;
                                    });
                                  },
                                  activeColor: const Color(0xFF4DD0C8),
                                ),
                                const Expanded(
                                  child: Text(
                                    "J'accepte les conditions d'utilisation",
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),

                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleSignUp,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4DD0C8),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                                    : const Text(
                                  'Continuer',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            Center(
                              child: TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const SignInScreen(),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Déjà membre ? Se connecter',
                                  style: TextStyle(color: Color(0xFF4DD0C8)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

// Écran de connexion (Sign In)
class SignInScreen extends StatefulWidget {
  const SignInScreen({Key? key}) : super(key: key);

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      final success = await context.read<AppProvider>().login(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );
      setState(() => _isLoading = false);

      if (!success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email ou mot de passe incorrect'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [
                Colors.teal.withOpacity(0.3),
                const Color(0xFF1A1A1A),
              ],
              center: const Alignment(0.5, -0.3),
              radius: 1.5,
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      const Text(
                        "Sérénit'heure",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 56,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4DD0C8),
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 40),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.grey[800]!.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Connexion',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: _emailController,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Veuillez entrer votre email';
                                }
                                return null;
                              },
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                labelStyle: TextStyle(color: Colors.grey),
                                prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF4DD0C8)),
                                enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey),
                                ),
                                focusedBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: Color(0xFF4DD0C8), width: 2),
                                ),
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _passwordController,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Veuillez entrer votre mot de passe';
                                }
                                return null;
                              },
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                labelStyle: const TextStyle(color: Colors.grey),
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF4DD0C8)),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                    color: Colors.grey,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.grey),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Color(0xFF4DD0C8), width: 2),
                                ),
                              ),
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      backgroundColor: const Color(0xFF2A2A2A),
                                      title: const Text(
                                        'Mot de passe oublié',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Entrez votre email pour réinitialiser votre mot de passe',
                                            style: TextStyle(color: Colors.grey[400]),
                                          ),
                                          const SizedBox(height: 16),
                                          TextFormField(
                                            decoration: const InputDecoration(
                                              labelText: 'Email',
                                              labelStyle: TextStyle(color: Colors.grey),
                                            ),
                                            style: const TextStyle(color: Colors.white),
                                          ),
                                        ],
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(context),
                                          child: const Text('Annuler'),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Email de réinitialisation envoyé'),
                                                backgroundColor: Colors.green,
                                              ),
                                            );
                                          },
                                          child: const Text(
                                            'Envoyer',
                                            style: TextStyle(color: Color(0xFF4DD0C8)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Mot de passe oublié ?',
                                  style: TextStyle(color: Color(0xFF4DD0C8)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _handleSignIn,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4DD0C8),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                                    : const Text(
                                  'Se connecter',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Center(
                              child: TextButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                },
                                child: const Text(
                                  'Pas encore membre ? S\'inscrire',
                                  style: TextStyle(color: Color(0xFF4DD0C8)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

// Écran d'accueil
class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String selectedTab = 'Daily';
  int _selectedIndex = 0;
  final List<String> _tabs = ['Daily', 'Weekly', 'Monthly'];

  // Données des activités recommandées
  final List<Map<String, dynamic>> _recommendedActivities = [
    {
      'title': 'Méditation du matin',
      'duration': '10 min',
      'icon': Icons.self_improvement,
      'color': Colors.purple,
    },
    {
      'title': 'Yoga doux',
      'duration': '15 min',
      'icon': Icons.self_improvement,
      'color': Colors.green,
    },
    {
      'title': 'Respiration profonde',
      'duration': '5 min',
      'icon': Icons.air,
      'color': Colors.blue,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        actions: [
          IconButton(
            icon: Badge(
              label: const Text('3'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const NotificationsScreen()),
              );
            },
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: _selectedIndex == 0
          ? _buildHomeContent()
          : _selectedIndex == 1
          ? const StatisticsScreen()
          : _selectedIndex == 2
          ? const MeditationScreen()
          : const ProfileScreen(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        backgroundColor: const Color(0xFF2A2A2A),
        selectedItemColor: const Color(0xFF4DD0C8),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Accueil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: 'Statistiques',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.self_improvement),
            label: 'Méditation',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: const Color(0xFF2A2A2A),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              color: Color(0xFF4DD0C8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Image.asset(
                      'assets/profile.png',
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.person, size: 40, color: Color(0xFF4DD0C8));
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                  Text(currentUser?.name ?? 'Utilisateur'),
                  Text(currentUser?.email ?? 'email@exemple.com'),
              ],

            ),
          ),
          // Section Bien-être
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'BIEN-ÊTRE',
              style: TextStyle(
                color: Color(0xFF4DD0C8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          _buildDrawerItem(Icons.self_improvement, 'Méditation', () {
            Navigator.pop(context);
            setState(() {
              _selectedIndex = 2;
            });
          }),
          _buildDrawerItem(Icons.air, 'Respiration', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const BreathingExerciseScreen()),
            );
          }),
          _buildDrawerItem(Icons.music_note, 'Sons d\'ambiance', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AmbientSoundsScreen()),
            );
          }),

          // Section Suivi
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'SUIVI',
              style: TextStyle(
                color: Color(0xFF4DD0C8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          _buildDrawerItem(Icons.favorite, 'Journal émotionnel', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const MoodTrackingScreen()),
            );
          }),
          _buildDrawerItem(Icons.emoji_events, 'Défis quotidiens', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const DailyChallengesScreen()),
            );
          }),
          _buildDrawerItem(Icons.favorite_border, 'Gratitude', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const GratitudeJournalScreen()),
            );
          }),
          _buildDrawerItem(Icons.notifications_active, 'Rappels intelligents', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SmartRemindersScreen()),
            );
          }),

          // Section Communauté
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'COMMUNAUTÉ',
              style: TextStyle(
                color: Color(0xFF4DD0C8),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          _buildDrawerItem(Icons.people, 'Communauté', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const CommunityScreen()),
            );
          }),

          const Divider(color: Colors.grey),

          // Section Autres
          _buildDrawerItem(Icons.calendar_today, 'Calendrier', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const CalendarScreen()),
            );
          }),
          _buildDrawerItem(Icons.fitness_center, 'Exercices', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ExerciseScreen()),
            );
          }),
          _buildDrawerItem(Icons.restaurant_menu, 'Nutrition', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const NutritionScreen()),
            );
          }),
          _buildDrawerItem(Icons.bedtime, 'Sommeil', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SleepScreen()),
            );
          }),
          _buildDrawerItem(Icons.settings, 'Paramètres', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SettingsScreen()),
            );
          }),
          _buildDrawerItem(Icons.help, 'Aide', () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const HelpScreen()),
            );
          }),
          _buildDrawerItem(Icons.exit_to_app, 'Déconnexion', () {
            Navigator.pop(context);
            _showLogoutDialog();
          }, isLogout: true),
        ],
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Déconnexion',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Êtes-vous sûr de vouloir vous déconnecter ?',
          style: TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () async {
              await context.read<AppProvider>().logout();
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Déconnexion', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String title, VoidCallback onTap, {bool isLogout = false}) {
    return ListTile(
      leading: Icon(icon, color: isLogout ? Colors.red : const Color(0xFF4DD0C8)),
      title: Text(
        title,
        style: TextStyle(color: isLogout ? Colors.red : Colors.white),
      ),
      onTap: onTap,
    );
  }

  Widget _buildHomeContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Salut $userName,',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),

          // Sélecteur de tab
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _tabs.map((tab) {
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _buildTab(tab),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),

          // Analyse du sommeil
          _buildSleepAnalysis(),
          const SizedBox(height: 20),

          // Statistiques rapides
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Méditation',
                  '0',
                  Icons.self_improvement,
                  Colors.purple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Calories',
                  '0',
                  Icons.local_fire_department,
                  Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Exercice',
                  '0',
                  Icons.fitness_center,
                  Colors.red,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Pas',
                  '0',
                  Icons.directions_walk,
                  Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Recommandations
          _buildRecommendations(),
        ],
      ),
    );
  }

  Widget _buildTab(String title) {
    final isSelected = selectedTab == title;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedTab = title;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Affichage des données $title'),
              duration: const Duration(seconds: 1),
            ),
          );
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2A4A4A) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF2A4A4A),
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey[400],
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildSleepAnalysis() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Analyse de la nuit',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 100,
                    height: 100,
                    child: CircularProgressIndicator(
                      value: 0.804,
                      strokeWidth: 8,
                      backgroundColor: Colors.grey[700],
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF4DD0C8),
                      ),
                    ),
                  ),
                  const Column(
                    children: [
                      Text(
                        'Quality',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '0 %',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '0',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Sleep Duration',
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'avg sleep time',
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SleepScreen(),
                    ),
                  );
                },
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bedtime, size: 40, color: Color(0xFF4DD0C8)),
                      SizedBox(height: 4),
                      Text(
                        'Détails',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StatisticsScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        height: 120,
        decoration: BoxDecoration(
          color: const Color(0xFF2A4A4A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 11,
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                Icon(icon, color: color, size: 30),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendations() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recommandé pour vous',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        Column(
          children: _recommendedActivities.map((activity) {
            return _buildActivityCard(activity);
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildActivityCard(Map<String, dynamic> activity) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ActivityDetailScreen(activity: activity),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF2A4A4A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[800]!),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (activity['color'] as Color).withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                activity['icon'] as IconData,
                color: activity['color'] as Color,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity['title'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activity['duration'] as String,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MeditationTimerScreen(
                      title: activity['title'] as String,
                      duration: activity['duration'] as String,
                      color: activity['color'] as Color,
                    ),
                  ),
                );
              },
              icon: const Icon(
                Icons.play_circle_filled,
                color: Color(0xFF4DD0C8),
                size: 40,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== NOUVELLES FONCTIONNALITÉS ORIGINALES ====================

// 1. Journal Émotionnel
class MoodTrackingScreen extends StatefulWidget {
  const MoodTrackingScreen({Key? key}) : super(key: key);

  @override
  State<MoodTrackingScreen> createState() => _MoodTrackingScreenState();
}

class _MoodTrackingScreenState extends State<MoodTrackingScreen> {
  String _selectedMood = '';
  final TextEditingController _noteController = TextEditingController();
  final List<Map<String, dynamic>> _moodOptions = [
    {'emoji': '😊', 'label': 'Très heureux', 'color': Colors.green},
    {'emoji': '😌', 'label': 'Heureux', 'color': Colors.lightGreen},
    {'emoji': '😐', 'label': 'Neutre', 'color': Colors.blue},
    {'emoji': '😔', 'label': 'Triste', 'color': Colors.orange},
    {'emoji': '😫', 'label': 'Stressé', 'color': Colors.red},
  ];


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Journal émotionnel'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.analytics),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MoodStatisticsScreen()),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Citation du jour

            const SizedBox(height: 24),

            // Comment vous sentez-vous aujourd'hui ?
            const Text(
              'Comment vous sentez-vous aujourd\'hui ?',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),

            // Options d'humeur
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1,
              ),
              itemCount: _moodOptions.length,
              itemBuilder: (context, index) {
                final mood = _moodOptions[index];
                final isSelected = _selectedMood == mood['label'];

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedMood = mood['label'] as String;
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (mood['color'] as Color).withOpacity(0.3)
                          : const Color(0xFF2A4A4A),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? mood['color'] as Color
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          mood['emoji'] as String,
                          style: const TextStyle(fontSize: 32),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          mood['label'] as String,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey[400],
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            // Note personnelle
            const Text(
              'Note personnelle (optionnelle)',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Pourquoi vous sentez-vous ainsi ?',
                hintStyle: TextStyle(color: Colors.grey[500]),
                filled: true,
                fillColor: const Color(0xFF2A4A4A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 24),

            // Bouton d'enregistrement
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedMood.isEmpty ? null : () async {
                  final selectedMoodData = _moodOptions.firstWhere((m) => m['label'] == _selectedMood);
                  await UserManager.instance.addMoodEntry(_selectedMood, _noteController.text, selectedMoodData['emoji'] as String);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Humeur enregistrée : $_selectedMood'), backgroundColor: Colors.green),
                  );
                  _noteController.clear();
                  setState(() => _selectedMood = '');
                  context.read<AppProvider>().refresh();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4DD0C8),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Enregistrer mon humeur',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Historique récent
            Builder(
              builder: (context) {
                final moodHistory = UserManager.instance.currentUser?.moodHistory ?? [];
                if (moodHistory.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Historique récent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 16),
                    ...moodHistory.take(5).map((entry) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFF2A4A4A), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Text(entry['emoji'] as String, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry['mood'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                                if ((entry['note'] as String).isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(entry['note'] as String, style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                                ],
                              ],
                            ),
                          ),
                          Text(_formatDate(DateTime.parse(entry['date'])), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                        ],
                      ),
                    )),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }


  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date).inDays;

    if (difference == 0) return 'Aujourd\'hui';
    if (difference == 1) return 'Hier';
    return 'Il y a $difference jours';
  }
}

// 2. Statistiques d'humeur
class MoodStatisticsScreen extends StatelessWidget {
  const MoodStatisticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques émotionnelles'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Score de bien-être émotionnel
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.purple.withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Bien-être émotionnel',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  CircularPercentIndicator(
                    radius: 80,
                    lineWidth: 12,
                    percent: 0.76,
                    center: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          '76%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const Text(
                          'Moyenne',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    progressColor: const Color(0xFF4DD0C8),
                    backgroundColor: Colors.grey[800]!,
                  ),
                  const SizedBox(height: 20),
                  _buildMoodDistribution(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Graphique d'évolution
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Évolution',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    height: 200,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.show_chart,
                            size: 60,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Graphique d\'évolution',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Recommandations personnalisées
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recommandations personnalisées',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildRecommendationItem(
                    'Méditation guidée',
                    'Pour réduire le stress',
                    Icons.self_improvement,
                    Colors.purple,
                  ),
                  _buildRecommendationItem(
                    'Exercices de respiration',
                    'Pour calmer l\'anxiété',
                    Icons.air,
                    Colors.blue,
                  ),
                  _buildRecommendationItem(
                    'Journal de gratitude',
                    'Pour cultiver la positivité',
                    Icons.favorite,
                    Colors.red,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodDistribution() {
    return Column(
      children: [
        _buildMoodRow('😊 Très heureux', 30, Colors.green),
        _buildMoodRow('😌 Heureux', 40, Colors.lightGreen),
        _buildMoodRow('😐 Neutre', 20, Colors.blue),
        _buildMoodRow('😔 Triste', 5, Colors.orange),
        _buildMoodRow('😫 Stressé', 5, Colors.red),
      ],
    );
  }

  Widget _buildMoodRow(String label, int percentage, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: percentage / 100,
              backgroundColor: Colors.grey[800],
              color: color,
              minHeight: 8,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$percentage%',
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendationItem(String title, String description, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {},
            child: const Text(
              'Essayer',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }
}

// 3. Défis quotidiens
class DailyChallengesScreen extends StatefulWidget {
  const DailyChallengesScreen({Key? key}) : super(key: key);

  @override
  State<DailyChallengesScreen> createState() => _DailyChallengesScreenState();
}

class _DailyChallengesScreenState extends State<DailyChallengesScreen> {
  final List<Map<String, dynamic>> _challenges = [
    {
      'id': '1',
      'title': '10 min de méditation',
      'description': 'Commencez votre journée par une séance de méditation',
      'points': 50,
      'icon': Icons.self_improvement,
      'color': Colors.purple,
      'completed': false,
    },
    {
      'id': '2',
      'title': 'Boire 2L d\'eau',
      'description': 'Restez hydraté tout au long de la journée',
      'points': 30,
      'icon': Icons.water_drop,
      'color': Colors.blue,
      'completed': false,
    },
    {
      'id': '3',
      'title': '30 min de marche',
      'description': 'Marchez au moins 30 minutes aujourd\'hui',
      'points': 40,
      'icon': Icons.directions_walk,
      'color': Colors.green,
      'completed': true,
    },
    {
      'id': '4',
      'title': 'Gratitude',
      'description': 'Notez 3 choses pour lesquelles vous êtes reconnaissant',
      'points': 25,
      'icon': Icons.favorite,
      'color': Colors.red,
      'completed': false,
    },
    {
      'id': '5',
      'title': 'Respiration profonde',
      'description': 'Faites 5 minutes de respiration consciente',
      'points': 35,
      'icon': Icons.air,
      'color': Colors.teal,
      'completed': false,
    },
  ];

  List<Map<String, dynamic>> _completedChallenges = [];

  @override
  void initState() {
    super.initState();
    _completedChallenges.addAll(_challenges.where((c) => c['completed'] as bool));
  }

  @override
  Widget build(BuildContext context) {
    final activeChallenges = _challenges.where((c) => !c['completed']).toList();
    final currentUser = UserManager.instance.currentUser;
    final userPoints = currentUser?.totalPoints ?? 0;
    final userLevel = currentUser?.level ?? 1;
    final levelProgress = (userPoints % 500) / 500;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Défis quotidiens'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _resetChallenges,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Carte de niveau
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber.withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '$userLevel',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Niveau $userLevel',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: levelProgress,
                          backgroundColor: Colors.grey[800],
                          color: Colors.amber,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$userPoints points • Niveau suivant: ${(userLevel + 1) * 500} points',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Défis du jour
            const Text(
              'Défis du jour',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),

            ...activeChallenges.map((challenge) {
              return _buildChallengeCard(challenge);
            }),

            const SizedBox(height: 24),

            // Défis complétés
            if (_completedChallenges.isNotEmpty) ...[
              const Text(
                'Défis complétés',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 16),
              ..._completedChallenges.map((challenge) {
                return _buildCompletedChallengeCard(challenge);
              }),
            ],

            const SizedBox(height: 24),

            // Récompenses disponibles
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Récompenses disponibles',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildRewardItem('Nouvelle ambiance sonore', 200, Icons.music_note),
                  _buildRewardItem('Thème exclusif', 500, Icons.palette),
                  _buildRewardItem('Badge spécial', 1000, Icons.emoji_events),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengeCard(Map<String, dynamic> challenge) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey[800]!,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (challenge['color'] as Color).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  challenge['icon'] as IconData,
                  color: challenge['color'] as Color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      challenge['title'] as String,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      challenge['description'] as String,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '+${challenge['points']}',
                      style: const TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                await UserManager.instance.completeChallenge(challenge);
                setState(() {
                  challenge['completed'] = true;
                  _completedChallenges.add(challenge);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Défi complété ! +${challenge['points']} points'),
                    backgroundColor: Colors.green,
                  ),
                );
                context.read<AppProvider>().refresh();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: challenge['color'] as Color,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: const Text('Compléter le défi'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedChallengeCard(Map<String, dynamic> challenge) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Colors.green, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              challenge['title'] as String,
              style: const TextStyle(
                color: Colors.white70,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ),
          Text(
            '+${challenge['points']}',
            style: const TextStyle(color: Colors.amber),
          ),
        ],
      ),
    );
  }

  Widget _buildRewardItem(String title, int points, IconData icon) {
    final currentUser = UserManager.instance.currentUser;
    final userPoints = currentUser?.totalPoints ?? 0;
    final canAfford = userPoints >= points;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: canAfford ? Colors.grey[800] : Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: canAfford ? const Color(0xFF4DD0C8) : Colors.grey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: canAfford ? Colors.white : Colors.grey[600],
                  ),
                ),
                Text(
                  '$points points',
                  style: TextStyle(
                    color: canAfford ? Colors.amber : Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (canAfford)
            TextButton(
              onPressed: () async {
                if (UserManager.instance.currentUser != null) {
                  UserManager.instance.currentUser!.totalPoints -= points;
                  await UserManager.instance.updateUser(UserManager.instance.currentUser!);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$title débloqué !'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  setState(() {});
                  context.read<AppProvider>().refresh();
                }
              },
              child: const Text(
                'Débloquer',
                style: TextStyle(color: Color(0xFF4DD0C8)),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey[700],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${points - userPoints} manquants',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  void _resetChallenges() {
    setState(() {
      for (var challenge in _challenges) {
        challenge['completed'] = false;
      }
      _completedChallenges.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nouveaux défis générés !'),
        backgroundColor: Color(0xFF4DD0C8),
      ),
    );
  }
}

// 4. Sons d'ambiance
class AmbientSoundsScreen extends StatefulWidget {
  const AmbientSoundsScreen({Key? key}) : super(key: key);

  @override
  State<AmbientSoundsScreen> createState() => _AmbientSoundsScreenState();
}

class _AmbientSoundsScreenState extends State<AmbientSoundsScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final List<Map<String, dynamic>> _sounds = [
    {'name': 'Pluie légère', 'icon': Icons.water_drop, 'color': Colors.blue, 'duration': '60 min', 'file': 'pluie.mp3'},
    {'name': 'Forêt calme', 'icon': Icons.park, 'color': Colors.green, 'duration': '45 min', 'file': 'foret.wav'},
    {'name': 'Vagues de l\'océan', 'icon': Icons.waves, 'color': Colors.teal, 'duration': '90 min', 'file': 'vague.mp3'},
    {'name': 'Feu de camp', 'icon': Icons.local_fire_department, 'color': Colors.orange, 'duration': '30 min', 'file': 'feudecamp.mp3'},
    {'name': 'Vent doux', 'icon': Icons.air, 'color': Colors.grey, 'duration': '50 min', 'file': 'vent.wav'},
    {'name': 'Chant du coq', 'icon': Icons.pets, 'color': Colors.brown, 'duration': '40 min', 'file': 'coq.mp3'},
  ];

  String? _currentlyPlaying;
  double _volume = 0.5;
  Timer? _timer;
  Timer? _sleepTimer;

  @override
  void dispose() {
    _audioPlayer.dispose();
    _timer?.cancel();
    _sleepTimer?.cancel();
    super.dispose();
  }

  Future<void> _playSound(String fileName) async {
    await _audioPlayer.play(AssetSource('sounds/$fileName'));
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      // Mettre à jour la progression si besoin
    });
  }

  Future<void> _stopSound() async {
    await _audioPlayer.stop();
    _timer?.cancel();
  }

  void _setVolume(double volume) {
    _audioPlayer.setVolume(volume);
    setState(() {
      _volume = volume;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sons d\'ambiance'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1,
              ),
              itemCount: _sounds.length,
              itemBuilder: (context, index) {
                final sound = _sounds[index];
                final isPlaying = _currentlyPlaying == sound['name'];

                return GestureDetector(
                  onTap: () async {
                    if (isPlaying) {
                      await _stopSound();
                      setState(() {
                        _currentlyPlaying = null;
                      });
                    } else {
                      await _stopSound();
                      await _playSound(sound['file']);
                      setState(() {
                        _currentlyPlaying = sound['name'] as String;
                      });
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          (sound['color'] as Color).withOpacity(0.3),
                          const Color(0xFF2A4A4A),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isPlaying ? sound['color'] as Color : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                sound['icon'] as IconData,
                                size: 40,
                                color: sound['color'] as Color,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                sound['name'] as String,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                sound['duration'] as String,
                                style: TextStyle(color: Colors.grey[400], fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        if (isPlaying)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                              child: const Icon(Icons.volume_up, color: Colors.white, size: 16),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Contrôleur de lecture
          if (_currentlyPlaying != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Lecture en cours', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                            Text(_currentlyPlaying!, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await _stopSound();
                          setState(() {
                            _currentlyPlaying = null;
                          });
                        },
                        icon: const Icon(Icons.stop, color: Colors.red),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.volume_down, color: Colors.grey),
                      Expanded(
                        child: Slider(
                          value: _volume,
                          onChanged: (value) {
                            _setVolume(value);
                          },
                          activeColor: const Color(0xFF4DD0C8),
                        ),
                      ),
                      const Icon(Icons.volume_up, color: Colors.grey),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: 0.3,
                    backgroundColor: Colors.grey[800],
                    color: const Color(0xFF4DD0C8),
                    minHeight: 4,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('03:45', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                      Text('60:00', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),

          // Timer de sommeil
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF2A4A4A),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildTimerOption('15 min', 15),
                _buildTimerOption('30 min', 30),
                _buildTimerOption('60 min', 60),
                _buildTimerOption('90 min', 90),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerOption(String duration, int minutes) {
    return GestureDetector(
      onTap: () {
        _sleepTimer?.cancel();
        _sleepTimer = Timer(Duration(minutes: minutes), () async {
          await _stopSound();
          setState(() {
            _currentlyPlaying = null;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Arrêt automatique'), backgroundColor: Color(0xFF4DD0C8)),
            );
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Arrêt automatique dans $duration'), backgroundColor: const Color(0xFF4DD0C8)),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.grey[800],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(duration, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

// 5. Exercices de respiration
class BreathingExerciseScreen extends StatefulWidget {
  const BreathingExerciseScreen({Key? key}) : super(key: key);

  @override
  State<BreathingExerciseScreen> createState() => _BreathingExerciseScreenState();
}

class _BreathingExerciseScreenState extends State<BreathingExerciseScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  String _currentPhase = 'Inspirez';
  int _cycleCount = 0;
  Timer? _breathTimer;
  bool _isRunning = false;
  int _selectedExercise = 0;

  final List<Map<String, dynamic>> _exercises = [
    {
      'name': 'Respiration carrée',
      'description': 'Inspirez - Retenez - Expirez - Retenez',
      'inhale': 4,
      'hold': 4,
      'exhale': 4,
      'holdAfter': 4,
      'color': Colors.blue,
    },
    {
      'name': 'Respiration 4-7-8',
      'description': 'Relaxation profonde',
      'inhale': 4,
      'hold': 7,
      'exhale': 8,
      'holdAfter': 0,
      'color': Colors.purple,
    },
    {
      'name': 'Respiration abdominale',
      'description': 'Pour la détente',
      'inhale': 5,
      'hold': 2,
      'exhale': 5,
      'holdAfter': 2,
      'color': Colors.green,
    },
    {
      'name': 'Respiration énergisante',
      'description': 'Pour l\'énergie',
      'inhale': 3,
      'hold': 0,
      'exhale': 3,
      'holdAfter': 0,
      'color': Colors.orange,
    },
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _controller.reverse();
      } else if (status == AnimationStatus.dismissed) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _breathTimer?.cancel();
    super.dispose();
  }

  void _startBreathing() {
    setState(() {
      _isRunning = true;
      _cycleCount = 0;
      _currentPhase = 'Inspirez';
    });

    _controller.forward();
    _startCycle();
  }

  void _startCycle() {
    final exercise = _exercises[_selectedExercise];
    List<Map<String, dynamic>> phases = [
      {'name': 'Inspirez', 'duration': exercise['inhale']},
    ];
    if (exercise['hold'] > 0) {
      phases.add({'name': 'Retenez', 'duration': exercise['hold']});
    }
    phases.add({'name': 'Expirez', 'duration': exercise['exhale']});
    if (exercise['holdAfter'] > 0) {
      phases.add({'name': 'Retenez', 'duration': exercise['holdAfter']});
    }

    int phaseIndex = 0;

    _breathTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _currentPhase = phases[phaseIndex]['name'] as String;
      });

      phaseIndex++;
      if (phaseIndex >= phases.length) {
        phaseIndex = 0;
        setState(() {
          _cycleCount++;
        });
      }
    });
  }

  void _stopBreathing() {
    setState(() {
      _isRunning = false;
    });
    _breathTimer?.cancel();
    _controller.stop();
    _controller.reset();
  }

  @override
  Widget build(BuildContext context) {
    final exercise = _exercises[_selectedExercise];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Respiration guidée'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Sélecteur d'exercice
            SizedBox(
              height: 60,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _exercises.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedExercise = index;
                        if (_isRunning) {
                          _stopBreathing();
                        }
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedExercise == index
                            ? (_exercises[index]['color'] as Color).withOpacity(0.3)
                            : const Color(0xFF2A4A4A),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _selectedExercise == index
                              ? _exercises[index]['color'] as Color
                              : Colors.transparent,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _exercises[index]['name'] as String,
                          style: TextStyle(
                            color: _selectedExercise == index
                                ? Colors.white
                                : Colors.grey[400],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Description
            Text(
              exercise['description'] as String,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),

            // Visualisation de la respiration
            Stack(
              alignment: Alignment.center,
              children: [
                // Cercles concentriques
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (exercise['color'] as Color).withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Transform.scale(
                          scale: _scaleAnimation.value,
                          child: Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: (exercise['color'] as Color).withOpacity(0.3),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Texte central
                Column(
                  children: [
                    Text(
                      _currentPhase,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cycle $_cycleCount',
                      style: TextStyle(
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 40),

            // Instructions
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildBreathStat('Inspirez', exercise['inhale'], Colors.green),
                  if (exercise['hold'] > 0)
                    _buildBreathStat('Retenez', exercise['hold'], Colors.orange),
                  _buildBreathStat('Expirez', exercise['exhale'], Colors.blue),
                  if (exercise['holdAfter'] > 0)
                    _buildBreathStat('Retenez', exercise['holdAfter'], Colors.orange),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Contrôles
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  onPressed: _isRunning ? _stopBreathing : _startBreathing,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: exercise['color'] as Color,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: Text(
                    _isRunning ? 'Arrêter' : 'Commencer',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreathStat(String label, int seconds, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Text(
            seconds.toString(),
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

// 6. Journal de gratitude
class GratitudeJournalScreen extends StatefulWidget {
  const GratitudeJournalScreen({Key? key}) : super(key: key);

  @override
  State<GratitudeJournalScreen> createState() => _GratitudeJournalScreenState();
}

class _GratitudeJournalScreenState extends State<GratitudeJournalScreen> {
  final TextEditingController _entryController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Journal de gratitude'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          // En-tête inspirant
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.pink.withOpacity(0.3),
                  const Color(0xFF2A4A4A),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.favorite,
                  color: Colors.pink,
                  size: 50,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pourquoi être reconnaissant aujourd\'hui ?',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _entryController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Écrivez 3 choses pour lesquelles vous êtes reconnaissant...',
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _entryController.text.isEmpty ? null : () async {
                      await UserManager.instance.addGratitudeEntry(_entryController.text);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gratitude enregistrée !'), backgroundColor: Colors.green));
                      _entryController.clear();
                      setState(() {});
                      context.read<AppProvider>().refresh();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.pink,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text('Enregistrer'),
                  ),
                ),
              ],
            ),
          ),

          // Liste des entrées
          Expanded(
            child: (UserManager.instance.currentUser?.gratitudeEntries ?? []).isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 80, color: Colors.grey[600]),
                  const SizedBox(height: 16),
                  Text('Aucune entrée pour le moment', style: TextStyle(color: Colors.grey[400])),
                  const SizedBox(height: 8),
                  Text('Commencez à noter vos gratitudes', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: UserManager.instance.currentUser?.gratitudeEntries.length ?? 0,
              itemBuilder: (context, index) {
                final entry = UserManager.instance.currentUser!.gratitudeEntries[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xFF2A4A4A), borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.favorite, color: Colors.pink, size: 16),
                        const SizedBox(width: 8),
                        Text(_formatDate(DateTime.parse(entry['date'])), style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                      ]),
                      const SizedBox(height: 12),
                      Text(entry['text'], style: const TextStyle(color: Colors.white, fontSize: 16)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date).inDays;

    if (difference == 0) return 'Aujourd\'hui';
    if (difference == 1) return 'Hier';
    return 'Le ${date.day}/${date.month}/${date.year}';
  }
}

// 7. Rappels intelligents
class SmartRemindersScreen extends StatefulWidget {
  const SmartRemindersScreen({Key? key}) : super(key: key);

  @override
  State<SmartRemindersScreen> createState() => _SmartRemindersScreenState();
}

class _SmartRemindersScreenState extends State<SmartRemindersScreen> {
  final List<Map<String, dynamic>> _reminders = [
    {
      'type': 'Méditation',
      'time': '08:00',
      'message': 'Commencez la journée par 10 minutes de méditation',
      'enabled': true,
      'icon': Icons.self_improvement,
      'color': Colors.purple,
      'frequency': 'Tous les jours',
    },
    {
      'type': 'Eau',
      'time': '10:30',
      'message': 'Pensez à boire un verre d\'eau',
      'enabled': true,
      'icon': Icons.water_drop,
      'color': Colors.blue,
      'frequency': 'Toutes les 2 heures',
    },
    {
      'type': 'Exercice',
      'time': '18:00',
      'message': 'C\'est l\'heure de votre séance de sport',
      'enabled': false,
      'icon': Icons.fitness_center,
      'color': Colors.green,
      'frequency': 'Lun, Mer, Ven',
    },
    {
      'type': 'Gratitude',
      'time': '20:00',
      'message': 'Notez 3 choses pour lesquelles vous êtes reconnaissant',
      'enabled': true,
      'icon': Icons.favorite,
      'color': Colors.pink,
      'frequency': 'Tous les jours',
    },
  ];

  final List<String> _reminderTypes = [
    'Méditation',
    'Eau',
    'Exercice',
    'Sommeil',
    'Respiration',
    'Gratitude',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rappels intelligents'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _showAddReminderDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Analyse des habitudes
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.orange.withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Moments optimaux',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildInsightItem('Méditation', '08:00', Icons.self_improvement, Colors.purple),
                      _buildInsightItem('Eau', '10:30', Icons.water_drop, Colors.blue),
                      _buildInsightItem('Exercice', '18:00', Icons.fitness_center, Colors.green),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Basé sur votre routine',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Liste des rappels
            const Text(
              'Vos rappels',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            ..._reminders.map((reminder) => _buildReminderCard(reminder)),

            // Suggestions intelligentes
            const SizedBox(height: 24),
            const Text(
              'Suggestions intelligentes',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildSuggestionCard(
              'Méditation du soir',
              'Vous méditez souvent le soir',
              Icons.nights_stay,
              Colors.purple,
            ),
            _buildSuggestionCard(
              'Rappel d\'hydratation',
              'Vous oubliez parfois de boire l\'après-midi',
              Icons.water,
              Colors.blue,
            ),
            _buildSuggestionCard(
              'Exercice matinal',
              'Vous êtes plus actif le matin',
              Icons.wb_sunny,
              Colors.orange,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInsightItem(String label, String time, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          time,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildReminderCard(Map<String, dynamic> reminder) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (reminder['color'] as Color).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  reminder['icon'] as IconData,
                  color: reminder['color'] as Color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          reminder['type'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          reminder['time'] as String,
                          style: TextStyle(
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reminder['message'] as String,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reminder['frequency'] as String,
                      style: TextStyle(
                        color: (reminder['color'] as Color).withOpacity(0.7),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: reminder['enabled'] as bool,
                onChanged: (value) {
                  setState(() {
                    reminder['enabled'] = value;
                  });
                },
                activeColor: reminder['color'] as Color,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionCard(String title, String description, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A).withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$title ajouté aux rappels'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text(
              'Ajouter',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddReminderDialog() {
    String selectedType = _reminderTypes.first;
    TimeOfDay selectedTime = TimeOfDay.now();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF2A2A2A),
            title: const Text(
              'Nouveau rappel',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedType,
                  items: _reminderTypes.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(type, style: const TextStyle(color: Colors.white)),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      selectedType = value!;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: 'Type de rappel',
                    labelStyle: TextStyle(color: Colors.grey),
                  ),
                  dropdownColor: const Color(0xFF2A4A4A),
                ),
                const SizedBox(height: 16),
                ListTile(
                  title: const Text(
                    'Heure du rappel',
                    style: TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    selectedTime.format(context),
                    style: const TextStyle(color: Colors.grey),
                  ),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: selectedTime,
                    );
                    if (time != null) {
                      setState(() {
                        selectedTime = time;
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Rappel ajouté avec succès'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text(
                  'Ajouter',
                  style: TextStyle(color: Color(0xFF4DD0C8)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// 8. Communauté
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({Key? key}) : super(key: key);

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Communauté'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Tabs
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _buildTab('Défis', 0),
                _buildTab('Classement', 1),
                _buildTab('Partages', 2),
              ],
            ),
          ),

          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildChallengesTab(),
                _buildLeaderboardTab(),
                _buildSharesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String title, int index) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTab = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? const Color(0xFF4DD0C8) : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? const Color(0xFF4DD0C8) : Colors.grey,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChallengesTab() {
    final List<Map<String, dynamic>> challenges = [
      {
        'title': 'Défi méditation',
        'participants': 234,
        'daysLeft': 3,
        'progress': 0.7,
        'color': Colors.purple,
      },
      {
        'title': 'Marche quotidienne',
        'participants': 567,
        'daysLeft': 5,
        'progress': 0.4,
        'color': Colors.green,
      },
      {
        'title': 'Hydratation',
        'participants': 189,
        'daysLeft': 2,
        'progress': 0.9,
        'color': Colors.blue,
      },
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (context, index) {
        final challenge = challenges[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                (challenge['color'] as Color).withOpacity(0.3),
                const Color(0xFF2A4A4A),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          challenge['title'],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.people, color: Colors.grey, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${challenge['participants']} participants',
                              style: TextStyle(color: Colors.grey[400]),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.timer, color: Colors.grey, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${challenge['daysLeft']} jours restants',
                              style: TextStyle(color: Colors.grey[400]),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: (challenge['color'] as Color).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${(challenge['progress'] * 100).toInt()}%',
                      style: TextStyle(
                        color: challenge['color'] as Color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: challenge['progress'],
                backgroundColor: Colors.grey[800],
                color: challenge['color'] as Color,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Inscrit au défi ${challenge['title']}'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: challenge['color'] as Color,
                  ),
                  child: const Text('Rejoindre le défi'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLeaderboardTab() {
    final List<Map<String, dynamic>> leaders = [
      {
        'name': 'Robinson Moncharmont',
        'points': 2450,
        'avatar': 'SM',
        'color': Colors.amber,
        'rank': 1,
      },
      {
        'name': 'Mae Gardette',
        'points': 2120,
        'avatar': 'TD',
        'color': Colors.grey,
        'rank': 2,
      },
      {
        'name': 'Joris Enjalric',
        'points': 1980,
        'avatar': 'ML',
        'color': Colors.brown,
        'rank': 3,
      },
      {
        'name': 'Fatih Arkman',
        'points': 1850,
        'avatar': 'LP',
        'color': Colors.blue,
        'rank': 4,
      },
      {
        'name': 'Maxence Decombe',
        'points': 1720,
        'avatar': 'EB',
        'color': Colors.pink,
        'rank': 5,
      },
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: leaders.length,
      itemBuilder: (context, index) {
        final leader = leaders[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF2A4A4A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                child: Text(
                  '#${leader['rank']}',
                  style: TextStyle(
                    color: leader['rank'] == 1 ? Colors.amber : Colors.grey,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              CircleAvatar(
                backgroundColor: (leader['color'] as Color).withOpacity(0.2),
                child: Text(
                  leader['avatar'],
                  style: TextStyle(
                    color: leader['color'] as Color,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leader['name'],
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${leader['points']} points',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (leader['rank'] == 1)
                const Icon(Icons.emoji_events, color: Colors.amber),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSharesTab() {
    final List<Map<String, dynamic>> shares = [
      {
        'user': 'Robinson',
        'avatar': 'S',
        'time': '2h',
        'content': 'Trop facil',
        'likes': 45,
        'comments': 12,
      },
      {
        'user': 'Mae',
        'avatar': 'T',
        'time': '5h',
        'content': 'Trop nul Pierre Laforet',
        'likes': 32,
        'comments': 8,
      },
      {
        'user': 'Fatih',
        'avatar': 'M',
        'time': '1j',
        'content': 'A bientot',
        'likes': 67,
        'comments': 23,
      },
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: shares.length,
      itemBuilder: (context, index) {
        final share = shares[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF2A4A4A),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xFF4DD0C8).withOpacity(0.2),
                    child: Text(
                      share['avatar'],
                      style: const TextStyle(color: Color(0xFF4DD0C8)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          share['user'],
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Il y a ${share['time']}',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                share['content'],
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  IconButton(
                    onPressed: () {},
                    icon: Icon(Icons.favorite_border, color: Colors.grey[400], size: 20),
                  ),
                  Text(
                    share['likes'].toString(),
                    style: TextStyle(color: Colors.grey[400]),
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    onPressed: () {},
                    icon: Icon(Icons.comment, color: Colors.grey[400], size: 20),
                  ),
                  Text(
                    share['comments'].toString(),
                    style: TextStyle(color: Colors.grey[400]),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

// ==================== CLASSES EXISTANTES CONSERVÉES ====================

// Écran de calendrier
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendrier'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Septembre 2024',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: 35,
                    itemBuilder: (context, index) {
                      final day = index + 1;
                      final isToday = day == 15;

                      return Container(
                        decoration: BoxDecoration(
                          color: isToday ? const Color(0xFF4DD0C8) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey[800]!,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            day.toString(),
                            style: TextStyle(
                              color: isToday ? Colors.white : Colors.grey[400],
                              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Événements du jour',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildEventItem(context, 'Méditation matinale', '08:00', Icons.self_improvement, Colors.purple),
                  _buildEventItem(context, 'Séance de sport', '10:00', Icons.fitness_center, Colors.red),
                  _buildEventItem(context, 'Suivi nutrition', '12:30', Icons.restaurant_menu, Colors.green),
                  _buildEventItem(context, 'Heure du coucher', '22:00', Icons.bedtime, Colors.blue),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventItem(BuildContext context, String title, String time, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  time,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Rappel pour $title à $time'),
                  backgroundColor: const Color(0xFF4DD0C8),
                ),
              );
            },
            icon: const Icon(Icons.notifications, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

// Écran de statistiques
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  String _selectedPeriod = 'Semaine';
  final List<String> _periods = ['Jour', 'Semaine', 'Mois', 'Année'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sélecteur de période
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _periods.map((period) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(period),
                      selected: _selectedPeriod == period,
                      onSelected: (selected) {
                        setState(() {
                          _selectedPeriod = period;
                        });
                      },
                      selectedColor: const Color(0xFF4DD0C8),
                      labelStyle: TextStyle(
                        color: _selectedPeriod == period ? Colors.white : Colors.grey[400],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),

            // Score de bien-être
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Score de bien-être',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  CircularPercentIndicator(
                    radius: 80,
                    lineWidth: 12,
                    percent: 0.82,
                    center: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '82%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Excellent',
                          style: TextStyle(
                            color: Colors.green,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    progressColor: const Color(0xFF4DD0C8),
                    backgroundColor: Colors.grey[800]!,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('0', 'Sommeil', Icons.bedtime, Colors.blue),
                      _buildStatItem('0', 'Pas', Icons.directions_walk, Colors.green),
                      _buildStatItem('0', 'Méditation', Icons.self_improvement, Colors.purple),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Graphique de progression
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Progression hebdomadaire',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 200,
                    child: _buildMockChart(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Tendances
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tendances',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTrendItem('Sommeil', '+0.5h', true),
                  _buildTrendItem('Méditation', '+10min', true),
                  _buildTrendItem('Stress', '-15%', true),
                  _buildTrendItem('Énergie', '+20%', true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String value, String label, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildMockChart() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[700]!),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.show_chart,
              size: 60,
              color: Colors.grey[600],
            ),
            const SizedBox(height: 12),
            const Text(
              'Graphique de progression',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              'Semaine du 15 au 21 Sept',
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrendItem(String label, String change, bool isPositive) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
              ),
            ),
          ),
          Row(
            children: [
              Icon(
                isPositive ? Icons.arrow_upward : Icons.arrow_downward,
                color: isPositive ? Colors.green : Colors.red,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                change,
                style: TextStyle(
                  color: isPositive ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Écran de méditation
class MeditationScreen extends StatefulWidget {
  const MeditationScreen({Key? key}) : super(key: key);

  @override
  State<MeditationScreen> createState() => _MeditationScreenState();
}

class _MeditationScreenState extends State<MeditationScreen> {
  final List<Map<String, dynamic>> _meditationCategories = [
    {
      'title': 'Pour débutants',
      'description': 'Sessions courtes ',
      'icon': Icons.favorite,
      'color': Colors.pink,
      'sessions': 12,
    },
    {
      'title': 'Stress & Anxiété',
      'description': 'Réduction du stress',
      'icon': Icons.air,
      'color': Colors.blue,
      'sessions': 8,
    },
    {
      'title': 'Sommeil',
      'description': 'Pour mieux dormir',
      'icon': Icons.bedtime,
      'color': Colors.purple,
      'sessions': 6,
    },
    {
      'title': 'Concentration',
      'description': 'Améliorer la focus',
      'icon': Icons.lightbulb,
      'color': Colors.orange,
      'sessions': 10,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Méditation'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête avec session du jour
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF4DD0C8).withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Session du jour',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Respiration consciente',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '10 minutes • Niveau débutant',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const MeditationTimerScreen(
                                  title: 'Respiration consciente',
                                  duration: '10 min',
                                  color: Colors.blue,
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4DD0C8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow),
                              SizedBox(width: 8),
                              Text('Commencer'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.self_improvement,
                    size: 80,
                    color: Color(0xFF4DD0C8),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Catégories
            const Text(
              'Catégories',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemCount: _meditationCategories.length,
              itemBuilder: (context, index) {
                final category = _meditationCategories[index];
                return _buildCategoryCard(category);
              },
            ),

            const SizedBox(height: 24),

            // Sessions récentes
            const Text(
              'Sessions récentes',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _buildSessionItem('Méditation guidée', '15 min', 'Hier', 0.8),
            _buildSessionItem('Scan corporel', '20 min', 'Il y a 2 jours', 0.6),
            _buildSessionItem('Respiration', '10 min', 'Il y a 3 jours', 0.9),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard(Map<String, dynamic> category) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MeditationCategoryScreen(category: category),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2A4A4A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (category['color'] as Color).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  category['icon'] as IconData,
                  color: category['color'] as Color,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category['title'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    category['description'] as String,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${category['sessions']} sessions',
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionItem(String title, String duration, String date, double progress) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF4DD0C8).withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Color(0xFF4DD0C8), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      duration,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '•',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      date,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey[800],
                  color: const Color(0xFF4DD0C8),
                  minHeight: 4,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MeditationTimerScreen(
                    title: title,
                    duration: duration,
                    color: const Color(0xFF4DD0C8),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.replay, color: Color(0xFF4DD0C8)),
          ),
        ],
      ),
    );
  }
}

// Écran de catégorie de méditation
class MeditationCategoryScreen extends StatelessWidget {
  final Map<String, dynamic> category;

  const MeditationCategoryScreen({Key? key, required this.category}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final sessions = [
      {'title': 'Introduction', 'duration': '5 min', 'locked': false},
      {'title': 'Respiration de base', 'duration': '10 min', 'locked': false},
      {'title': 'Méditation guidée', 'duration': '15 min', 'locked': false},
      {'title': 'Session avancée', 'duration': '20 min', 'locked': true},
      {'title': 'Session complète', 'duration': '30 min', 'locked': true},
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(category['title'] as String),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // En-tête de la catégorie
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    (category['color'] as Color).withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    category['icon'] as IconData,
                    size: 60,
                    color: category['color'] as Color,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    category['title'] as String,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    category['description'] as String,
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${category['sessions']} sessions disponibles',
                    style: TextStyle(
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Liste des sessions
            const Text(
              'Sessions',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            ...sessions.map((session) {
              return _buildSessionCard(context, session);
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionCard(BuildContext context, Map<String, dynamic> session) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: session['locked'] as bool
              ? null
              : () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => MeditationTimerScreen(
                  title: session['title'] as String,
                  duration: session['duration'] as String,
                  color: category['color'] as Color,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: session['locked'] as bool ? Colors.grey[800]! : Colors.grey[700]!,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (category['color'] as Color).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    session['locked'] as bool ? Icons.lock : Icons.play_arrow,
                    color: category['color'] as Color,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session['title'] as String,
                        style: TextStyle(
                          color: session['locked'] as bool ? Colors.grey[600] : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        session['duration'] as String,
                        style: TextStyle(
                          color: session['locked'] as bool ? Colors.grey[600] : Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
                if (session['locked'] as bool)
                  const Icon(Icons.lock, color: Colors.grey)
                else
                  const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Timer de méditation
class MeditationTimerScreen extends StatefulWidget {
  final String title;
  final String duration;
  final Color color;

  const MeditationTimerScreen({
    Key? key,
    required this.title,
    required this.duration,
    required this.color,
  }) : super(key: key);

  @override
  State<MeditationTimerScreen> createState() => _MeditationTimerScreenState();
}

class _MeditationTimerScreenState extends State<MeditationTimerScreen> {
  Timer? _timer;
  late Duration _totalDuration;
  late Duration _remainingTime;
  bool _isRunning = false;
  bool _isCompleted = false;

  @override
  void initState() {
    super.initState();
    final minutes = int.tryParse(widget.duration.split(' ')[0]) ?? 10;
    _totalDuration = Duration(minutes: minutes);
    _remainingTime = _totalDuration;
  }


  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    setState(() {
      _isRunning = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingTime.inSeconds > 0) {
          _remainingTime = _remainingTime - const Duration(seconds: 1);
        } else {
          _timer?.cancel(); //
          _isRunning = false;
          _isCompleted = true;
          _showCompletionDialog();
        }
      });
    });
  }

  void _pauseTimer() {
    setState(() {
      _isRunning = false;
    });
    _timer?.cancel();
  }

  void _resetTimer() {
    setState(() {
      _isRunning = false;
      _remainingTime = _totalDuration;
    });
    _timer?.cancel();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Session terminée !',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.celebration, size: 60, color: Color(0xFF4DD0C8)),
            const SizedBox(height: 16),
            Text(
              'Vous avez complété "${widget.title}"',
              style: TextStyle(color: Colors.grey[300]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Durée : ${widget.duration}',
              style: TextStyle(color: Colors.grey[400]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              'Retour',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  double get _progress {
    if (_totalDuration.inSeconds == 0) return 0;
    return 1 - (_remainingTime.inSeconds / _totalDuration.inSeconds);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Titre
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                widget.duration,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(height: 40),

              // Timer circulaire
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 250,
                    height: 250,
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 10,
                      backgroundColor: Colors.grey[800],
                      valueColor: AlwaysStoppedAnimation<Color>(widget.color),
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        _formatDuration(_remainingTime),
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isCompleted ? 'Terminé' : 'En cours',
                        style: TextStyle(
                          color: _isCompleted ? Colors.green : Colors.grey[400],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 40),

              // Contrôles
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_remainingTime < _totalDuration && !_isRunning)
                    IconButton(
                      onPressed: _resetTimer,
                      icon: const Icon(Icons.replay, size: 30),
                      color: Colors.white,
                    ),
                  const SizedBox(width: 20),
                  ElevatedButton.icon(
                    onPressed: _isCompleted ? null : (_isRunning ? _pauseTimer : _startTimer),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.color,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    icon: Icon(
                      _isRunning ? Icons.pause : Icons.play_arrow,
                      size: 24,
                    ),
                    label: Text(
                      _isRunning ? 'Pause' : 'Démarrer',
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Boutons supplémentaires
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Son d\'ambiance activé'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(Icons.volume_up, color: Colors.grey),
                  ),
                  IconButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Guide vocal activé'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                    icon: const Icon(Icons.mic, color: Colors.grey),
                  ),
                  IconButton(
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: const Color(0xFF2A2A2A),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                        builder: (context) => Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Instructions',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                '• Asseyez-vous confortablement\n• Fermez les yeux\n• Concentrez-vous sur votre respiration\n• Laissez les pensées passer sans jugement',
                                style: TextStyle(
                                  color: Colors.grey[300],
                                  fontSize: 16,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4DD0C8),
                                  minimumSize: const Size(double.infinity, 50),
                                ),
                                child: const Text('Compris'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.info, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Écran de nutrition
class NutritionScreen extends StatefulWidget {
  const NutritionScreen({Key? key}) : super(key: key);

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final List<Map<String, dynamic>> _meals = [
    {
      'time': '08:00',
      'name': 'Petit-déjeuner',
      'items': ['Œufs brouillés', 'Pain complet', 'Fruits'],
      'calories': 450,
    },
    {
      'time': '12:30',
      'name': 'Déjeuner',
      'items': ['Poulet grillé', 'Riz complet', 'Légumes'],
      'calories': 650,
    },
    {
      'time': '19:00',
      'name': 'Dîner',
      'items': ['Poisson', 'Quinoa', 'Salade'],
      'calories': 550,
    },
  ];

  int _waterGlasses = 6;
  final int _waterGoal = 8;

  @override
  Widget build(BuildContext context) {
    final totalCalories = _meals.fold(0, (sum, meal) => sum + (meal['calories'] as int));
    final goalCalories = 2000;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _addMeal,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Résumé nutritionnel
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Aujourd\'hui',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNutritionCircle('Calories', '$totalCalories', 'kcal', Colors.orange),
                      _buildNutritionCircle('Protéines', '75', 'g', Colors.blue),
                      _buildNutritionCircle('Glucides', '200', 'g', Colors.green),
                      _buildNutritionCircle('Lipides', '50', 'g', Colors.red),
                    ],
                  ),
                  const SizedBox(height: 20),
                  LinearProgressIndicator(
                    value: totalCalories / goalCalories,
                    backgroundColor: Colors.grey[800],
                    color: const Color(0xFF4DD0C8),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$totalCalories / $goalCalories kcal',
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        '${((totalCalories / goalCalories) * 100).toInt()}%',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Hydratation
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hydratation',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Verres d\'eau',
                        style: TextStyle(color: Colors.white),
                      ),
                      Text(
                        '$_waterGlasses/$_waterGoal',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _waterGlasses / _waterGoal,
                    backgroundColor: Colors.grey[800],
                    color: Colors.blue,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: List.generate(_waterGoal, (index) {
                      final isFilled = index < _waterGlasses;
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _waterGlasses = index + 1;
                          });
                        },
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: isFilled ? Colors.blue.withOpacity(0.3) : Colors.grey[800],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isFilled ? Colors.blue : Colors.grey[700]!,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '250ml',
                              style: TextStyle(
                                fontSize: 10,
                                color: isFilled ? Colors.white : Colors.grey[500],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        if (_waterGlasses < _waterGoal) {
                          _waterGlasses++;
                        }
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text('Ajouter un verre d\'eau'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Repas de la journée
            Column(
              children: _meals.map((meal) {
                return _buildMealCard(meal);
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionCircle(String label, String value, String unit, Color color) {
    return Column(
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
        Text(
          unit,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Widget _buildMealCard(Map<String, dynamic> meal) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${meal['time']} • ${meal['name']}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                '${meal['calories']} kcal',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...(meal['items'] as List<String>).map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF4DD0C8),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    item,
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            );
          }).toList(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                onPressed: () {
                  _editMeal(meal);
                },
                icon: const Icon(Icons.edit, color: Colors.grey, size: 20),
              ),
              IconButton(
                onPressed: () {
                  _deleteMeal(meal);
                },
                icon: const Icon(Icons.delete, color: Colors.grey, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _addMeal() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Ajouter un repas',
          style: TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Nom du repas',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Heure',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Calories',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Repas ajouté'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text(
              'Ajouter',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }

  void _editMeal(Map<String, dynamic> meal) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Modification de ${meal['name']}'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _deleteMeal(Map<String, dynamic> meal) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Supprimer le repas',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Voulez-vous vraiment supprimer ${meal['name']} ?',
          style: TextStyle(color: Colors.grey[400]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${meal['name']} supprimé'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}

// Écran de sommeil
class SleepScreen extends StatefulWidget {
  const SleepScreen({Key? key}) : super(key: key);

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> {
  final List<Map<String, dynamic>> _sleepData = [
    {'day': 'Lun', 'hours': 7.5, 'quality': 85},
    {'day': 'Mar', 'hours': 8.0, 'quality': 90},
    {'day': 'Mer', 'hours': 6.5, 'quality': 70},
    {'day': 'Jeu', 'hours': 7.0, 'quality': 75},
    {'day': 'Ven', 'hours': 8.5, 'quality': 95},
    {'day': 'Sam', 'hours': 9.0, 'quality': 100},
    {'day': 'Dim', 'hours': 7.5, 'quality': 85},
  ];

  double _bedtimeHour = 22.5;
  double _waketimeHour = 6.5;
  bool _sleepReminder = true;

  @override
  Widget build(BuildContext context) {
    final avgHours = _sleepData.map((d) => d['hours']).reduce((a, b) => a + b) / _sleepData.length;
    final avgQuality = _sleepData.map((d) => d['quality']).reduce((a, b) => a + b) / _sleepData.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sommeil'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Score de sommeil
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.blue.withOpacity(0.3),
                    Colors.purple.withOpacity(0.3),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Score de sommeil',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${avgQuality.toInt()}/100',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          _getSleepRating(avgQuality),
                          style: TextStyle(
                            color: _getSleepColor(avgQuality),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _buildSleepStat('${avgHours.toStringAsFixed(1)}h', 'Moyenne'),
                            const SizedBox(width: 20),
                            _buildSleepStat('7.5h', 'Hier'),
                            const SizedBox(width: 20),
                            _buildSleepStat('8h', 'Objectif'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  CircularPercentIndicator(
                    radius: 60,
                    lineWidth: 10,
                    percent: avgQuality / 100,
                    center: Text(
                      '${avgQuality.toInt()}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    progressColor: _getSleepColor(avgQuality),
                    backgroundColor: Colors.grey[800]!,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Graphique du sommeil
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cette semaine',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 150,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: _sleepData.map((data) {
                        return _buildSleepBar(data);
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: _sleepData.map((data) {
                      return Text(
                        data['day'],
                        style: TextStyle(color: Colors.grey[400]),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Heures de sommeil
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Heures de sommeil',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        children: [
                          const Text(
                            'Coucher',
                            style: TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatHour(_bedtimeHour),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const Icon(Icons.arrow_forward, color: Colors.grey),
                      Column(
                        children: [
                          const Text(
                            'Réveil',
                            style: TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatHour(_waketimeHour),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Slider(
                    value: _bedtimeHour,
                    min: 20,
                    max: 24,
                    divisions: 16,
                    label: _formatHour(_bedtimeHour),
                    onChanged: (value) {
                      setState(() {
                        _bedtimeHour = value;
                      });
                    },
                    activeColor: const Color(0xFF4DD0C8),
                  ),
                  Slider(
                    value: _waketimeHour,
                    min: 4,
                    max: 10,
                    divisions: 24,
                    label: _formatHour(_waketimeHour),
                    onChanged: (value) {
                      setState(() {
                        _waketimeHour = value;
                      });
                    },
                    activeColor: const Color(0xFF4DD0C8),
                  ),
                  const SizedBox(height: 20),
                  SwitchListTile(
                    title: const Text(
                      'Rappel de coucher',
                      style: TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      'Notification à ${_formatHour(_bedtimeHour - 0.5)}',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                    value: _sleepReminder,
                    onChanged: (value) {
                      setState(() {
                        _sleepReminder = value;
                      });
                    },
                    activeColor: const Color(0xFF4DD0C8),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Conseils
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Conseils pour mieux dormir',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSleepTip(
                    'Évitez les écrans',
                    'Pas d\'écrans 1h avant le coucher',
                    Icons.phone_disabled,
                  ),
                  _buildSleepTip(
                    'Température idéale',
                    'Maintenez 18-20°C dans la chambre',
                    Icons.thermostat,
                  ),
                  _buildSleepTip(
                    'Routine régulière',
                    'Même heure de coucher chaque jour',
                    Icons.schedule,
                  ),
                  _buildSleepTip(
                    'Caféine limitée',
                    'Pas de café après 16h',
                    Icons.coffee,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSleepStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildSleepBar(Map<String, dynamic> data) {
    final height = (data['hours']! as double) * 15;
    final quality = data['quality']! as int;

    return Column(
      children: [
        Container(
          width: 30,
          height: height,
          decoration: BoxDecoration(
            color: _getSleepColor(quality as double),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Text(
              data['hours'].toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          data['day'],
          style: TextStyle(color: Colors.grey[400]),
        ),
      ],
    );
  }

  Widget _buildSleepTip(String title, String description, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4DD0C8)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Conseil "$title" ajouté aux favoris'),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
            icon: const Icon(Icons.star_border, color: Colors.grey, size: 20),
          ),
        ],
      ),
    );
  }

  String _formatHour(double hour) {
    final hours = hour.floor();
    final minutes = ((hour - hours) * 60).round();
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  }

  Color _getSleepColor(double quality) {
    if (quality >= 90) return Colors.green;
    if (quality >= 70) return Colors.blue;
    if (quality >= 50) return Colors.orange;
    return Colors.red;
  }

  String _getSleepRating(double quality) {
    if (quality >= 90) return 'Excellent';
    if (quality >= 70) return 'Bon';
    if (quality >= 50) return 'Moyen';
    return 'À améliorer';
  }
}

// Écran de profil
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final List<Map<String, dynamic>> _badges = [
    {'icon': Icons.emoji_events, 'color': Colors.amber, 'title': 'Débutant', 'earned': true},
    {'icon': Icons.star, 'color': Colors.blue, 'title': 'Régulier', 'earned': true},
    {'icon': Icons.directions_run, 'color': Colors.green, 'title': 'Actif', 'earned': true},
    {'icon': Icons.self_improvement, 'color': Colors.purple, 'title': 'Zen', 'earned': false},
    {'icon': Icons.nights_stay, 'color': Colors.deepPurple, 'title': 'Dormeur', 'earned': false},
    {'icon': Icons.fitness_center, 'color': Colors.red, 'title': 'Sportif', 'earned': false},
  ];

  int _streakDays = 42;
  int _totalPoints = 2290;
  int _totalBadges = 3;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // En-tête du profil
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF4DD0C8).withOpacity(0.3),
                      const Color(0xFF2A4A4A),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: Colors.grey[700],
                      child: const Icon(Icons.person, size: 80, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '$userName',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Content de faire du sport',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildProfileStat('$_streakDays', 'Jours\nconsécutifs', Icons.local_fire_department),
                        _buildProfileStat('$_totalBadges', 'Badges', Icons.emoji_events),
                        _buildProfileStat('$_totalPoints', 'Points', Icons.star),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const EditProfileScreen(),
                      ),
                    );
                  },
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4DD0C8),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit, size: 20, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Badges
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Badges',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: _badges.length,
                  itemBuilder: (context, index) {
                    final badge = _badges[index];
                    return _buildBadgeCard(badge);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Menu du profil
          Column(
            children: [
              _buildMenuItem(
                Icons.person_outline,
                'Modifier le profil',
                    () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EditProfileScreen(),
                    ),
                  );
                },
              ),
              _buildMenuItem(
                Icons.settings_outlined,
                'Paramètres',
                    () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SettingsScreen(),
                    ),
                  );
                },
              ),
              _buildMenuItem(
                Icons.help_outline,
                'Aide et support',
                    () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const HelpScreen(),
                    ),
                  );
                },
              ),
              _buildMenuItem(
                Icons.info_outline,
                'À propos',
                    () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AboutScreen(),
                    ),
                  );
                },
              ),
              _buildMenuItem(
                Icons.exit_to_app,
                'Déconnexion',
                    () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      backgroundColor: const Color(0xFF2A2A2A),
                      title: const Text(
                        'Déconnexion',
                        style: TextStyle(color: Colors.white),
                      ),
                      content: const Text(
                        'Êtes-vous sûr de vouloir vous déconnecter ?',
                        style: TextStyle(color: Colors.grey),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Annuler'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const SignUpScreen(),
                              ),
                                  (route) => false,
                            );
                          },
                          child: const Text(
                            'Déconnexion',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                },
                isLogout: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStat(String value, String label, IconData icon) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF4DD0C8).withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF4DD0C8), size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildBadgeCard(Map<String, dynamic> badge) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: badge['earned'] as bool
                ? (badge['color'] as Color).withOpacity(0.2)
                : Colors.grey[800],
            shape: BoxShape.circle,
            border: Border.all(
              color: badge['earned'] as bool ? badge['color'] as Color : Colors.grey[700]!,
            ),
          ),
          child: Icon(
            badge['icon'] as IconData,
            color: badge['earned'] as bool ? badge['color'] as Color : Colors.grey[600],
            size: 30,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          badge['title'] as String,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: badge['earned'] as bool ? Colors.white : Colors.grey[600],
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem(IconData icon, String title, VoidCallback onTap, {bool isLogout = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: isLogout ? Colors.red : const Color(0xFF4DD0C8),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isLogout ? Colors.red : Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Écran d'édition de profil
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({Key? key}) : super(key: key);

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController(text: '$userName');
  final _emailController = TextEditingController(text: '$userEmail');
  final _heightController = TextEditingController(text: '180');
  final _weightController = TextEditingController(text: '75');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Modifier le profil'),
        actions: [
          TextButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Profil mis à jour'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text(
              'Enregistrer',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Photo de profil
              Stack(
                children: [
                  const CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.grey,
                    child: Icon(Icons.person, size: 80, color: Colors.white),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Color(0xFF4DD0C8),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt, size: 20, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Informations de base
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nom',
                  labelStyle: TextStyle(color: Colors.grey),
                  prefixIcon: Icon(Icons.person, color: Color(0xFF4DD0C8)),
                ),
                style: const TextStyle(color: Colors.white),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez entrer votre nom';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  labelStyle: TextStyle(color: Colors.grey),
                  prefixIcon: Icon(Icons.email, color: Color(0xFF4DD0C8)),
                ),
                style: const TextStyle(color: Colors.white),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez entrer votre email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Bio',
                  labelStyle: TextStyle(color: Colors.grey),
                  prefixIcon: Icon(Icons.info, color: Color(0xFF4DD0C8)),
                ),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 32),

              // Informations de santé
              const Text(
                'Informations de santé',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _heightController,
                      decoration: const InputDecoration(
                        labelText: 'Taille (cm)',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: const TextStyle(color: Colors.white),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _weightController,
                      decoration: const InputDecoration(
                        labelText: 'Poids (kg)',
                        labelStyle: TextStyle(color: Colors.grey),
                      ),
                      style: const TextStyle(color: Colors.white),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Objectifs
              const Text(
                'Objectifs quotidiens',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              _buildGoalSetting('Sommeil', '8', 'heures'),
              _buildGoalSetting('Méditation', '15', 'minutes'),
              _buildGoalSetting('Activité', '60', 'minutes'),
              _buildGoalSetting('Eau', '8', 'verres'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoalSetting(String title, String defaultValue, String unit) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white),
          ),
          Row(
            children: [
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.remove, color: Colors.grey, size: 20),
              ),
              Container(
                width: 60,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    defaultValue,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
              IconButton(
                onPressed: () {},
                icon: const Icon(Icons.add, color: Colors.grey, size: 20),
              ),
              Text(
                unit,
                style: TextStyle(color: Colors.grey[400]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Écran des notifications
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  Widget build(BuildContext context) {
    final notifications = UserManager.instance.currentUser?.notifications ?? [];
    final unreadCount = notifications.where((n) => !n['read']).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text('Tout marquer comme lu', style: TextStyle(color: Color(0xFF4DD0C8))),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF2A2A2A),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$unreadCount notifications non lues', style: const TextStyle(color: Colors.white)),
                IconButton(onPressed: _clearAll, icon: const Icon(Icons.delete_outline, color: Colors.grey)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                ...notifications.where((n) => !n['read']).map((notification) => _buildNotificationItem(notification)),
                if (notifications.any((n) => n['read']))
                  const Padding(padding: EdgeInsets.all(16), child: Text('Anciennes', style: TextStyle(color: Colors.grey))),
                ...notifications.where((n) => n['read']).map((notification) => _buildNotificationItem(notification)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(Map<String, dynamic> notification) {
    Color getIconColor(String type) {
      switch (type) {
        case 'achievement':
          return Colors.amber;
        case 'tip':
          return Colors.green;
        default:
          return const Color(0xFF4DD0C8);
      }
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          UserManager.instance.markNotificationAsRead(notification['id']);
          setState(() {});
          _showNotificationDetails(notification);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.grey[800]!)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: getIconColor(notification['type']).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(_getIconForType(notification['type']), color: getIconColor(notification['type']), size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notification['title'] as String,
                        style: TextStyle(color: Colors.white, fontSize: 16,
                            fontWeight: notification['read'] as bool ? FontWeight.normal : FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(notification['message'] as String, style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  ],
                ),
              ),
              Column(
                children: [
                  Text(_formatTime(DateTime.parse(notification['time'])), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                  const SizedBox(height: 8),
                  if (!(notification['read'] as bool))
                    Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF4DD0C8), shape: BoxShape.circle)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'welcome': return Icons.favorite;
      case 'achievement': return Icons.emoji_events;
      case 'challenge': return Icons.self_improvement;
      default: return Icons.notifications;
    }
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return 'il y a ${diff.inDays}j';
    if (diff.inHours > 0) return 'il y a ${diff.inHours}h';
    if (diff.inMinutes > 0) return 'il y a ${diff.inMinutes}min';
    return 'à l\'instant';
  }

  void _markAllAsRead() async {
    await UserManager.instance.markAllNotificationsAsRead();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Toutes les notifications ont été marquées comme lues'), backgroundColor: Colors.green),
    );
  }

  void _clearAll() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text('Effacer toutes les notifications', style: TextStyle(color: Colors.white)),
        content: const Text('Voulez-vous vraiment effacer toutes les notifications ?', style: TextStyle(color: Colors.grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
            onPressed: () async {
              await UserManager.instance.clearAllNotifications();
              Navigator.pop(context);
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Toutes les notifications ont été effacées'), backgroundColor: Colors.green),
              );
            },
            child: const Text('Effacer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showNotificationDetails(Map<String, dynamic> notification) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text(notification['title'] as String, style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notification['message'] as String, style: TextStyle(color: Colors.grey[300])),
            const SizedBox(height: 16),
            Text(_formatTime(DateTime.parse(notification['time'])), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        ],
      ),
    );
  }
}

// Écran des exercices
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({Key? key}) : super(key: key);

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  final List<Map<String, dynamic>> _exerciseCategories = [
    {
      'title': 'Yoga',
      'duration': '30 min',
      'icon': Icons.self_improvement,
      'color': Colors.purple,
      'description': 'Sessions douces pour la flexibilité',
      'exercises': 12,
    },
    {
      'title': 'Cardio',
      'duration': '45 min',
      'icon': Icons.directions_run,
      'color': Colors.red,
      'description': 'Exercices intensifs pour le cœur',
      'exercises': 8,
    },
    {
      'title': 'Musculation',
      'duration': '60 min',
      'icon': Icons.fitness_center,
      'color': Colors.orange,
      'description': 'Renforcement musculaire',
      'exercises': 10,
    },
    {
      'title': 'Étirements',
      'duration': '15 min',
      'icon': Icons.accessibility_new,
      'color': Colors.green,
      'description': 'Détente et souplesse',
      'exercises': 6,
    },
  ];

  final List<Map<String, dynamic>> _workoutPlans = [
    {
      'title': 'Débutant',
      'description': 'Programme sur 4 semaines',
      'duration': '30 min/jour',
      'level': 'Facile',
    },
    {
      'title': 'Intermédiaire',
      'description': 'Programme sur 8 semaines',
      'duration': '45 min/jour',
      'level': 'Moyen',
    },
    {
      'title': 'Avancé',
      'description': 'Programme sur 12 semaines',
      'duration': '60 min/jour',
      'level': 'Difficile',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercices'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Catégories d'exercices
            const Text(
              'Catégories',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemCount: _exerciseCategories.length,
              itemBuilder: (context, index) {
                return _buildExerciseCategory(_exerciseCategories[index]);
              },
            ),
            const SizedBox(height: 24),

            // Programmes d'entraînement
            const Text(
              'Programmes d\'entraînement',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            ..._workoutPlans.map((plan) {
              return _buildWorkoutPlan(plan);
            }),
            const SizedBox(height: 24),

            // Exercices du jour
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Exercices du jour',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildDailyExercise('Pompes', '3 séries de 15', Icons.fitness_center),
                  _buildDailyExercise('Squats', '3 séries de 20', Icons.accessibility_new),
                  _buildDailyExercise('Gainage', '3 x 30 secondes', Icons.timer),
                  _buildDailyExercise('Étirements', '10 minutes', Icons.self_improvement),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const WorkoutTimerScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4DD0C8),
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text('Commencer l\'entraînement'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseCategory(Map<String, dynamic> category) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ExerciseCategoryScreen(category: category),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2A4A4A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: (category['color'] as Color).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  category['icon'] as IconData,
                  color: category['color'] as Color,
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                category['title'] as String,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                category['duration'] as String,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutPlan(Map<String, dynamic> plan) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan['title'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  plan['description'] as String,
                  style: TextStyle(
                    color: Colors.grey[400],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Chip(
                      label: Text(plan['duration'] as String),
                      backgroundColor: const Color(0xFF4DD0C8).withOpacity(0.2),
                      labelStyle: const TextStyle(color: Color(0xFF4DD0C8)),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text(plan['level'] as String),
                      backgroundColor: Colors.grey[800],
                      labelStyle: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Programme "${plan['title']}" démarré'),
                  backgroundColor: const Color(0xFF4DD0C8),
                ),
              );
            },
            icon: const Icon(Icons.play_arrow, size: 40, color: Color(0xFF4DD0C8)),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyExercise(String exercise, String sets, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[800],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4DD0C8)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
                Text(
                  sets,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$exercise terminé'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            icon: const Icon(Icons.check_circle_outline, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

// Écran de catégorie d'exercices
class ExerciseCategoryScreen extends StatelessWidget {
  final Map<String, dynamic> category;

  const ExerciseCategoryScreen({Key? key, required this.category}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final exercises = [
      {'name': 'Échauffement', 'duration': '5 min', 'image': 'warmup'},
      {'name': 'Exercices principaux', 'duration': '20 min', 'image': 'main'},
      {'name': 'Récupération', 'duration': '5 min', 'image': 'cooldown'},
      {'name': 'Étirements', 'duration': '5 min', 'image': 'stretch'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(category['title'] as String),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // En-tête
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    (category['color'] as Color).withOpacity(0.3),
                    const Color(0xFF2A4A4A),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    category['icon'] as IconData,
                    size: 80,
                    color: category['color'] as Color,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    category['title'] as String,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    category['description'] as String,
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Chip(
                        label: Text(category['duration'] as String),
                        backgroundColor: (category['color'] as Color).withOpacity(0.2),
                        labelStyle: TextStyle(color: category['color'] as Color),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text('${category['exercises']} exercices'),
                        backgroundColor: Colors.grey[800],
                        labelStyle: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Liste des exercices
            Column(
              children: exercises.map((exercise) {
                return _buildExerciseItem(exercise);
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Bouton de démarrage
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const WorkoutTimerScreen(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: category['color'] as Color,
                minimumSize: const Size(double.infinity, 56),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text(
                'Démarrer l\'entraînement',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseItem(Map<String, dynamic> exercise) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.grey[800],
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.fitness_center, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise['name'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  exercise['duration'] as String,
                  style: TextStyle(
                    color: Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.info_outline, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

// Timer d'entraînement
class WorkoutTimerScreen extends StatefulWidget {
  const WorkoutTimerScreen({Key? key}) : super(key: key);

  @override
  State<WorkoutTimerScreen> createState() => _WorkoutTimerScreenState();
}

class _WorkoutTimerScreenState extends State<WorkoutTimerScreen> {
  Timer? _timer;
  Duration _remainingTime = const Duration(minutes: 30);
  bool _isRunning = false;
  int _currentExercise = 0;

  final List<Map<String, dynamic>> _exercises = [
    {'name': 'Échauffement', 'duration': const Duration(minutes: 5)},
    {'name': 'Pompes', 'duration': const Duration(minutes: 3)},
    {'name': 'Squats', 'duration': const Duration(minutes: 3)},
    {'name': 'Gainage', 'duration': const Duration(minutes: 2)},
    {'name': 'Récupération', 'duration': const Duration(minutes: 5)},
  ];

  @override
  void initState() {
    super.initState();
    _remainingTime = _exercises[_currentExercise]['duration'] as Duration;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    setState(() {
      _isRunning = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_remainingTime.inSeconds > 0) {
          _remainingTime = _remainingTime - const Duration(seconds: 1);
        } else {
          _nextExercise();
        }
      });
    });
  }

  void _pauseTimer() {
    setState(() {
      _isRunning = false;
    });
    _timer?.cancel();
  }

  void _nextExercise() {
    if (_currentExercise < _exercises.length - 1) {
      setState(() {
        _currentExercise++;
        _remainingTime = _exercises[_currentExercise]['duration'] as Duration;
      });
    } else {
      _timer?.cancel();
      _showWorkoutCompleteDialog();
    }
  }

  void _previousExercise() {
    if (_currentExercise > 0) {
      setState(() {
        _currentExercise--;
        _remainingTime = _exercises[_currentExercise]['duration'] as Duration;
      });
    }
  }

  void _showWorkoutCompleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Entraînement terminé !',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, size: 60, color: Color(0xFF4DD0C8)),
            const SizedBox(height: 16),
            const Text(
              'Félicitations !',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Vous avez brûlé environ 250 calories',
              style: TextStyle(color: Colors.grey[300]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Voir les stats'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              'Terminer',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final exercise = _exercises[_currentExercise];
    final totalExercises = _exercises.length;
    final progress = (_currentExercise / totalExercises).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Progression
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey[800],
              color: const Color(0xFF4DD0C8),
              minHeight: 8,
            ),
            const SizedBox(height: 16),
            Text(
              'Exercice ${_currentExercise + 1}/$totalExercises',
              style: TextStyle(color: Colors.grey[400]),
            ),

            // Timer central
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      exercise['name'] as String,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _formatDuration(_remainingTime),
                      style: const TextStyle(
                        fontSize: 72,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Suivant: ${_currentExercise < totalExercises - 1 ? _exercises[_currentExercise + 1]['name'] as String : "Terminé"}',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ],
                ),
              ),
            ),

            // Contrôles
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _previousExercise,
                  icon: const Icon(Icons.skip_previous, size: 40),
                  color: Colors.white,
                ),
                const SizedBox(width: 20),
                ElevatedButton(
                  onPressed: _isRunning ? _pauseTimer : _startTimer,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4DD0C8),
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: Icon(
                    _isRunning ? Icons.pause : Icons.play_arrow,
                    size: 40,
                  ),
                ),
                const SizedBox(width: 20),
                IconButton(
                  onPressed: _nextExercise,
                  icon: const Icon(Icons.skip_next, size: 40),
                  color: Colors.white,
                ),
              ],
            ),

            // Boutons supplémentaires
            const SizedBox(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.timer, color: Colors.grey),
                    ),
                    Text(
                      'Durée',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ],
                ),
                Column(
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.volume_up, color: Colors.grey),
                    ),
                    Text(
                      'Son',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ],
                ),
                Column(
                  children: [
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.info, color: Colors.grey),
                    ),
                    Text(
                      'Aide',
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Écran des paramètres
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _darkModeEnabled = true;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Notifications
          const Text(
            'Notifications',
            style: TextStyle(
              color: Color(0xFF4DD0C8),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildSwitchTile(
            'Notifications',
            'Recevoir des rappels et alertes',
            Icons.notifications_outlined,
            _notificationsEnabled,
                (value) {
              setState(() {
                _notificationsEnabled = value;
              });
            },
          ),
          _buildSwitchTile(
            'Sons',
            'Activer les sons de l\'application',
            Icons.volume_up_outlined,
            _soundEnabled,
                (value) {
              setState(() {
                _soundEnabled = value;
              });
            },
          ),
          _buildSwitchTile(
            'Vibrations',
            'Activer les vibrations',
            Icons.vibration,
            _vibrationEnabled,
                (value) {
              setState(() {
                _vibrationEnabled = value;
              });
            },
          ),
          const SizedBox(height: 24),

          // Apparence
          const Text(
            'Apparence',
            style: TextStyle(
              color: Color(0xFF4DD0C8),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildSwitchTile(
            'Mode sombre',
            'Activer le thème sombre',
            Icons.dark_mode_outlined,
            _darkModeEnabled,
                (value) {
              setState(() {
                _darkModeEnabled = value;
              });
            },
          ),
          const SizedBox(height: 24),

          // Compte
          const Text(
            'Compte',
            style: TextStyle(
              color: Color(0xFF4DD0C8),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsTile(
            'Modifier le profil',
            Icons.edit_outlined,
                () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const EditProfileScreen(),
                ),
              );
            },
          ),
          _buildSettingsTile(
            'Changer le mot de passe',
            Icons.lock_outline,
                () {
              _showChangePasswordDialog();
            },
          ),
          _buildSettingsTile(
            'Confidentialité',
            Icons.privacy_tip_outlined,
                () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PrivacyScreen(),
                ),
              );
            },
          ),
          _buildSettingsTile(
            'Supprimer le compte',
            Icons.delete_outline,
                () {
              _showDeleteAccountDialog();
            },
          ),
          const SizedBox(height: 24),

          // À propos
          const Text(
            'À propos',
            style: TextStyle(
              color: Color(0xFF4DD0C8),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _buildSettingsTile(
            'Version',
            Icons.info_outline,
                () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Version 1.0.0'),
                ),
              );
            },
          ),
          _buildSettingsTile(
            'Évaluer l\'application',
            Icons.star_outline,
                () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Redirection vers le store'),
                ),
              );
            },
          ),
          _buildSettingsTile(
            'Partager l\'application',
            Icons.share_outlined,
                () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Partage de l\'application'),
                ),
              );
            },
          ),
          _buildSettingsTile(
            'Contactez-nous',
            Icons.email_outlined,
                () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ContactScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile(
      String title,
      String subtitle,
      IconData icon,
      bool value,
      Function(bool) onChanged,
      ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4DD0C8)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF4DD0C8),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile(String title, IconData icon, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xFF4DD0C8)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Changer le mot de passe',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mot de passe actuel',
                labelStyle: TextStyle(color: Colors.grey),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextFormField(
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nouveau mot de passe',
                labelStyle: TextStyle(color: Colors.grey),
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 12),
            TextFormField(
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmer le nouveau mot de passe',
                labelStyle: TextStyle(color: Colors.grey),
              ),
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Mot de passe changé avec succès'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: const Text(
              'Enregistrer',
              style: TextStyle(color: Color(0xFF4DD0C8)),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Supprimer le compte',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Cette action est irréversible. Toutes vos données seront définitivement supprimées.',
          style: TextStyle(color: Colors.grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Demande de suppression envoyée'),
                  backgroundColor: Colors.orange,
                ),
              );
            },
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}

// Écran de confidentialité
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Confidentialité'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paramètres de confidentialité',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            _buildPrivacyItem(
              'Données de santé',
              'Comment vos données de santé sont utilisées et stockées',
              Icons.health_and_safety,
            ),
            _buildPrivacyItem(
              'Partage de données',
              'Contrôlez ce qui est partagé avec les services tiers',
              Icons.share,
            ),
            _buildPrivacyItem(
              'Analyse des données',
              'Comment nous utilisons les données pour améliorer l\'application',
              Icons.analytics,
            ),
            _buildPrivacyItem(
              'Suppression des données',
              'Comment supprimer vos données personnelles',
              Icons.delete_forever,
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Transparence des données',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Toutes vos données sont chiffrées et stockées de manière sécurisée. Nous ne vendons jamais vos données personnelles à des tiers.',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 14,
                      height: 1.5,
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

  Widget _buildPrivacyItem(String title, String description, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4DD0C8)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
      ),
    );
  }
}

// Écran de contact
class ContactScreen extends StatelessWidget {
  const ContactScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contactez-nous'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.support_agent,
                    color: Color(0xFF4DD0C8),
                    size: 60,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Besoin d\'aide ?',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Notre équipe est là pour vous aider',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Expanded(
              child: ListView(
                children: [
                  _buildContactOption(
                    'Email',
                    'contact@serenitheure.fr',
                    Icons.email,
                    Colors.blue,
                  ),
                  _buildContactOption(
                    'Téléphone',
                    '+33 1 23 45 67 89',
                    Icons.phone,
                    Colors.green,
                  ),
                  _buildContactOption(
                    'Chat en direct',
                    'Disponible 24/7',
                    Icons.chat,
                    Colors.orange,
                  ),
                  _buildContactOption(
                    'FAQ',
                    'Questions fréquentes',
                    Icons.help,
                    Colors.purple,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Ouverture du formulaire de contact...'),
                    backgroundColor: Color(0xFF4DD0C8),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4DD0C8),
                minimumSize: const Size(double.infinity, 56),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text(
                'Envoyer un message',
                style: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactOption(String title, String subtitle, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Écran d'aide
class HelpScreen extends StatelessWidget {
  const HelpScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aide et support'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHelpCard(
            'Comment suivre mon sommeil ?',
            'Activez le mode sommeil avant de vous coucher pour enregistrer automatiquement votre cycle de sommeil.',
            Icons.bedtime,
          ),
          _buildHelpCard(
            'Comment définir mes objectifs ?',
            'Allez dans Paramètres > Objectifs pour personnaliser vos objectifs de sommeil, méditation et exercice.',
            Icons.flag,
          ),
          _buildHelpCard(
            'Synchronisation des données',
            'Vos données sont automatiquement synchronisées avec le cloud pour éviter toute perte.',
            Icons.cloud_sync,
          ),
          _buildHelpCard(
            'Problèmes de connexion',
            'Vérifiez votre connexion internet et réessayez. Si le problème persiste, contactez-nous.',
            Icons.wifi,
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF2A4A4A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.support_agent,
                  color: Color(0xFF4DD0C8),
                  size: 48,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Besoin d\'aide supplémentaire ?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Contactez notre équipe de support',
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ContactScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4DD0C8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    'Contacter le support',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpCard(String title, String description, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A4A4A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF4DD0C8).withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF4DD0C8)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Écran À propos
class AboutScreen extends StatelessWidget {
  const AboutScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('À propos'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 40,
                    backgroundColor: Color(0xFF4DD0C8),
                    child: Icon(
                      Icons.self_improvement,
                      size: 50,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "Sérénit'heure",
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF4DD0C8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Version 1.0.0',
                    style: TextStyle(
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Votre compagnon bien-être au quotidien',
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Notre mission',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Sérénit\'heure vous accompagne dans votre quête d\'équilibre et de bien-être. '
                    'Grâce à des outils de suivi du sommeil, de la méditation et de l\'activité physique, '
                    'nous vous aidons à atteindre vos objectifs de santé.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[300],
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2A4A4A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Text(
                    'Équipe de développement',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildTeamMember('Développeur', 'Alex'),
                      _buildTeamMember('Designer', 'Sarah'),
                      _buildTeamMember('Product Owner', 'Thomas'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Column(
              children: [
                TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Ouverture des conditions d\'utilisation'),
                      ),
                    );
                  },
                  child: const Text(
                    'Conditions d\'utilisation',
                    style: TextStyle(color: Color(0xFF4DD0C8)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Ouverture de la politique de confidentialité'),
                      ),
                    );
                  },
                  child: const Text(
                    'Politique de confidentialité',
                    style: TextStyle(color: Color(0xFF4DD0C8)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ContactScreen(),
                      ),
                    );
                  },
                  child: const Text(
                    'Nous contacter',
                    style: TextStyle(color: Color(0xFF4DD0C8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamMember(String role, String name) {
    return Column(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: const Color(0xFF4DD0C8),
          child: Text(
            name[0],
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          role,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

// Écran de détail d'activité
class ActivityDetailScreen extends StatelessWidget {
  final Map<String, dynamic> activity;

  const ActivityDetailScreen({Key? key, required this.activity}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(activity['title'] as String),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: (activity['color'] as Color).withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Icon(
                  activity['icon'] as IconData,
                  color: activity['color'] as Color,
                  size: 100,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              activity['title'] as String,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Durée : ${activity['duration']}',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Description',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Cette activité vous aidera à réduire le stress, améliorer votre concentration et trouver la paix intérieure. Suivez les instructions guidées pour une expérience complète.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[300],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Bénéfices',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            _buildBenefit('Réduction du stress', Icons.health_and_safety),
            _buildBenefit('Amélioration du sommeil', Icons.bedtime),
            _buildBenefit('Meilleure concentration', Icons.lightbulb),
            _buildBenefit('Équilibre émotionnel', Icons.self_improvement),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MeditationTimerScreen(
                        title: activity['title'] as String,
                        duration: activity['duration'] as String,
                        color: activity['color'] as Color,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: activity['color'] as Color,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.play_arrow, size: 24),
                label: const Text(
                  'Démarrer l\'activité',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefit(String benefit, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4DD0C8)),
          const SizedBox(width: 12),
          Text(
            benefit,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}