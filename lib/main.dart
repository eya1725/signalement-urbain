import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_page.dart';
import 'signalement_page.dart';
import 'dart:io';
import 'carte_page.dart';
import 'agent_page.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});


  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Signalement Urbain',
      theme: ThemeData(primarySwatch: Colors.pink),
      home: const LoginPage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _role = 'citoyen';

  @override
  void initState() {
    super.initState();
    _chargerRole();
  }

  Future<void> _chargerRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    if (!mounted) return;
    setState(() {
      _role = (doc.data()?['role'] ?? 'citoyen').toString();
    });
  }

  Widget _boutonPilule({
    required String texte,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: 240,
        height: 48,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFF4EFF7),
            foregroundColor: const Color(0xFF7B4B94),
            elevation: 2,
            shape: const StadiumBorder(),
          ),
          child: Text(
            texte,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estAgent = _role.toLowerCase().trim() == 'agent';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Signalement Urbain'),
        backgroundColor: Colors.pink[100],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.apartment,
                size: 86,
                color: Color(0xFFE91E63),
              ),
              const SizedBox(height: 16),
              const Text(
                'Bienvenue !',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 28),
              if (estAgent)
                _boutonPilule(
                  texte: 'Espace agent',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AgentPage(),
                      ),
                    );
                  },
                ),
              _boutonPilule(
                texte: 'Carte des signalements',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CartePage(),
                    ),
                  );
                },
              ),
              _boutonPilule(
                texte: 'Signaler un problème',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SignalementPage(),
                    ),
                  );
                },
              ),
              _boutonPilule(
                texte: 'Mes signalements',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ReportsPage(),
                    ),
                  );
                },
              ),
              _boutonPilule(
                texte: 'Mon Profil',
                onPressed: () {
                  Navigator.pushNamed(context, '/profile');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  Future<void> _supprimerSignalement(
      BuildContext context,
      DocumentReference docRef,
      ) async {
    final bool? confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer le signalement'),
        content: const Text(
          'Voulez-vous vraiment supprimer ce signalement ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Supprimer',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirme != true) return;

    try {
      await docRef.delete();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signalement supprimé avec succès.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur suppression : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes signalements'),
        backgroundColor: Colors.pink[100],
      ),
      body: user == null
          ? const Center(child: Text('Vous devez être connecté.'))
          : StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('signalements')
            .where('auteur', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Erreur : ${snapshot.error}'),
            );
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('Aucun signalement trouvé.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final raw = doc.data();
              final data = raw is Map<String, dynamic>
                  ? raw
                  : <String, dynamic>{};

              final categorie = (data['categorie'] ?? 'autre').toString();
              final description = (data['description'] ?? '').toString();
              final etat = (data['etat'] ?? 'nouveau').toString();
              final gravite = (data['gravite'] ?? 2).toString();
              final photoLocale = data['photoLocale'] as String?;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: (photoLocale != null &&
                      photoLocale.isNotEmpty &&
                      File(photoLocale).existsSync())
                      ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(photoLocale),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  )
                      : const Icon(Icons.report_problem, size: 36),
                  title: Text('$categorie • État : $etat'),
                  subtitle: Text(
                    '$description\nGravité : $gravite',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    tooltip: 'Supprimer',
                    onPressed: () =>
                        _supprimerSignalement(context, doc.reference),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  Future<void> _seDeconnecter(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

      if(user == null) {
        return const Scaffold(
          body: Center(child:Text('Aucun utilisateur connecté.')),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mon profil'),
          backgroundColor: Colors.pink[100],
        ),
          body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(),
        builder: (context, snapshot) {
           if (snapshot.connectionState == ConnectionState.waiting) {
             return const Center(child: CircularProgressIndicator());
           }

           final data = snapshot.data?.data();
           final String nom = (data?['nom'] as String?) ?? 'Nom utilisateur';
           final String email = (data?['email'] as String?) ?? (user.email ?? '');
           final String role = (data?['role'] as String?) ?? 'citoyen';
           return Center(
             child: Padding
               (padding: const EdgeInsets.all(20),
               child: Column(
                 mainAxisAlignment: MainAxisAlignment.center,
                 children: [
                   const CircleAvatar(
                     radius: 50,
                     child: Icon(Icons.person, size: 55,)
                   ),
                   const SizedBox(height: 20),
                   Text(
                     nom,
                     style: const TextStyle(
                       fontSize: 22,
                       fontWeight: FontWeight.bold,
                     ),
                   ),
                   const SizedBox(height: 6),
                   Text(email, style: const TextStyle(fontSize: 16)),
                   const SizedBox(height: 8),
                   Chip(label: Text('Role : $role')),
                   const SizedBox(height: 30),
                   ElevatedButton.icon(
                       onPressed: () => _seDeconnecter(context),
                     icon: const Icon(Icons.logout),
                     label: const Text('Se déconnecter'),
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