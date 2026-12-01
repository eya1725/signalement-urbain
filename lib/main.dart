import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Signalement Urbain'),
        backgroundColor: Colors.pink[100],
      ),

      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.location_city, size: 90, color: Colors.pink),

            const SizedBox(height: 20),
            const Text(
              'Bienvenue !',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 30),

            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SignalementPage(),
                  ),
                );
              },
              child: const Text('Signaler un problème'),
            ),
        const SizedBox(height: 10),
        ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ReportsPage(),
                ),
              );
            },
            child: const Text('Mes signalements')
        ),
            const SizedBox(height: 10),

            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const ProfilePage()
                  ),
                );
              },
              child: const Text('Mon Profil'),
            ),
          ],
        ),
      ),
    );
  }
}

class SignalementPage extends StatelessWidget {
  const SignalementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouveau signalement'),
        backgroundColor: Colors.pink[100],
      ),

      body: const Center(
        child: Text(
          'Formulaire de signalement',
          style: TextStyle(fontSize: 22),
        ),
      ),
    );
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes signalements'),
        backgroundColor: Colors.pink[100],
      ),
      body: const Center(
        child: Text(
          'Liste de mes signalements',
          style: TextStyle(fontSize: 22),
        ),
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