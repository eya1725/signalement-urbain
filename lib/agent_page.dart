import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

String formaterDate(dynamic t) {
  if (t is! Timestamp) return '';
  return t.toDate().toString().substring(0, 16);
}

class BoutonAgent extends StatelessWidget {
  const BoutonAgent({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snapshot) {
        if (snapshot.data?.data()?['role'] != 'agent') {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AgentPage()),
            ),
            child: const Text('Espace agent'),
          ),
        );
      },
    );
  }
}

class AgentPage extends StatefulWidget {
  const AgentPage({super.key});

  @override
  State<AgentPage> createState() => _AgentPageState();
}

class _AgentPageState extends State<AgentPage> {
  String _filtre = 'tous';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Espace agent'),
        backgroundColor: Colors.pink[100],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: DropdownButton<String>(
              value: _filtre,
              isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'tous', child: Text('Tous les états')),
                DropdownMenuItem(value: 'nouveau', child: Text('Nouveau')),
                DropdownMenuItem(
                    value: 'pris_en_charge', child: Text('Pris en charge')),
                DropdownMenuItem(value: 'resolu', child: Text('Résolu')),
              ],
              onChanged: (v) => setState(() => _filtre = v!),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('signalements')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Erreur : ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs
                    .where((d) =>
                _filtre == 'tous' || d.data()['etat'] == _filtre)
                    .toList();
                // Tri par gravité puis par date
                docs.sort((a, b) {
                  final int ga = a.data()['gravite'] ?? 1;
                  final int gb = b.data()['gravite'] ?? 1;
                  if (ga != gb) return gb.compareTo(ga);
                  final Timestamp da = a.data()['creeLe'] ?? Timestamp.now();
                  final Timestamp db = b.data()['creeLe'] ?? Timestamp.now();
                  return db.compareTo(da);
                });
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final s = docs[i].data();
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                            child: Text('${s['gravite'] ?? 1}')),
                        title: Text(s['description'] ?? ''),
                        subtitle:
                        Text('${s['etat']} - ${formaterDate(s['creeLe'])}'),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DetailPage(id: docs[i].id, agent: true),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.id, required this.agent});

  final String id;
  final bool agent;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final _commentaire = TextEditingController();
  String? _photoApres;
  bool _envoi = false;

  DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('signalements').doc(widget.id);

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  void _message(String texte) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _prendrePhoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 768,
      maxHeight: 768,
      imageQuality: 60,
    );
    if (image == null) return;
    final octets = await image.readAsBytes();
    if (mounted) setState(() => _photoApres = base64Encode(octets));
  }

  Future<void> _changerEtat(String etat) async {
    if (etat == 'resolu' && _photoApres == null) {
      _message('Ajoutez la photo "après".');
      return;
    }
    setState(() => _envoi = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(_doc, {'etat': etat, 'majLe': FieldValue.serverTimestamp()});
      batch.set(_doc.collection('historique').doc(), {
        'etat': etat,
        'par': FirebaseAuth.instance.currentUser!.uid,
        'commentaire': _commentaire.text.trim(),
        'photoApres': _photoApres,
        'date': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      _commentaire.clear();
      _photoApres = null;
      _message('État mis à jour.');
    } catch (e) {
      _message('Erreur : $e');
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Détail'),
        backgroundColor: Colors.pink[100],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _doc.snapshots(),
        builder: (context, snapshot) {
          final s = snapshot.data?.data();
          if (s == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (s['photo'] != null)
                Image.memory(base64Decode(s['photo']), height: 200),
              const SizedBox(height: 10),
              Text(s['description'] ?? ''),
              Text('Catégorie : ${s['categorie']}'),
              Text('Gravité : ${s['gravite']}'),
              Text('État : ${s['etat']}'),
              Text('Créé le : ${formaterDate(s['creeLe'])}'),
              if (widget.agent && s['etat'] != 'resolu') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _commentaire,
                  decoration: const InputDecoration(
                    labelText: 'Commentaire',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (s['etat'] == 'nouveau')
                  ElevatedButton(
                    onPressed:
                    _envoi ? null : () => _changerEtat('pris_en_charge'),
                    child: const Text('Prendre en charge'),
                  ),
                if (s['etat'] == 'pris_en_charge') ...[
                  OutlinedButton.icon(
                    onPressed: _envoi ? null : _prendrePhoto,
                    icon: const Icon(Icons.photo_camera),
                    label: Text(_photoApres == null
                        ? 'Photo après'
                        : 'Photo ajoutée ✓'),
                  ),
                  ElevatedButton(
                    onPressed: _envoi ? null : () => _changerEtat('resolu'),
                    child: const Text('Marquer résolu'),
                  ),
                ],
              ],
              const Divider(height: 32),
              const Text('Historique',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _doc.collection('historique').orderBy('date').snapshots(),
                builder: (context, h) {
                  if (h.hasError) return Text('Erreur : ${h.error}');
                  return Column(
                    children: (h.data?.docs ?? []).map((d) {
                      final e = d.data();
                      return Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.history),
                            title: Text('${e['etat']}'),
                            subtitle: Text(
                                '${formaterDate(e['date'])}\n${e['commentaire'] ?? ''}'),
                          ),
                          if (e['photoApres'] != null)
                            Image.memory(base64Decode(e['photoApres']),
                                height: 150),
                        ],
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}