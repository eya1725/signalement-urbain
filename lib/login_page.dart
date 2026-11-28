import 'package:flutter/material.dart';
import 'main.dart';

class LoginPage extends StatefulWidget{
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
final TextEditingController _emailController =TextEditingController();
final TextEditingController _passwordController =TextEditingController();
@override
void dispose() {
_emailController.dispose();
_passwordController.dispose();
super.dispose();
}
void _seConnecter(){
final String email = _emailController.text.trim();
final String password = _passwordController.text.trim();
if (email.isEmpty || password.isEmpty){
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content: Text("Veuillez remplir l'email et le mot de passe"),
),
);
return;
}
Navigator.pushReplacement(
  context,
  MaterialPageRoute(
    builder: (context) => const HomePage(),
  ),
);
}
@override
Widget build(BuildContext context){
  return Scaffold(
    appBar: AppBar(
      title: const Text('Connexion'),
      backgroundColor: Colors.pink[100],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
            const Icon(Icons.lock_outline, size: 80, color: Colors.pink),
        const SizedBox(height: 16),
        const Text(
            'Signalement Urbain',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),

      const SizedBox(height: 30),
      TextField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(
          labelText: 'Email',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.email),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _passwordController,
        obscureText: true,
        decoration: const InputDecoration(
          labelText: 'Mot de passe',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.lock),
        ),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _seConnecter,
          child: const Text('Se connecter'),
        ),
      ),
      ],
    ),
  ),
  ),
  );
}
}